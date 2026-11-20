import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform/platform.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:telephony/telephony.dart';
import 'package:telephony/telephony_method_channel.dart';
import 'package:telephony/telephony_platform_interface.dart';

class _ValidExtendedTelephonyPlatform extends TelephonyPlatform {
  @override
  Future<String?> getPlatformVersion() async => 'Extended 1.0';
}

class _ValidMockTelephonyPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements TelephonyPlatform {
  @override
  Future<String?> getPlatformVersion() async => 'Mocked 2.0';
}

class _InvalidImplementedTelephonyPlatform implements TelephonyPlatform {
  @override
  Future<String?> getPlatformVersion() async => 'Invalid';
}

class _UnimplementedTelephonyPlatform extends TelephonyPlatform {}

@pragma('vm:entry-point')
void _topLevelBackgroundHandler(SmsMessage message) {
  _lastBackgroundHandledMessage = message;
}

@pragma('vm:entry-point')
void _throwingTopLevelBackgroundHandler(SmsMessage message) {
  throw StateError('Simulated failure inside background message callback');
}

SmsMessage? _lastBackgroundHandledMessage;

class _StaticHandlerContainer {
  @pragma('vm:entry-point')
  static void staticBackgroundHandler(SmsMessage message) {
    _lastBackgroundHandledMessage = message;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Category 2.1: Federated TelephonyPlatform Contract & Token Verification',
      () {
    late TelephonyPlatform initialInstance;

    setUp(() {
      initialInstance = TelephonyPlatform.instance;
    });

    tearDown(() {
      TelephonyPlatform.instance = initialInstance;
    });

    test('default instance is MethodChannelTelephony', () {
      expect(TelephonyPlatform.instance, isA<MethodChannelTelephony>());
    });

    test('allows overriding instance with a subclass that extends TelephonyPlatform',
        () async {
      final custom = _ValidExtendedTelephonyPlatform();
      TelephonyPlatform.instance = custom;
      expect(TelephonyPlatform.instance, same(custom));
      expect(await TelephonyPlatform.instance.getPlatformVersion(),
          'Extended 1.0');
    });

    test('allows overriding instance with MockPlatformInterfaceMixin test double',
        () async {
      final mock = _ValidMockTelephonyPlatform();
      TelephonyPlatform.instance = mock;
      expect(TelephonyPlatform.instance, same(mock));
      expect(
          await TelephonyPlatform.instance.getPlatformVersion(), 'Mocked 2.0');
    });

    test('rejects class that implements TelephonyPlatform without PlatformInterface token',
        () {
      expect(
        () {
          TelephonyPlatform.instance = _InvalidImplementedTelephonyPlatform();
        },
        throwsA(isA<AssertionError>()),
      );
    });

    test('base TelephonyPlatform.getPlatformVersion throws UnimplementedError',
        () {
      final basePlatform = _UnimplementedTelephonyPlatform();
      expect(
        () => basePlatform.getPlatformVersion(),
        throwsA(
          isA<UnimplementedError>().having(
            (e) => e.message,
            'message',
            'platformVersion() has not been implemented.',
          ),
        ),
      );
    });
  });

