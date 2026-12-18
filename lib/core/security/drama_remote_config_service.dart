import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import '../../services/firebase_remote_config_service.dart';
import 'drama_crypto_engine.dart';

class DramaBootstrapConfig {
  final String appCode;
  final String primaryApiUrl;
  final List<String> fallbackApiUrls;
  final String mediaCdnUrl;
  final String cryptoSalt;
  final List<String> sslPins;
  final int reviewVersionCode;
  final bool isMaintenance;
  final String maintenanceMessage;

  const DramaBootstrapConfig({
    required this.appCode,
    required this.primaryApiUrl,
    required this.fallbackApiUrls,
    required this.mediaCdnUrl,
    required this.cryptoSalt,
    required this.sslPins,
    required this.reviewVersionCode,
    required this.isMaintenance,
    required this.maintenanceMessage,
  });

  /// Ghép URL đầy đủ cho link `/v1/stream/{token}.mp4` hoặc `.vtt`
  /// Lưu ý: Đường dẫn `/v1/stream/...` đi qua primaryApiUrl để xác thực Opaque Token rồi 302 sang CDN!
  String resolveMediaUrl(String relativeOrFullUrl) {
    if (relativeOrFullUrl.startsWith('http://') || relativeOrFullUrl.startsWith('https://')) {
      return relativeOrFullUrl;
    }
    return '${primaryApiUrl.replaceAll(RegExp(r'/+$'), '')}$relativeOrFullUrl';
  }
}

class DramaRemoteConfigService {
  final DramaCryptoEngine cryptoEngine;
  final String compiledDefaultApiUrl;
  @visibleForTesting
  final bool? isFirebaseReadyOverride;
  @visibleForTesting
  final Future<Map<String, String>> Function()? rawValuesLoaderOverride;

  static const List<String> _bootstrapKeys = [
    'rc_app_code',
    'rc_api_url_primary',
    'rc_api_url_fallback',
    'rc_media_cdn',
    'rc_crypto_salt',
    'rc_ssl_pins',
    'rc_review_ver',
    'rc_maintenance_enabled',
    'rc_maintenance_msg',
  ];

  DramaRemoteConfigService({
    required this.cryptoEngine,
    required this.compiledDefaultApiUrl,
    this.isFirebaseReadyOverride,
    this.rawValuesLoaderOverride,
  });

  static List<String> _splitCsv(String raw) => raw
      .split(',')
      .map((s) => s.trim().replaceAll(RegExp(r'/+$'), ''))
      .where((s) => s.isNotEmpty)
      .toList();

  DramaBootstrapConfig _compiledDefaultConfig() {
    final normalizedApiUrl =
        compiledDefaultApiUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return DramaBootstrapConfig(
      appCode: cryptoEngine.appCode,
      primaryApiUrl: normalizedApiUrl,
      fallbackApiUrls: const [],
      mediaCdnUrl: '',
      cryptoSalt: cryptoEngine.activeSalt,
      sslPins: const [],
      reviewVersionCode: 0,
      isMaintenance: false,
      maintenanceMessage: 'System maintenance in progress.',
    );
  }

  Future<String?> _tryDecryptKey({
    required String rcKeyName,
    required String rawValue,
  }) async {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return null;
    try {
      return await cryptoEngine.decryptRemoteConfigKey(
        rcKeyName: rcKeyName,
        encryptedValue: trimmed,
      );
    } catch (e) {
      debugPrint(
        '[DramaRC] Failed to decrypt "$rcKeyName"; falling back to compiled default: $e',
      );
      return null;
    }
  }

