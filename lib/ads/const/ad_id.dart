import 'package:flutter/foundation.dart';
import '../../core/constants/app_constants.dart';
import 'ad_id_name.dart';

bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

Map<String, Map<String, String>> get myAdsId => {
      Environment.dev: _isIOS
          ? {
              MyAdIdName.appOpenResume:
                  'ca-app-pub-3940256099942544/5575463023',
              MyAdIdName.bannerSplash:
                  'ca-app-pub-3940256099942544/2934735716',
              MyAdIdName.interSplash:
                  'ca-app-pub-3940256099942544/4411468910',
              MyAdIdName.interSplashHigh:
                  'ca-app-pub-3940256099942544/4411468910',
              MyAdIdName.nativeLanguage:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeLanguageHigh:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeLanguageClick:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeLanguageClickHigh:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeOnboard1Ad:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeOnboardFull1Ad:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeOnboardFull2Ad:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeOnboard4Ad:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.interAll: 'ca-app-pub-3940256099942544/4411468910',
              MyAdIdName.rewardedAd:
                  'ca-app-pub-3940256099942544/1712485313',
              MyAdIdName.interOnboard:
                  'ca-app-pub-3940256099942544/4411468910',

              MyAdIdName.nativeFull:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeAll:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.nativeCollap:
                  'ca-app-pub-3940256099942544/3986624511',
              MyAdIdName.bannerAll:
                  'ca-app-pub-3940256099942544/2934735716',
              MyAdIdName.nativePip:
                  'ca-app-pub-3940256099942544/3986624511',
            }
          : {
              MyAdIdName.appOpenResume:
                  'ca-app-pub-3940256099942544/9257395921',
              MyAdIdName.bannerSplash:
                  'ca-app-pub-3940256099942544/6300978111',
              MyAdIdName.interSplash:
                  'ca-app-pub-3940256099942544/1033173712',
              MyAdIdName.interSplashHigh:
                  'ca-app-pub-3940256099942544/1033173712',
              MyAdIdName.nativeLanguage:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeLanguageHigh:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeLanguageClick:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeLanguageClickHigh:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeOnboard1Ad:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeOnboardFull1Ad:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeOnboardFull2Ad:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeOnboard4Ad:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.interAll: 'ca-app-pub-3940256099942544/1033173712',
              MyAdIdName.rewardedAd:
                  'ca-app-pub-3940256099942544/5224354917',
              MyAdIdName.interOnboard:
                  'ca-app-pub-3940256099942544/1033173712',
              MyAdIdName.nativeFull:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeAll:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.nativeCollap:
                  'ca-app-pub-3940256099942544/2247696110',
              MyAdIdName.bannerAll:
                  'ca-app-pub-3940256099942544/6300978111',
              MyAdIdName.nativePip:
                  'ca-app-pub-3940256099942544/2247696110',
            },
      // Replace with production AdMob unit IDs for DXX ShortDrama when releasing
      Environment.prod: _isIOS
          ? {}
          : {
              MyAdIdName.appOpenResume:
                  'ca-app-pub-9900730300733887/2549762704',
              MyAdIdName.bannerSplash:
                  'ca-app-pub-9900730300733887/8923599364',
              MyAdIdName.interSplashHigh:
                  'ca-app-pub-9900730300733887/9377739980',
              MyAdIdName.interSplash:
                  'ca-app-pub-9900730300733887/2812331634',
              MyAdIdName.nativeLanguageHigh:
                  'ca-app-pub-9900730300733887/5957369729',
              MyAdIdName.nativeLanguage:
                  'ca-app-pub-9900730300733887/1307678277',
              MyAdIdName.nativeLanguageClick:
                  'ca-app-pub-9900730300733887/3167554858',
              MyAdIdName.nativeLanguageClickHigh:
                  'ca-app-pub-9900730300733887/8559482335',
              MyAdIdName.nativeOnboard1Ad:
                  'ca-app-pub-9900730300733887/4289064838',
              MyAdIdName.nativeOnboardFull1Ad:
                  'ca-app-pub-9900730300733887/2975983168',
              MyAdIdName.nativeOnboardFull2Ad:
                  'ca-app-pub-9900730300733887/9702328568',
              MyAdIdName.nativeOnboard4Ad:
                  'ca-app-pub-9900730300733887/5574226342',
              MyAdIdName.interOnboard:
                  'ca-app-pub-9900730300733887/6476244476',
              MyAdIdName.nativeAll:
                  'ca-app-pub-9900730300733887/4237093940',
              MyAdIdName.nativeCollap:
                  'ca-app-pub-9900730300733887/4984354351',
              MyAdIdName.bannerAll:
                  'ca-app-pub-9900730300733887/6695736321',
              MyAdIdName.nativePip: 'ca-app-pub-9900730300733887/4237093940',
              MyAdIdName.interAll: 'ca-app-pub-9900730300733887/4791627710',
              MyAdIdName.rewardedAd: 'ca-app-pub-9900730300733887/1032346103',
              MyAdIdName.nativeFull:
                  'ca-app-pub-9900730300733887/4237093940',
            },
    };
