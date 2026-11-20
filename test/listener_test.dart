import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform/platform.dart';
import 'package:telephony/telephony.dart';

import 'mocks/messages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MethodChannel methodChannel;
  late Telephony telephony;
  final List<MethodCall> log = <MethodCall>[];
  late SmsSendStatusListener listener;

  setUp(() {
    methodChannel = const MethodChannel("testChannel");
    telephony = Telephony.private(
        methodChannel, FakePlatform(operatingSystem: "android"));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (call) async {
      log.add(call);
      return telephony.handler(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    log.clear();
  });

  group("should listen to", () {
    test("sms sent status", () async {
      SendStatus? receivedStatus;
      listener = (status) {
        receivedStatus = status;
      };

      final args = {
        "address": "0000000000",
        "message_body": "Test message",
        "listen_status": true,
        "sub_id": -1,
      };

      await telephony.sendSms(
          to: "0000000000", message: "Test message", statusListener: listener);

      expect(log, [isMethodCall(SEND_SMS, arguments: args)]);

      // called by native side
      await methodChannel.invokeMethod(SMS_SENT);

      expect(log.length, 2);
      expect(log.last, isMethodCall(SMS_SENT, arguments: null));
      expect(receivedStatus, SendStatus.SENT);
    });

    test("sms delivered status", () async {
      SendStatus? receivedStatus;
      listener = (status) {
        receivedStatus = status;
      };

      final args = {
        "address": "0000000000",
        "message_body": "Test message",
        "listen_status": true,
        "sub_id": -1,
      };

      await telephony.sendSms(
          to: "0000000000", message: "Test message", statusListener: listener);

      expect(log, [isMethodCall(SEND_SMS, arguments: args)]);

      await methodChannel.invokeMethod(SMS_DELIVERED);

      expect(log.length, 2);
      expect(log.last, isMethodCall(SMS_DELIVERED, arguments: null));
      expect(receivedStatus, SendStatus.DELIVERED);
    });

    test("incoming sms", () async {
      SmsMessage? receivedMessage;
      telephony.listenIncomingSms(
          onNewMessage: (message) {
            receivedMessage = message;
          },
          listenInBackground: false);

      await methodChannel
          .invokeMethod(ON_MESSAGE, {"message": mockIncomingMessage});

      expect(receivedMessage, isNotNull);
      expect(receivedMessage!.body, mockIncomingMessage["message_body"]);
      expect(
          receivedMessage!.address, mockIncomingMessage["originating_address"]);
      expect(receivedMessage!.status, SmsStatus.STATUS_COMPLETE);
    });
  });
}