  Future<Map<String, String>?> _loadRawBootstrapValues() async {
    final loader = rawValuesLoaderOverride;
    if (loader != null) {
      return loader();
    }

    final firebaseReady = isFirebaseReadyOverride ?? Firebase.apps.isNotEmpty;
    if (!firebaseReady) {
      debugPrint(
        '[DramaRC] Firebase app is not initialized; using compiled API defaults.',
      );
      return null;
    }

    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 4),
        minimumFetchInterval: FirebaseRemoteConfigService.minimumFetchInterval,
      ));

      // Merge with ad placement defaults so setDefaults never wipes out ad flags on the shared instance.
      await rc.setDefaults({
        ...FirebaseRemoteConfigService.defaultValues,
        'rc_app_code': '',
        'rc_api_url_primary': '',
        'rc_api_url_fallback': '',
        'rc_media_cdn': '',
        'rc_crypto_salt': '',
        'rc_ssl_pins': '',
        'rc_review_ver': '0',
        'rc_maintenance_enabled': 'false',
        'rc_maintenance_msg': 'System maintenance in progress.',
      });

      await FirebaseRemoteConfigService.fetchLatest(
        timeout: const Duration(seconds: 4),
      );

      return {
        for (final key in _bootstrapKeys) key: rc.getString(key),
      };
    } catch (e) {
      debugPrint(
        '[DramaRC] Remote Config fetch unavailable; using compiled API defaults: $e',
      );
      return null;
    }
  }

  Future<DramaBootstrapConfig> fetchAndDecryptBootstrap() async {
    final rawValues = await _loadRawBootstrapValues();
    if (rawValues == null) {
      return _compiledDefaultConfig();
    }

    String readRaw(String key) => (rawValues[key] ?? '').trim();

    // 1. Đọc rc_app_code (Plaintext) ĐẦU TIÊN để đồng bộ appCode trước khi dẫn xuất RC_V2!
    final rcAppCode = readRaw('rc_app_code');
    if (rcAppCode.isNotEmpty) {
      cryptoEngine.appCode = rcAppCode;
    }

    // 2. Ba key Plaintext vận hành nhanh (0% JSON)
    final maintRaw = readRaw('rc_maintenance_enabled').toLowerCase();
    final isMaint = maintRaw == 'true' || maintRaw == '1';
    final maintMsgRaw = readRaw('rc_maintenance_msg');
    final maintMsg =
        maintMsgRaw.isNotEmpty ? maintMsgRaw : 'System maintenance in progress.';
    final reviewVer = int.tryParse(readRaw('rc_review_ver')) ?? 0;

    // 3. Giải mã trực tiếp 5 key chuỗi phẳng enc_v2: (AAD = tên key, fallback an toàn từng key)
    String primaryUrl =
        compiledDefaultApiUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final decPri = await _tryDecryptKey(
      rcKeyName: 'rc_api_url_primary',
      rawValue: readRaw('rc_api_url_primary'),
    );
    if (decPri != null) {
      final normalized = decPri.trim().replaceAll(RegExp(r'/+$'), '');
      if (normalized.startsWith('http')) {
        primaryUrl = normalized;
      }
    }

    List<String> fallbacks = [];
    final decFb = await _tryDecryptKey(
      rcKeyName: 'rc_api_url_fallback',
      rawValue: readRaw('rc_api_url_fallback'),
    );
    if (decFb != null) {
      fallbacks = _splitCsv(decFb);
    }

    String cdnUrl = '';
    final decCdn = await _tryDecryptKey(
      rcKeyName: 'rc_media_cdn',
      rawValue: readRaw('rc_media_cdn'),
    );
    if (decCdn != null) {
      cdnUrl = decCdn.trim().replaceAll(RegExp(r'/+$'), '');
    }

    String salt = cryptoEngine.activeSalt;
    final decSalt = await _tryDecryptKey(
      rcKeyName: 'rc_crypto_salt',
      rawValue: readRaw('rc_crypto_salt'),
    );
    if (decSalt != null && decSalt.trim().isNotEmpty) {
      salt = decSalt.trim();
    }
    cryptoEngine.activeSalt = salt;

    List<String> pins = [];
    final decPins = await _tryDecryptKey(
      rcKeyName: 'rc_ssl_pins',
      rawValue: readRaw('rc_ssl_pins'),
    );
    if (decPins != null) {
      pins = decPins
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.startsWith('sha256/'))
          .toList();
    }

    return DramaBootstrapConfig(
      appCode: cryptoEngine.appCode,
      primaryApiUrl: primaryUrl,
      fallbackApiUrls: fallbacks,
      mediaCdnUrl: cdnUrl,
      cryptoSalt: salt,
      sslPins: pins,
      reviewVersionCode: reviewVer,
      isMaintenance: isMaint,
      maintenanceMessage: maintMsg,
    );
  }
}
