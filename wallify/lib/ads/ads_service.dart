import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

// Test ad unit IDs by default. Override with --dart-define to use your own.
const String kBannerUnitId = String.fromEnvironment(
  'ADMOB_BANNER_ID',
  defaultValue: 'ca-app-pub-3940256099942544/6300978111',
);
const String kInterstitialUnitId = String.fromEnvironment(
  'ADMOB_INTERSTITIAL_ID',
  defaultValue: 'ca-app-pub-3940256099942544/1033173712',
);

class InterstitialService {
  InterstitialAd? _ad;
  bool _loading = false;

  static final InterstitialService instance = InterstitialService._();
  InterstitialService._();

  Future<void> load() async {
    if (_ad != null || _loading) return;
    // Respect user consent before requesting ads
    if (!(await ConsentInformation.instance.canRequestAds())) {
      return;
    }
    _loading = true;
    await InterstitialAd.load(
      adUnitId: kInterstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _loading = false;
        },
        onAdFailedToLoad: (err) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('Interstitial failed to load: ${err.message}');
          }
          _loading = false;
          _ad = null;
        },
      ),
    );
  }

  Future<void> showThen(Future<void> Function() action) async {
    // Ensure an ad is loaded
    if (_ad == null) {
      await load();
    }
    final ad = _ad;
    if (ad == null) {
      await action();
      return;
    }
    final completer = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) async {
        ad.dispose();
        _ad = null;
        await action();
        completer.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, err) async {
        ad.dispose();
        _ad = null;
        await action();
        completer.complete();
      },
    );
    ad.show();
    return completer.future;
  }
}