  group('Category 2.2: Background Isolate Callback Registration & Dispatcher Execution',
      () {
    const MethodChannel foregroundChannel =
        MethodChannel('plugins.shounakmulay.com/foreground_sms_channel');
    const MethodChannel backgroundChannel =
        MethodChannel('plugins.shounakmulay.com/background_sms_channel');

    late Telephony telephony;
    final List<MethodCall> foregroundCalls = <MethodCall>[];
    final List<MethodCall> backgroundCalls = <MethodCall>[];

    setUp(() {
      _lastBackgroundHandledMessage = null;
      foregroundCalls.clear();
      backgroundCalls.clear();

      telephony = Telephony.private(
        foregroundChannel,
        FakePlatform(operatingSystem: 'android'),
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(foregroundChannel, (MethodCall call) async {
        foregroundCalls.add(call);
        return true;
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(backgroundChannel, (MethodCall call) async {
        backgroundCalls.add(call);
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(foregroundChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(backgroundChannel, null);
    });

    test('registers top-level background callback handles and invokes startBackgroundService',
        () async {
      telephony.listenIncomingSms(
        onNewMessage: (_) {},
        onBackgroundMessage: _topLevelBackgroundHandler,
        listenInBackground: true,
      );

      // Flush microtasks for invokeMethod
      await Future<void>.delayed(Duration.zero);

      expect(foregroundCalls.length, 1);
      expect(foregroundCalls.single.method, 'startBackgroundService');
      final Map<Object?, Object?> args =
          foregroundCalls.single.arguments as Map<Object?, Object?>;
      expect(args['setupHandle'], isA<int>());
      expect(args['backgroundHandle'], isA<int>());

      final expectedBgHandle =
          PluginUtilities.getCallbackHandle(_topLevelBackgroundHandler)!;
      expect(args['backgroundHandle'], expectedBgHandle.toRawHandle());
    });

    test('registers static method background callback handles accurately',
        () async {
      telephony.listenIncomingSms(
        onNewMessage: (_) {},
        onBackgroundMessage: _StaticHandlerContainer.staticBackgroundHandler,
        listenInBackground: true,
      );

      await Future<void>.delayed(Duration.zero);

      expect(foregroundCalls.length, 1);
      expect(foregroundCalls.single.method, 'startBackgroundService');
      final Map<Object?, Object?> args =
          foregroundCalls.single.arguments as Map<Object?, Object?>;
      final expectedBgHandle = PluginUtilities.getCallbackHandle(
          _StaticHandlerContainer.staticBackgroundHandler)!;
      expect(args['backgroundHandle'], expectedBgHandle.toRawHandle());
    });

    test('throws ArgumentError when onBackgroundMessage is an anonymous closure',
        () {
      expect(
        () => telephony.listenIncomingSms(
          onNewMessage: (_) {},
          // Anonymous closure cannot be resolved by PluginUtilities.getCallbackHandle
          onBackgroundMessage: (SmsMessage msg) {},
          listenInBackground: true,
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            contains('Failed to setup background message handler!'),
          ),
        ),
      );
      expect(foregroundCalls, isEmpty);
    });

    test('invokes disableBackgroundService when listenInBackground is false',
        () async {
      telephony.listenIncomingSms(
        onNewMessage: (_) {},
        listenInBackground: false,
      );

      await Future<void>.delayed(Duration.zero);

      expect(foregroundCalls.length, 1);
      expect(foregroundCalls.single.method, 'disableBackgroundService');
      expect(foregroundCalls.single.arguments, isNull);
    });

    test('executes background isolate setup entrypoint and dispatches HANDLE_BACKGROUND_MESSAGE to registered callback',
        () async {
      telephony.listenIncomingSms(
        onNewMessage: (_) {},
        onBackgroundMessage: _topLevelBackgroundHandler,
        listenInBackground: true,
      );
      await Future<void>.delayed(Duration.zero);

      final Map<Object?, Object?> startArgs =
          foregroundCalls.single.arguments as Map<Object?, Object?>;
      final int setupRawHandle = startArgs['setupHandle'] as int;
      final int backgroundRawHandle = startArgs['backgroundHandle'] as int;

      // Resolve the real _flutterSmsSetupBackgroundChannel entrypoint from its registered CallbackHandle
      final Function? setupEntrypoint = PluginUtilities.getCallbackFromHandle(
        CallbackHandle.fromRawHandle(setupRawHandle),
      );
      expect(setupEntrypoint, isNotNull);

      // Execute the background isolate entrypoint using a dedicated test background channel
      MethodCall? registeredHandlerLastCall;
      const MethodChannel customBgChannel =
          MethodChannel('plugins.shounakmulay.com/background_sms_channel');

      // Invoke the real entrypoint
      setupEntrypoint!(backgroundChannel: customBgChannel);
      await Future<void>.delayed(Duration.zero);

      // Verify backgroundServiceInitialized was sent to host
      expect(
        backgroundCalls
            .any((call) => call.method == BACKGROUND_SERVICE_INITIALIZED),
        isTrue,
      );

      // Now simulate host-to-Flutter HANDLE_BACKGROUND_MESSAGE on backgroundChannel
      final ByteData incomingCallBytes =
          const StandardMethodCodec().encodeMethodCall(
        MethodCall(
          HANDLE_BACKGROUND_MESSAGE,
          <String, dynamic>{
            'handle': backgroundRawHandle,
            'message': <String, String>{
              'originating_address': '+18005551234',
              'message_body': 'Background isolate payload',
              'timestamp': '1700000999000',
              'service_center': '+18005550000',
              'status': '0',
            },
          },
        ),
      );

      final Completer<ByteData?> responseCompleter = Completer<ByteData?>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        backgroundChannel.name,
        incomingCallBytes,
        (ByteData? data) {
          registeredHandlerLastCall = const StandardMethodCodec().decodeMethodCall(incomingCallBytes);
          responseCompleter.complete(data);
        },
      );

      await responseCompleter.future;

      expect(registeredHandlerLastCall?.method, HANDLE_BACKGROUND_MESSAGE);
      expect(_lastBackgroundHandledMessage, isNotNull);
      expect(_lastBackgroundHandledMessage!.address, '+18005551234');
      expect(
          _lastBackgroundHandledMessage!.body, 'Background isolate payload');
      expect(_lastBackgroundHandledMessage!.date, 1700000999000);
      expect(
          _lastBackgroundHandledMessage!.serviceCenterAddress, '+18005550000');
      expect(
          _lastBackgroundHandledMessage!.status, SmsStatus.STATUS_COMPLETE);
    });

    test('background isolate entrypoint catches exceptions thrown by background handler without crashing isolate',
        () async {
      telephony.listenIncomingSms(
        onNewMessage: (_) {},
        onBackgroundMessage: _throwingTopLevelBackgroundHandler,
        listenInBackground: true,
      );
      await Future<void>.delayed(Duration.zero);

      final Map<Object?, Object?> startArgs =
          foregroundCalls.single.arguments as Map<Object?, Object?>;
      final int setupRawHandle = startArgs['setupHandle'] as int;
      final int backgroundRawHandle = startArgs['backgroundHandle'] as int;

      final Function setupEntrypoint = PluginUtilities.getCallbackFromHandle(
        CallbackHandle.fromRawHandle(setupRawHandle),
      )!;
      setupEntrypoint(backgroundChannel: backgroundChannel);
      await Future<void>.delayed(Duration.zero);

      final ByteData incomingCallBytes =
          const StandardMethodCodec().encodeMethodCall(
        MethodCall(
          HANDLE_BACKGROUND_MESSAGE,
          <String, dynamic>{
            'handle': backgroundRawHandle,
            'message': <String, String>{
              'originating_address': '+18005559999',
              'message_body': 'Trigger error',
              'timestamp': '1700000999000',
              'status': '0',
            },
          },
        ),
      );

      final Completer<ByteData?> responseCompleter = Completer<ByteData?>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        backgroundChannel.name,
        incomingCallBytes,
        responseCompleter.complete,
      );

      final ByteData? reply = await responseCompleter.future;
      // Should return a clean null envelope instead of an unhandled exception envelope
      expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
    });
  });

  group('Category 2.3: PlatformException, MissingPluginException & Host Null/Malformed Resilience',
      () {
    const MethodChannel channel = MethodChannel('test_resilience_channel');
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

    test('returns defensive defaults (empty list or UNKNOWN enum) when native returns null',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async => null);

      expect(await telephony.getInboxSms(), isEmpty);
      expect(await telephony.getSentSms(), isEmpty);
      expect(await telephony.getDraftSms(), isEmpty);
      expect(await telephony.getConversations(), isEmpty);
      expect(await telephony.isSmsCapable, isNull);
      expect(await telephony.cellularDataState, DataState.UNKNOWN);
      expect(await telephony.callState, CallState.UNKNOWN);
      expect(await telephony.dataActivity, DataActivity.UNKNOWN);
      expect(await telephony.networkOperator, isNull);
      expect(await telephony.networkOperatorName, isNull);
      expect(await telephony.dataNetworkType, NetworkType.UNKNOWN);
      expect(await telephony.phoneType, PhoneType.UNKNOWN);
      expect(await telephony.simOperator, isNull);
      expect(await telephony.simOperatorName, isNull);
      expect(await telephony.simState, SimState.UNKNOWN);
      expect(await telephony.isNetworkRoaming, isNull);
      expect(await telephony.signalStrengths, isEmpty);
      expect(await telephony.serviceState, ServiceState.UNKNOWN);
      expect(await telephony.requestSmsPermissions, isNull);
      expect(await telephony.requestPhonePermissions, isNull);
      expect(await telephony.requestPhoneAndSmsPermissions, isNull);
    });

    test('cellularDataState and other enum getters safely clamp -1 and out-of-range indices to UNKNOWN',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == GET_SIGNAL_STRENGTH) {
          return <int>[-1, 999];
        }
        return -1;
      });

      expect(await telephony.cellularDataState, DataState.UNKNOWN);
      expect(await telephony.callState, CallState.UNKNOWN);
      expect(await telephony.dataActivity, DataActivity.UNKNOWN);
      expect(await telephony.dataNetworkType, NetworkType.UNKNOWN);
      expect(await telephony.phoneType, PhoneType.UNKNOWN);
      expect(await telephony.simState, SimState.UNKNOWN);
      expect(await telephony.serviceState, ServiceState.UNKNOWN);
      expect(await telephony.signalStrengths, [
        SignalStrength.NONE_OR_UNKNOWN,
        SignalStrength.NONE_OR_UNKNOWN,
      ]);
    });

    test('Telephony.handler safely returns null when invoked before listeners are attached',
        () async {
      expect(
        await telephony.handler(const MethodCall(SMS_SENT)),
        isNull,
      );
      expect(
        await telephony.handler(const MethodCall(SMS_DELIVERED)),
        isNull,
      );
      expect(
        await telephony.handler(
          const MethodCall(
            ON_MESSAGE,
            <String, dynamic>{
              'message': <String, String>{
                'originating_address': '123',
                'message_body': 'hi',
                'timestamp': '100',
                'status': '0',
              },
            },
          ),
        ),
        isNull,
      );
    });

    test('propagates PlatformException across diverse native failure codes without hanging',
        () async {
      const errorCodes = <String>[
        'PERMISSION_DENIED',
        'SERVICE_UNAVAILABLE',
        'INVALID_ARGUMENT',
        'SMS_SEND_FAILED',
        'NO_DEFAULT_SIM',
        'USER_CANCELLED',
      ];

      for (final code in errorCodes) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (MethodCall call) async {
          throw PlatformException(
            code: code,
            message: 'Simulated failure for ${call.method}',
          );
        });

        await expectLater(
          telephony.getInboxSms(),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
        await expectLater(
          telephony.sendSms(to: '12345', message: 'hi'),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
        await expectLater(
          telephony.openDialer('12345'),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
        await expectLater(
          telephony.dialPhoneNumber('12345'),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
      }
    });

    test('surfaces MissingPluginException when native plugin is not registered',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);

      await expectLater(
        telephony.getInboxSms(),
        throwsA(isA<MissingPluginException>()),
      );
      await expectLater(
        telephony.isSmsCapable,
        throwsA(isA<MissingPluginException>()),
      );
    });
  });
}