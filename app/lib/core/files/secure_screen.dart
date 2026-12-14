import 'package:flutter/services.dart';

/// Blocks screenshots and screen recording (Android FLAG_SECURE) while a Premium file is open.
class SecureScreen {
  static const _channel = MethodChannel('com.kulmis.dugsisare/secure');

  static Future<void> set(bool on) async {
    try {
      await _channel.invokeMethod<void>('setSecure', on);
    } on MissingPluginException {
      // Tests and non-Android platforms.
    } on PlatformException {
      // Never crash the reader over this.
    }
  }
}
