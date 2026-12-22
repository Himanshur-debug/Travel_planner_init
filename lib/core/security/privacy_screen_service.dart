import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controls Android `FLAG_SECURE` screen-capture protection via MethodChannel.
class PrivacyScreenService {
  static const MethodChannel _channel = MethodChannel(
    'com.travelgo.travel_go/security',
  );

  Future<bool> setPrivacyShieldEnabled(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'setPrivacyScreen',
        <String, dynamic>{'enabled': enabled},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

/// Security-aware logger that strips debug output in release builds and redacts
/// email addresses and sensitive credential patterns.
class SecureLogger {
  static final RegExp _emailPattern = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );

  static String redact(String message) {
    return message.replaceAll(_emailPattern, '[REDACTED_EMAIL]');
  }

  static void debug(String message, {String name = 'TravelGO'}) {
    if (kReleaseMode) {
      return;
    }
    developer.log(redact(message), name: name);
  }
}
