import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform/platform.dart';
import 'package:telephony/telephony.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Category 4.1: Full End-to-End Consumer Integration Journey', () {
    const MethodChannel channel = MethodChannel('e2e_consumer_channel');
    late Telephony telephony;
    final List<MethodCall> hostLog = <MethodCall>[];

    setUp(() {
      hostLog.clear();
      telephony = Telephony.private(
        channel,
        FakePlatform(operatingSystem: 'android'),
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('executes complete consumer flow: permissions -> capability check -> inbox query -> send SMS -> delivery callback -> incoming SMS -> dialer',
        () async {
      final List<SmsMessage> inboxStorage = <SmsMessage>[];
      final List<SendStatus> deliveryEvents = <SendStatus>[];
      final List<SmsMessage> incomingEvents = <SmsMessage>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        hostLog.add(call);
        switch (call.method) {
          case REQUEST_PHONE_AND_SMS_PERMISSION:
            return true;
          case IS_SMS_CAPABLE:
            return true;
          case GET_SIM_STATE:
            return SimState.READY.index;
          case GET_SERVICE_STATE:
            return ServiceState.IN_SERVICE.index;
          case GET_ALL_INBOX_SMS:
            return <Map<String, String>>[
              {
                '_id': '101',
                'address': '+15550100',
                'body': 'Welcome to service',
                'date': '1700000000000',
              },
            ];
          case SEND_SMS:
            return null;
          case 'disableBackgroundService':
            return null;
          case OPEN_DIALER:
            return null;
          default:
            return null;
        }
      });

      // Step 1: Request permissions & verify device readiness
      final bool? hasPermission = await telephony.requestPhoneAndSmsPermissions;
      expect(hasPermission, isTrue);
      expect(await telephony.isSmsCapable, isTrue);
      expect(await telephony.simState, SimState.READY);
      expect(await telephony.serviceState, ServiceState.IN_SERVICE);

      // Step 2: Query initial inbox with filter & sort order
      final List<SmsMessage> initialInbox = await telephony.getInboxSms(
        filter: SmsFilter.where(SmsColumn.ADDRESS).equals('+15550100'),
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );
      inboxStorage.addAll(initialInbox);
      expect(inboxStorage.length, 1);
      expect(inboxStorage.first.id, 101);
      expect(inboxStorage.first.body, 'Welcome to service');

      // Step 3: Register foreground incoming SMS listener
      telephony.listenIncomingSms(
        onNewMessage: incomingEvents.add,
        listenInBackground: false,
      );

      // Step 4: Send outbound SMS with status listener
      await telephony.sendSms(
        to: '+15550100',
        message: 'Confirming subscription',
        subscriptionId: 1,
        statusListener: deliveryEvents.add,
      );

      // Step 5: Host emits SMS_SENT and SMS_DELIVERED callbacks
      await telephony.handler(const MethodCall(SMS_SENT));
      await telephony.handler(const MethodCall(SMS_DELIVERED));
      expect(deliveryEvents, [SendStatus.SENT, SendStatus.DELIVERED]);

      // Step 6: Host emits incoming ON_MESSAGE reply
      await telephony.handler(
        const MethodCall(
          ON_MESSAGE,
          <String, dynamic>{
            'message': <String, String>{
              'originating_address': '+15550100',
              'message_body': 'Subscription confirmed!',
              'timestamp': '1700000005000',
              'service_center': '+15550000',
              'status': '0',
            },
          },
        ),
      );
      expect(incomingEvents.length, 1);
      expect(incomingEvents.first.body, 'Subscription confirmed!');

      // Step 7: Open dialer for customer support number
      await telephony.openDialer('+15550100');
      expect(hostLog.last.method, OPEN_DIALER);
      expect(hostLog.last.arguments, {'phoneNumber': '+15550100'});
    });
  });

  group('Category 1.3 & 4.2: Concurrency, Flaky I/O & Error Recovery', () {
    const MethodChannel channel = MethodChannel('flaky_io_channel');
    late Telephony telephony;

    setUp(() {
      telephony = Telephony.private(
        channel,
        FakePlatform(operatingSystem: 'android'),
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('recovers cleanly on retry after transient PlatformException or timeout',
        () async {
      int attempt = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        attempt++;
        if (attempt == 1) {
          throw PlatformException(
            code: 'DB_LOCKED',
            message: 'ContentProvider cursor temporarily unavailable',
          );
        }
        return <Map<String, String>>[
          {
            '_id': '1',
            'address': '555',
            'body': 'Recovered on retry',
            'date': '1700000000000',
          },
        ];
      });

      await expectLater(
        telephony.getInboxSms(),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'DB_LOCKED')),
      );

      // Immediate retry succeeds without corrupted state
      final List<SmsMessage> recovered = await telephony.getInboxSms();
      expect(recovered.length, 1);
      expect(recovered.first.body, 'Recovered on retry');
      expect(attempt, 2);
    });

    test('handles concurrent overlapping queries and telemetry lookups without race corruption',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case GET_ALL_INBOX_SMS:
            return <Map<String, String>>[
              {'_id': '1', 'address': 'A', 'body': 'Inbox', 'date': '100'},
            ];
          case GET_ALL_SENT_SMS:
            return <Map<String, String>>[
              {'_id': '2', 'address': 'B', 'body': 'Sent', 'date': '200'},
            ];
          case GET_ALL_DRAFT_SMS:
            return <Map<String, String>>[
              {'_id': '3', 'address': 'C', 'body': 'Draft', 'date': '300'},
            ];
          case GET_ALL_CONVERSATIONS:
            return <Map<String, String>>[
              {'snippet': 'Conv', 'thread_id': '10', 'msg_count': '4'},
            ];
          case GET_CELLULAR_DATA_STATE:
            return DataState.CONNECTED.index;
          case GET_CALL_STATE:
            return CallState.IDLE.index;
          case GET_DATA_ACTIVITY:
            return DataActivity.INOUT.index;
          case GET_DATA_NETWORK_TYPE:
            return NetworkType.LTE.index;
          case GET_PHONE_TYPE:
            return PhoneType.GSM.index;
          case GET_SIM_STATE:
            return SimState.READY.index;
          case GET_SERVICE_STATE:
            return ServiceState.IN_SERVICE.index;
          case GET_SIGNAL_STRENGTH:
            return <int>[SignalStrength.GREAT.index];
          default:
            return null;
        }
      });

      final results = await Future.wait<Object?>([
        telephony.getInboxSms(),
        telephony.getSentSms(),
        telephony.getDraftSms(),
        telephony.getConversations(),
        telephony.cellularDataState,
        telephony.callState,
        telephony.dataActivity,
        telephony.dataNetworkType,
        telephony.phoneType,
        telephony.simState,
        telephony.serviceState,
        telephony.signalStrengths,
      ]);

      expect((results[0] as List<SmsMessage>).single.body, 'Inbox');
      expect((results[1] as List<SmsMessage>).single.body, 'Sent');
      expect((results[2] as List<SmsMessage>).single.body, 'Draft');
      expect((results[3] as List<SmsConversation>).single.snippet, 'Conv');
      expect(results[4], DataState.CONNECTED);
      expect(results[5], CallState.IDLE);
      expect(results[6], DataActivity.INOUT);
      expect(results[7], NetworkType.LTE);
      expect(results[8], PhoneType.GSM);
      expect(results[9], SimState.READY);
      expect(results[10], ServiceState.IN_SERVICE);
      expect(results[11], [SignalStrength.GREAT]);
    });
  });

  group('Category 4.3: Rapid Invocation, Thrashing & Input Assertions', () {
    const MethodChannel channel = MethodChannel('thrashing_channel');
    late Telephony telephony;

    setUp(() {
      telephony = Telephony.private(
        channel,
        FakePlatform(operatingSystem: 'android'),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async => null);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('enforces assertion guards on invalid arguments (empty phoneNumber, invalid listenIncomingSms combinations)',
        () async {
      await expectLater(
        () => telephony.openDialer(''),
        throwsA(isA<AssertionError>()),
      );
      await expectLater(
        () => telephony.dialPhoneNumber(''),
        throwsA(isA<AssertionError>()),
      );

      // listenInBackground: true with null onBackgroundMessage throws AssertionError
      expect(
        () => telephony.listenIncomingSms(
          onNewMessage: (_) {},
          listenInBackground: true,
        ),
        throwsA(isA<AssertionError>()),
      );

      // listenInBackground: false with non-null onBackgroundMessage throws AssertionError
      expect(
        () => telephony.listenIncomingSms(
          onNewMessage: (_) {},
          onBackgroundMessage: (_) {},
          listenInBackground: false,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('handles rapid listener re-registration and high-frequency incoming SMS stream bursts in order',
        () async {
      final List<int> receivedIds = <int>[];
      for (int i = 0; i < 20; i++) {
        telephony.listenIncomingSms(
          onNewMessage: (msg) {
            receivedIds.add(msg.date ?? -1);
          },
          listenInBackground: false,
        );
      }

      for (int i = 0; i < 50; i++) {
        await telephony.handler(
          MethodCall(
            ON_MESSAGE,
            <String, dynamic>{
              'message': <String, String>{
                'originating_address': '+1555000$i',
                'message_body': 'Message #$i',
                'timestamp': '$i',
                'status': '0',
              },
            },
          ),
        );
      }

      expect(receivedIds.length, 50);
      expect(receivedIds.first, 0);
      expect(receivedIds.last, 49);
    });

    test('ignores unknown host method calls in Telephony.handler gracefully',
        () async {
      final dynamic result =
          await telephony.handler(const MethodCall('unknownHostCallback'));
      expect(result, isNull);
    });
  });

  group('Category 4.4: App Lifecycle, Backgrounding & TargetPlatform Adaptability',
      () {
    const MethodChannel channel = MethodChannel('platform_check_channel');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('enforces Android-only assertion guards on iOS, macOS, Windows, and Linux platforms',
        () async {
      for (final os in const ['ios', 'macos', 'windows', 'linux']) {
        final nonAndroidTelephony = Telephony.private(
          channel,
          FakePlatform(operatingSystem: os),
        );

        expect(
          () => nonAndroidTelephony.listenIncomingSms(
            onNewMessage: (_) {},
            listenInBackground: false,
          ),
          throwsA(isA<AssertionError>()),
          reason: 'listenIncomingSms must assert on $os',
        );
        await expectLater(
          () => nonAndroidTelephony.getInboxSms(),
          throwsA(isA<AssertionError>()),
          reason: 'getInboxSms must assert on $os',
        );
        await expectLater(
          () => nonAndroidTelephony.getSentSms(),
          throwsA(isA<AssertionError>()),
          reason: 'getSentSms must assert on $os',
        );
        await expectLater(
          () => nonAndroidTelephony.getDraftSms(),
          throwsA(isA<AssertionError>()),
          reason: 'getDraftSms must assert on $os',
        );
        await expectLater(
          () => nonAndroidTelephony.getConversations(),
          throwsA(isA<AssertionError>()),
          reason: 'getConversations must assert on $os',
        );
        await expectLater(
          () => nonAndroidTelephony.sendSms(to: '123', message: 'hi'),
          throwsA(isA<AssertionError>()),
          reason: 'sendSms must assert on $os',
        );
      }
    });

    testWidgets('resumes incoming SMS delivery cleanly across AppLifecycleState.paused and AppLifecycleState.resumed in a consumer widget',
        (WidgetTester tester) async {
      final Telephony telephony = Telephony.private(
        channel,
        FakePlatform(operatingSystem: 'android'),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async => null);

      final ValueNotifier<String> latestSmsNotifier =
          ValueNotifier<String>('No messages');
      addTearDown(latestSmsNotifier.dispose);

      telephony.listenIncomingSms(
        onNewMessage: (SmsMessage msg) {
          latestSmsNotifier.value = '${msg.address}: ${msg.body}';
        },
        listenInBackground: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              child: ValueListenableBuilder<String>(
                valueListenable: latestSmsNotifier,
                builder: (BuildContext context, String value, Widget? child) {
                  return Text(value);
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('No messages'), findsOneWidget);

      // Simulate app pausing to background and resuming
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      // Deliver message after resume
      await telephony.handler(
        const MethodCall(
          ON_MESSAGE,
          <String, dynamic>{
            'message': <String, String>{
              'originating_address': '+15559999',
              'message_body': 'Code 888999',
              'timestamp': '1700000000000',
              'status': '0',
            },
          },
        ),
      );
      await tester.pump();

      expect(find.text('+15559999: Code 888999'), findsOneWidget);
    });
  });

  group('Category 7 & 8: Multi-Instance Isolation & Singleton Channel Inspection',
      () {
    test('multiple Telephony.private instances with distinct channels remain completely isolated',
        () async {
      const MethodChannel channelA = MethodChannel('telephony_instance_a');
      const MethodChannel channelB = MethodChannel('telephony_instance_b');
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channelA, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channelB, null);
      });

      final Telephony instanceA = Telephony.private(
        channelA,
        FakePlatform(operatingSystem: 'android'),
      );
      final Telephony instanceB = Telephony.private(
        channelB,
        FakePlatform(operatingSystem: 'android'),
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channelA, (MethodCall call) async {
        if (call.method == GET_NETWORK_OPERATOR_NAME) return 'Carrier A';
        return null;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channelB, (MethodCall call) async {
        if (call.method == GET_NETWORK_OPERATOR_NAME) return 'Carrier B';
        return null;
      });

      final List<String> messagesA = <String>[];
      final List<String> messagesB = <String>[];

      instanceA.listenIncomingSms(
        onNewMessage: (msg) => messagesA.add(msg.body ?? ''),
        listenInBackground: false,
      );
      instanceB.listenIncomingSms(
        onNewMessage: (msg) => messagesB.add(msg.body ?? ''),
        listenInBackground: false,
      );

      expect(await instanceA.networkOperatorName, 'Carrier A');
      expect(await instanceB.networkOperatorName, 'Carrier B');

      await instanceA.handler(
        const MethodCall(
          ON_MESSAGE,
          <String, dynamic>{
            'message': <String, String>{
              'originating_address': '111',
              'message_body': 'Only for A',
              'timestamp': '100',
              'status': '0',
            },
          },
        ),
      );

      expect(messagesA, ['Only for A']);
      expect(messagesB, isEmpty);
    });

    test('Telephony.instance and Telephony.backgroundInstance singletons are distinct instances',
        () {
      final Telephony fg = Telephony.instance;
      final Telephony bg = Telephony.backgroundInstance;

      expect(fg, isA<Telephony>());
      expect(bg, isA<Telephony>());
      expect(identical(fg, bg), isFalse);
      // Repeated accesses return identical singleton references
      expect(identical(Telephony.instance, fg), isTrue);
      expect(identical(Telephony.backgroundInstance, bg), isTrue);
    });
  });
}