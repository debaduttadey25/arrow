/// Build-time configuration supplied through `--dart-define`.
class AppConfig {
  const AppConfig({
    this.version = '1.0.0',
    this.buildNumber = '1',
    this.supportEmail = 'support@arrowescape.game',
    this.privacyPolicyUrl = 'https://arrowescape.game/privacy',
    this.termsUrl = 'https://arrowescape.game/terms',
    this.verifyUrl = '',
  });

  final String version;
  final String buildNumber;
  final String supportEmail;
  final String privacyPolicyUrl;
  final String termsUrl;

  /// Optional purchase verification endpoint (see docs/RELEASE.md).
  final String verifyUrl;

  bool get serverVerificationEnabled => verifyUrl.trim().isNotEmpty;

  static const AppConfig fromEnvironment = AppConfig(
    version: String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0'),
    buildNumber: String.fromEnvironment('APP_BUILD_NUMBER', defaultValue: '1'),
    verifyUrl: String.fromEnvironment('VERIFY_URL', defaultValue: ''),
  );
}
