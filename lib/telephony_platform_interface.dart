import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'telephony_method_channel.dart';

abstract class TelephonyPlatform extends PlatformInterface {
  /// Constructs a TelephonyPlatform.
  TelephonyPlatform() : super(token: _token);

  static final Object _token = Object();

  static TelephonyPlatform _instance = MethodChannelTelephony();

  /// The default instance of [TelephonyPlatform] to use.
  ///
  /// Defaults to [MethodChannelTelephony].
  static TelephonyPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [TelephonyPlatform] when
  /// they register themselves.
  static set instance(TelephonyPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
