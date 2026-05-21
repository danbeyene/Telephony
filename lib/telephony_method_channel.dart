import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'telephony_platform_interface.dart';

/// An implementation of [TelephonyPlatform] that uses method channels.
class MethodChannelTelephony extends TelephonyPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('telephony');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
