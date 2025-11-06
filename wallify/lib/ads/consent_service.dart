import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// UMP (User Messaging Platform) - Gestion du consentement RGPD
class ConsentService {
  ConsentService._();
  static final ConsentService instance = ConsentService._();

  static final String _debugGeo = const String.fromEnvironment('UMP_DEBUG_GEOGRAPHY');
  static final String _testDevice = const String.fromEnvironment('UMP_TEST_DEVICE_HASH');

  ConsentDebugSettings? _buildDebug() {
    DebugGeography? geo;
    switch (_debugGeo.toUpperCase()) {
      case 'EEA':
        geo = DebugGeography.debugGeographyEea;
        break;
      case 'NOT_EEA':
      case 'OTHER':
        geo = DebugGeography.debugGeographyOther;
        break;
      case 'DISABLED':
      default:
        geo = DebugGeography.debugGeographyDisabled;
    }

    final ids = <String>[];
    if (_testDevice.isNotEmpty) ids.add(_testDevice);
    if (ids.isEmpty && kDebugMode) {
      // You can put your device hash here during development.
    }
    return ConsentDebugSettings(debugGeography: geo, testIdentifiers: ids);
  }

  Future<void> requestAndShowIfRequired(BuildContext context) async {
    final params = ConsentRequestParameters(
      consentDebugSettings: _buildDebug(),
      tagForUnderAgeOfConsent: false,
    );

    final completer = Completer<void>();

    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        ConsentForm.loadAndShowConsentFormIfRequired((formError) {
          if (formError != null && kDebugMode) {
            debugPrint('UMP load/show error: ${formError.errorCode}: ${formError.message}');
          }
          completer.complete();
        });
      },
      (FormError error) {
        if (kDebugMode) {
          debugPrint('UMP request error: ${error.errorCode}: ${error.message}');
        }
        completer.complete();
      },
    );

    return completer.future;
  }

  Future<bool> isPrivacyOptionsRequired() async {
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    return status == PrivacyOptionsRequirementStatus.required;
  }

  Future<void> showPrivacyOptions() async {
    final completer = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((formError) {
      if (formError != null && kDebugMode) {
        debugPrint('UMP privacy options error: ${formError.errorCode}: ${formError.message}');
      }
      completer.complete();
    });
    return completer.future;
  }
}
