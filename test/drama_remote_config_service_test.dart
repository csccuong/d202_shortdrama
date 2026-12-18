import 'package:flutter_test/flutter_test.dart';
import 'package:d202_shortdrama/core/security/drama_crypto_engine.dart';
import 'package:d202_shortdrama/core/security/drama_remote_config_service.dart';

void main() {
  group('DramaRemoteConfigService resilience', () {
    DramaCryptoEngine createEngine() => DramaCryptoEngine(
          appCode: 'love_drama_reels',
          packageName: 'com.shortdrama.shortreel.lovereels',
          appNativeSecret: 'test_secret_123',
          activeSalt: 'drama_salt_001aa257ef52',
        );

    test('falls back to compiled defaults when Firebase is not initialized',
        () async {
      final engine = createEngine();
      final service = DramaRemoteConfigService(
        cryptoEngine: engine,
        compiledDefaultApiUrl: 'https://api.dramota.com/',
        isFirebaseReadyOverride: false,
      );

      final cfg = await service.fetchAndDecryptBootstrap();

      expect(cfg.appCode, 'love_drama_reels');
      expect(cfg.primaryApiUrl, 'https://api.dramota.com');
      expect(cfg.cryptoSalt, 'drama_salt_001aa257ef52');
      expect(cfg.fallbackApiUrls, isEmpty);
      expect(cfg.sslPins, isEmpty);
      expect(cfg.isMaintenance, isFalse);
    });

    test('falls back per-key when enc_v2 values are corrupted or mismatched',
        () async {
      final engine = createEngine();
      final service = DramaRemoteConfigService(
        cryptoEngine: engine,
        compiledDefaultApiUrl: 'https://api.dramota.com',
        rawValuesLoaderOverride: () async => {
          'rc_app_code': 'love_drama_reels',
          'rc_api_url_primary': 'enc_v2:not_valid_base64!!!',
          'rc_api_url_fallback': 'enc_v2:AAAA',
          'rc_media_cdn': 'enc_v2:AAAA',
          'rc_crypto_salt': 'enc_v2:AAAA',
          'rc_ssl_pins': 'enc_v2:AAAA',
          'rc_review_ver': '4',
          'rc_maintenance_enabled': 'false',
          'rc_maintenance_msg': '',
        },
      );

      final cfg = await service.fetchAndDecryptBootstrap();

      expect(cfg.appCode, 'love_drama_reels');
      expect(cfg.primaryApiUrl, 'https://api.dramota.com');
      expect(cfg.cryptoSalt, 'drama_salt_001aa257ef52');
      expect(engine.activeSalt, 'drama_salt_001aa257ef52');
      expect(cfg.fallbackApiUrls, isEmpty);
      expect(cfg.sslPins, isEmpty);
      expect(cfg.reviewVersionCode, 4);
      expect(cfg.isMaintenance, isFalse);
    });

    test('parses valid plaintext bootstrap overrides cleanly', () async {
      final engine = createEngine();
      final service = DramaRemoteConfigService(
        cryptoEngine: engine,
        compiledDefaultApiUrl: 'https://api.dramota.com',
        rawValuesLoaderOverride: () async => {
          'rc_app_code': 'custom_code',
          'rc_api_url_primary': 'https://api2.dramota.com/',
          'rc_api_url_fallback':
              'https://fb1.dramota.com/, https://fb2.dramota.com',
          'rc_media_cdn': 'https://cdn.dramota.com/',
          'rc_crypto_salt': 'salt_override_xyz',
          'rc_ssl_pins': 'sha256/abc, invalid_pin, sha256/def',
          'rc_review_ver': '7',
          'rc_maintenance_enabled': 'true',
          'rc_maintenance_msg': 'Upgrading servers',
        },
      );

      final cfg = await service.fetchAndDecryptBootstrap();

      expect(cfg.appCode, 'custom_code');
      expect(engine.appCode, 'custom_code');
      expect(cfg.primaryApiUrl, 'https://api2.dramota.com');
      expect(cfg.fallbackApiUrls, [
        'https://fb1.dramota.com',
        'https://fb2.dramota.com',
      ]);
      expect(cfg.mediaCdnUrl, 'https://cdn.dramota.com');
      expect(cfg.cryptoSalt, 'salt_override_xyz');
      expect(engine.activeSalt, 'salt_override_xyz');
      expect(cfg.sslPins, ['sha256/abc', 'sha256/def']);
      expect(cfg.reviewVersionCode, 7);
      expect(cfg.isMaintenance, isTrue);
      expect(cfg.maintenanceMessage, 'Upgrading servers');
    });
  });
}
