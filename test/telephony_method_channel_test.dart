import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telephony/telephony_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final MethodChannelTelephony platform = MethodChannelTelephony();
  const MethodChannel channel = MethodChannel('telephony');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      if (methodCall.method == 'getPlatformVersion') {
        return '42';
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('MethodChannelTelephony', () {
    test('exposes visibleForTesting methodChannel with exact name "telephony"',
        () {
      expect(platform.methodChannel.name, equals('telephony'));
      expect(platform.methodChannel.codec, isA<StandardMethodCodec>());
    });

    test('getPlatformVersion returns platform version string from host',
        () async {
      expect(await platform.getPlatformVersion(), '42');
    });

    test('getPlatformVersion returns null when host returns null', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        return null;
      });
      expect(await platform.getPlatformVersion(), isNull);
    });

    test('getPlatformVersion surfaces PlatformException from host', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        throw PlatformException(
          code: 'VERSION_UNAVAILABLE',
          message: 'Failed to retrieve OS version',
          details: {'os': 'android'},
        );
      });

      await expectLater(
        platform.getPlatformVersion(),
        throwsA(
          isA<PlatformException>()
              .having((e) => e.code, 'code', 'VERSION_UNAVAILABLE')
              .having(
                  (e) => e.message, 'message', 'Failed to retrieve OS version'),
        ),
      );
    });

    test(
        'getPlatformVersion throws MissingPluginException when handler unmounted',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);

      await expectLater(
        platform.getPlatformVersion(),
        throwsA(isA<MissingPluginException>()),
      );
    });
  });
}
