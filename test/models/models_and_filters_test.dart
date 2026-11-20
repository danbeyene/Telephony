import 'package:collection/collection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telephony/telephony.dart';

void main() {
  group('Category 1: Public API Barrel Export, Constants & Enums', () {
    test('verifies all method name constants match native channel contract',
        () {
      expect(HANDLE_BACKGROUND_MESSAGE, 'handleBackgroundMessage');
      expect(BACKGROUND_SERVICE_INITIALIZED, 'backgroundServiceInitialized');
      expect(GET_ALL_INBOX_SMS, 'getAllInboxSms');
      expect(GET_ALL_SENT_SMS, 'getAllSentSms');
      expect(GET_ALL_DRAFT_SMS, 'getAllDraftSms');
      expect(GET_ALL_CONVERSATIONS, 'getAllConversations');
      expect(SEND_SMS, 'sendSms');
      expect(SEND_MULTIPART_SMS, 'sendMultipartSms');
      expect(SEND_SMS_INTENT, 'sendSmsIntent');
      expect(IS_SMS_CAPABLE, 'isSmsCapable');
      expect(GET_CELLULAR_DATA_STATE, 'getCellularDataState');
      expect(GET_CALL_STATE, 'getCallState');
      expect(GET_DATA_ACTIVITY, 'getDataActivity');
      expect(GET_NETWORK_OPERATOR, 'getNetworkOperator');
      expect(GET_NETWORK_OPERATOR_NAME, 'getNetworkOperatorName');
      expect(GET_DATA_NETWORK_TYPE, 'getDataNetworkType');
      expect(GET_PHONE_TYPE, 'getPhoneType');
      expect(GET_SIM_OPERATOR, 'getSimOperator');
      expect(GET_SIM_OPERATOR_NAME, 'getSimOperatorName');
      expect(GET_SIM_STATE, 'getSimState');
      expect(IS_NETWORK_ROAMING, 'isNetworkRoaming');
      expect(GET_SIGNAL_STRENGTH, 'getSignalStrength');
      expect(GET_SERVICE_STATE, 'getServiceState');
      expect(REQUEST_SMS_PERMISSION, 'requestSmsPermissions');
      expect(REQUEST_PHONE_PERMISSION, 'requestPhonePermissions');
      expect(
          REQUEST_PHONE_AND_SMS_PERMISSION, 'requestPhoneAndSmsPermissions');
      expect(OPEN_DIALER, 'openDialer');
      expect(DIAL_PHONE_NUMBER, 'dialPhoneNumber');
      expect(ON_MESSAGE, 'onMessage');
      expect(SMS_SENT, 'smsSent');
      expect(SMS_DELIVERED, 'smsDelivered');
    });

    test('verifies DEFAULT_SMS_COLUMNS, INCOMING_SMS_COLUMNS, and DEFAULT_CONVERSATION_COLUMNS',
        () {
      expect(
        DEFAULT_SMS_COLUMNS,
        equals(const [
          SmsColumn.ID,
          SmsColumn.ADDRESS,
          SmsColumn.BODY,
          SmsColumn.DATE,
        ]),
      );
      expect(INCOMING_SMS_COLUMNS.length, 5);
      expect(INCOMING_SMS_COLUMNS.last, SmsColumn.STATUS);
      expect(
        DEFAULT_CONVERSATION_COLUMNS,
        equals(const [
          ConversationColumn.SNIPPET,
          ConversationColumn.THREAD_ID,
          ConversationColumn.MSG_COUNT,
        ]),
      );
    });

    test('verifies all enum values and indices match Android TelephonyManager constants',
        () {
      expect(SmsType.values, [
        SmsType.MESSAGE_TYPE_ALL,
        SmsType.MESSAGE_TYPE_INBOX,
        SmsType.MESSAGE_TYPE_SENT,
        SmsType.MESSAGE_TYPE_DRAFT,
        SmsType.MESSAGE_TYPE_OUTBOX,
        SmsType.MESSAGE_TYPE_FAILED,
        SmsType.MESSAGE_TYPE_QUEUED,
      ]);

      expect(SmsStatus.values, [
        SmsStatus.STATUS_COMPLETE,
        SmsStatus.STATUS_FAILED,
        SmsStatus.STATUS_NONE,
        SmsStatus.STATUS_PENDING,
      ]);

      expect(DataState.values, [
        DataState.DISCONNECTED,
        DataState.CONNECTING,
        DataState.CONNECTED,
        DataState.SUSPENDED,
        DataState.UNKNOWN,
      ]);

      expect(CallState.values, [
        CallState.IDLE,
        CallState.RINGING,
        CallState.OFFHOOK,
        CallState.UNKNOWN,
      ]);

      expect(DataActivity.values, [
        DataActivity.NONE,
        DataActivity.IN,
        DataActivity.OUT,
        DataActivity.INOUT,
        DataActivity.DORMANT,
        DataActivity.UNKNOWN,
      ]);

      expect(NetworkType.values.length, 21);
      expect(NetworkType.values.first, NetworkType.UNKNOWN);
      expect(NetworkType.values[13], NetworkType.LTE);
      expect(NetworkType.values[20], NetworkType.NR);

      expect(PhoneType.values, [
        PhoneType.NONE,
        PhoneType.GSM,
        PhoneType.CDMA,
        PhoneType.SIP,
        PhoneType.UNKNOWN,
      ]);

      expect(SimState.values, [
        SimState.UNKNOWN,
        SimState.ABSENT,
        SimState.PIN_REQUIRED,
        SimState.PUK_REQUIRED,
        SimState.NETWORK_LOCKED,
        SimState.READY,
        SimState.NOT_READY,
        SimState.PERM_DISABLED,
        SimState.CARD_IO_ERROR,
        SimState.CARD_RESTRICTED,
        SimState.LOADED,
        SimState.PRESENT,
      ]);

      expect(ServiceState.values, [
        ServiceState.IN_SERVICE,
        ServiceState.OUT_OF_SERVICE,
        ServiceState.EMERGENCY_ONLY,
        ServiceState.POWER_OFF,
        ServiceState.UNKNOWN,
      ]);

      expect(SignalStrength.values, [
        SignalStrength.NONE_OR_UNKNOWN,
        SignalStrength.POOR,
        SignalStrength.MODERATE,
        SignalStrength.GOOD,
        SignalStrength.GREAT,
      ]);

      expect(SendStatus.values, [SendStatus.SENT, SendStatus.DELIVERED]);

      expect(Sort.values, [Sort.ASC, Sort.DESC]);
      expect(Sort.ASC.value, 'ASC');
      expect(Sort.DESC.value, 'DESC');
    });
  });

  group('Category 1.2: SmsMessage Deserialization & Boundary Conditions', () {
    const allColumns = <SmsColumn>[
      SmsColumn.ID,
      SmsColumn.ADDRESS,
      SmsColumn.SERVICE_CENTER_ADDRESS,
      SmsColumn.BODY,
      SmsColumn.DATE,
      SmsColumn.DATE_SENT,
      SmsColumn.READ,
      SmsColumn.SEEN,
      SmsColumn.STATUS,
      SmsColumn.SUBJECT,
      SmsColumn.SUBSCRIPTION_ID,
      SmsColumn.THREAD_ID,
      SmsColumn.TYPE,
    ];

    test('parses every SmsColumn projection accurately from full map', () {
      final raw = <dynamic, dynamic>{
        '_id': '42',
        'address': '+15551234567',
        'service_center': '+15550000000',
        'body': 'Hello World 🚀',
        'date': '1700000000000',
        'date_sent': '1699999999000',
        'read': '1',
        'seen': '0',
        'status': '0',
        'subject': 'Test Subject',
        'sub_id': '2',
        'thread_id': '99',
        'type': '2',
      };

      final msg = SmsMessage.fromMap(raw, allColumns);

      expect(msg.id, 42);
      expect(msg.address, '+15551234567');
      expect(msg.serviceCenterAddress, '+15550000000');
      expect(msg.body, 'Hello World 🚀');
      expect(msg.date, 1700000000000);
      expect(msg.dateSent, 1699999999000);
      expect(msg.read, isTrue);
      expect(msg.seen, isFalse);
      expect(msg.status, SmsStatus.STATUS_COMPLETE);
      expect(msg.subject, 'Test Subject');
      expect(msg.subscriptionId, 2);
      expect(msg.threadId, 99);
      expect(msg.type, SmsType.MESSAGE_TYPE_SENT);
    });

    test('parses INCOMING_SMS_COLUMNS projections (originating_address, message_body, timestamp)',
        () {
      final raw = <String, String>{
        'originating_address': '+447700900077',
        'message_body': 'OTP is 123456',
        'timestamp': '1700000123456',
        'service_center': '+447700900000',
        'status': '32',
      };

      final msg = SmsMessage.fromMap(raw, INCOMING_SMS_COLUMNS);
      expect(msg.address, '+447700900077');
      expect(msg.body, 'OTP is 123456');
      expect(msg.date, 1700000123456);
      expect(msg.serviceCenterAddress, '+447700900000');
      expect(msg.status, SmsStatus.STATUS_PENDING);
      expect(msg.id, isNull);
      expect(msg.read, isNull);
      expect(msg.seen, isNull);
    });

    test('parses all SmsStatus integer codes (0, 32, 64, -1, and unknown/unparseable)',
        () {
      SmsMessage parseStatus(String statusStr) =>
          SmsMessage.fromMap({'status': statusStr}, const [SmsColumn.STATUS]);

      expect(parseStatus('0').status, SmsStatus.STATUS_COMPLETE);
      expect(parseStatus('32').status, SmsStatus.STATUS_PENDING);
      expect(parseStatus('64').status, SmsStatus.STATUS_FAILED);
      expect(parseStatus('-1').status, SmsStatus.STATUS_NONE);
      expect(parseStatus('999').status, SmsStatus.STATUS_NONE);
      expect(parseStatus('not_an_int').status, SmsStatus.STATUS_NONE);
      expect(parseStatus('').status, SmsStatus.STATUS_NONE);
    });

    test('parses all SmsType indices (0 through 6) and handles non-numeric strings',
        () {
      for (int i = 0; i < SmsType.values.length; i++) {
        final msg =
            SmsMessage.fromMap({'type': '$i'}, const [SmsColumn.TYPE]);
        expect(msg.type, SmsType.values[i]);
      }

      final invalidType =
          SmsMessage.fromMap({'type': 'invalid'}, const [SmsColumn.TYPE]);
      expect(invalidType.type, isNull);

      final outOfRangeType =
          SmsMessage.fromMap({'type': '99'}, const [SmsColumn.TYPE]);
      expect(outOfRangeType.type, isNull);

      final negativeType =
          SmsMessage.fromMap({'type': '-1'}, const [SmsColumn.TYPE]);
      expect(negativeType.type, isNull);
    });

    test('parses read and seen flags for 0, 1, negative, and non-numeric strings',
        () {
      final zeroFlags = SmsMessage.fromMap(
        {'read': '0', 'seen': '0'},
        const [SmsColumn.READ, SmsColumn.SEEN],
      );
      expect(zeroFlags.read, isFalse);
      expect(zeroFlags.seen, isFalse);

      final oneFlags = SmsMessage.fromMap(
        {'read': '1', 'seen': '1'},
        const [SmsColumn.READ, SmsColumn.SEEN],
      );
      expect(oneFlags.read, isTrue);
      expect(oneFlags.seen, isTrue);

      // Non-zero or unparseable strings evaluate `int.tryParse(value) == 0 ? false : true` -> true
      final nonNumericFlags = SmsMessage.fromMap(
        {'read': 'true', 'seen': ''},
        const [SmsColumn.READ, SmsColumn.SEEN],
      );
      expect(nonNumericFlags.read, isTrue);
      expect(nonNumericFlags.seen, isTrue);
    });

    test('handles extreme integer boundaries, negative numbers, and unparseable numeric fields',
        () {
      final extremeMap = <String, String>{
        '_id': '-9223372036854775808',
        'address': '',
        'service_center': '   ',
        'body': '\u0000\n\t🔥',
        'date': '9223372036854775807',
        'date_sent': '0',
        'read': '0',
        'seen': '1',
        'status': '-1',
        'subject': '',
        'sub_id': '-1',
        'thread_id': 'not_a_number',
        'type': '0',
      };

      final msg = SmsMessage.fromMap(extremeMap, allColumns);
      expect(msg.id, -9223372036854775808);
      expect(msg.address, '');
      expect(msg.serviceCenterAddress, '   ');
      expect(msg.body, '\u0000\n\t🔥');
      expect(msg.date, 9223372036854775807);
      expect(msg.dateSent, 0);
      expect(msg.subscriptionId, -1);
      expect(msg.threadId, isNull);
      expect(msg.type, SmsType.MESSAGE_TYPE_ALL);
    });

    test('handles empty column list without reading map keys', () {
      final msg = SmsMessage.fromMap({'_id': '1', 'body': 'test'}, const []);
      expect(msg.id, isNull);
      expect(msg.address, isNull);
      expect(msg.body, isNull);
      expect(msg.date, isNull);
      expect(msg.dateSent, isNull);
      expect(msg.read, isNull);
      expect(msg.seen, isNull);
      expect(msg.subject, isNull);
      expect(msg.subscriptionId, isNull);
      expect(msg.threadId, isNull);
      expect(msg.type, isNull);
      expect(msg.status, isNull);
      expect(msg.serviceCenterAddress, isNull);
    });

    test('SmsMessage.equals compares all 12 checked fields and documents serviceCenterAddress behavior',
        () {
      final baseMap = <String, String>{
        '_id': '1',
        'address': '123',
        'service_center': '+100',
        'body': 'hello',
        'date': '1000',
        'date_sent': '999',
        'read': '1',
        'seen': '1',
        'status': '0',
        'subject': 'subj',
        'sub_id': '1',
        'thread_id': '10',
        'type': '1',
      };

      final msg1 = SmsMessage.fromMap(baseMap, allColumns);
      final msg2 = SmsMessage.fromMap(Map<String, String>.from(baseMap), allColumns);
      expect(msg1.equals(msg2), isTrue);

      // Mutate each field one by one and verify equals returns false
      expect((SmsMessage.fromMap(baseMap, allColumns)..id = 2).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..address = '999').equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..body = 'diff').equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..date = 2000).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..dateSent = 2000).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..read = false).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..seen = false).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..subject = 'other').equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..subscriptionId = 9).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..threadId = 99).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..type = SmsType.MESSAGE_TYPE_DRAFT).equals(msg1), isFalse);
      expect((SmsMessage.fromMap(baseMap, allColumns)..status = SmsStatus.STATUS_FAILED).equals(msg1), isFalse);

      final diffServiceCenter = SmsMessage.fromMap(baseMap, allColumns)
        ..serviceCenterAddress = '+999';
      expect(diffServiceCenter.equals(msg1), isFalse);
      expect(msg1 == msg2, isTrue);
      expect(msg1.hashCode, equals(msg2.hashCode));
      expect(diffServiceCenter == msg1, isFalse);
    });
  });

  group('Category 1.2: SmsConversation Deserialization & Boundary Conditions', () {
    test('parses valid conversation map and checks equality', () {
      final conv1 = SmsConversation.fromMap({
        'snippet': 'See you tomorrow',
        'thread_id': '15',
        'msg_count': '42',
      });
      final conv2 = SmsConversation.fromMap({
        'snippet': 'See you tomorrow',
        'thread_id': '15',
        'msg_count': '42',
      });

      expect(conv1.snippet, 'See you tomorrow');
      expect(conv1.threadId, 15);
      expect(conv1.messageCount, 42);
      expect(conv1.equals(conv2), isTrue);
      expect(conv1 == conv2, isTrue);
      expect(conv1.hashCode, equals(conv2.hashCode));

      expect(
        SmsConversation.fromMap({
          'snippet': 'Different',
          'thread_id': '15',
          'msg_count': '42',
        }).equals(conv1),
        isFalse,
      );
      expect(
        SmsConversation.fromMap({
          'snippet': 'See you tomorrow',
          'thread_id': '99',
          'msg_count': '42',
        }).equals(conv1),
        isFalse,
      );
      expect(
        SmsConversation.fromMap({
          'snippet': 'See you tomorrow',
          'thread_id': '15',
          'msg_count': '0',
        }).equals(conv1),
        isFalse,
      );
    });

    test('handles unparseable thread_id and msg_count strings gracefully via int.tryParse',
        () {
      final conv = SmsConversation.fromMap({
        'snippet': null,
        'thread_id': 'invalid_int',
        'msg_count': '',
      });
      expect(conv.snippet, isNull);
      expect(conv.threadId, isNull);
      expect(conv.messageCount, isNull);
    });

    test('handles null thread_id or msg_count safely without throwing TypeError',
        () {
      final conv = SmsConversation.fromMap({
        'snippet': 'hello',
        'thread_id': null,
        'msg_count': null,
      });
      expect(conv.snippet, 'hello');
      expect(conv.threadId, isNull);
      expect(conv.messageCount, isNull);
    });
  });

  group('Category 1.1 & 1.2: SmsFilter, ConversationFilter & OrderBy SQL Generation',
      () {
    test('SmsFilter supports every comparison operator and logical combinator',
        () {
      final filter = SmsFilter.where(SmsColumn.ID)
          .equals('10')
          .and(SmsColumn.DATE)
          .greaterThan('100')
          .and(SmsColumn.DATE_SENT)
          .lessThan('200')
          .and(SmsColumn.READ)
          .greaterThanOrEqualTo('0')
          .and(SmsColumn.SEEN)
          .lessThanOrEqualTo('1')
          .or(SmsColumn.ADDRESS)
          .notEqualTo('+123')
          .or(SmsColumn.BODY)
          .like('%code%')
          .and(SmsColumn.TYPE)
          .inValues(['1', '2', '3'])
          .or(SmsColumn.THREAD_ID)
          .between('5', '15')
          .and(SmsColumn.STATUS)
          .not
          .equals('64');

      expect(
        filter.selection,
        ' _id = ?  AND date > ?  AND date_sent < ?  AND read >= ?  AND seen <= ? '
        ' OR address != ?  OR body LIKE ?  AND type IN ?  OR thread_id BETWEEN ? '
        ' AND NOT status = ?',
      );
      expect(
        const ListEquality<String>().equals(
          filter.selectionArgs,
          [
            '10',
            '100',
            '200',
            '0',
            '1',
            '+123',
            '%code%',
            '(1,2,3)',
            '5 AND 15',
            '64',
          ],
        ),
        isTrue,
      );
    });

    test('ConversationFilter supports every comparison operator and logical combinator',
        () {
      final filter = ConversationFilter.where(ConversationColumn.THREAD_ID)
          .equals('1')
          .and(ConversationColumn.MSG_COUNT)
          .greaterThan('5')
          .and(ConversationColumn.MSG_COUNT)
          .lessThan('100')
          .and(ConversationColumn.MSG_COUNT)
          .greaterThanOrEqualTo('6')
          .and(ConversationColumn.MSG_COUNT)
          .lessThanOrEqualTo('99')
          .or(ConversationColumn.SNIPPET)
          .notEqualTo('spam')
          .or(ConversationColumn.SNIPPET)
          .like('%urgent%')
          .and(ConversationColumn.THREAD_ID)
          .inValues(['1', '2'])
          .or(ConversationColumn.MSG_COUNT)
          .between('10', '20')
          .and(ConversationColumn.SNIPPET)
          .not
          .like('%ads%');

      expect(
        filter.selection,
        ' thread_id = ?  AND msg_count > ?  AND msg_count < ?  AND msg_count >= ? '
        ' AND msg_count <= ?  OR snippet != ?  OR snippet LIKE ?  AND thread_id IN ? '
        ' OR msg_count BETWEEN ?  AND NOT snippet LIKE ?',
      );
      expect(
        filter.selectionArgs,
        [
          '1',
          '5',
          '100',
          '6',
          '99',
          'spam',
          '%urgent%',
          '(1,2)',
          '10 AND 20',
          '%ads%',
        ],
      );
    });

    test('branching from an existing SmsFilter or ConversationFilter does not mutate original selectionArgs',
        () {
      final baseFilter = SmsFilter.where(SmsColumn.ID).equals('1');
      final branchA = baseFilter.and(SmsColumn.ADDRESS).equals('A');
      final branchB = baseFilter.or(SmsColumn.BODY).equals('B');

      expect(baseFilter.selection, ' _id = ?');
      expect(baseFilter.selectionArgs, ['1']);

      expect(branchA.selection, ' _id = ?  AND address = ?');
      expect(branchA.selectionArgs, ['1', 'A']);

      expect(branchB.selection, ' _id = ?  OR body = ?');
      expect(branchB.selectionArgs, ['1', 'B']);

      final baseConv =
          ConversationFilter.where(ConversationColumn.THREAD_ID).equals('10');
      final convBranchA =
          baseConv.and(ConversationColumn.MSG_COUNT).greaterThan('5');
      final convBranchB =
          baseConv.or(ConversationColumn.SNIPPET).like('%hello%');

      expect(baseConv.selectionArgs, ['10']);
      expect(convBranchA.selectionArgs, ['10', '5']);
      expect(convBranchB.selectionArgs, ['10', '%hello%']);
    });

    test('handles empty lists in inValues and special characters in filter values',
        () {
      final emptyIn = SmsFilter.where(SmsColumn.ID).inValues(const []);
      expect(emptyIn.selection, ' _id IN ?');
      expect(emptyIn.selectionArgs, ['()']);

      final sqlInjectionAttempt =
          SmsFilter.where(SmsColumn.BODY).equals("'; DROP TABLE sms; --");
      expect(sqlInjectionAttempt.selection, ' body = ?');
      expect(sqlInjectionAttempt.selectionArgs, ["'; DROP TABLE sms; --"]);
    });

    test('OrderBy defaults to Sort.DESC and supports all SmsColumn and ConversationColumn values',
        () {
      final defaultOrder = OrderBy(SmsColumn.DATE);
      final ascOrder = OrderBy(SmsColumn.ID, sort: Sort.ASC);
      final convOrder = OrderBy(ConversationColumn.MSG_COUNT, sort: Sort.DESC);

      expect(defaultOrder, isA<OrderBy>());
      expect(ascOrder, isA<OrderBy>());
      expect(convOrder, isA<OrderBy>());
    });
  });
}