/// Build-time configuration, injected with
/// `flutter run --dart-define-from-file=env/dev.json`.
/// See env/example.json for the expected keys.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Web-type OAuth client. Passed to GoogleSignIn as serverClientId so the
  /// ID token audience matches Supabase's Google provider. Android clients are
  /// matched by package name + signing SHA-1 and never appear in code.
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// Base URL of the customer review page; the link is `<base>/r/<public_slug>`.
  static const reviewBaseUrl = String.fromEnvironment('REVIEW_BASE_URL', defaultValue: 'https://revyne-pied.vercel.app');

  /// Account deletion with a 30-day grace period (status/request/restore/export
  /// on the `account-delete` function). OFF until the new backend is deployed:
  /// the old function deletes immediately when called with no body.
  static const bool accountDeletionV2 = bool.fromEnvironment('ACCOUNT_DELETION_V2', defaultValue: false);

  static String reviewLink(String slug) => '$reviewBaseUrl/r/$slug';

  static List<String> get missingKeys => [
        if (supabaseUrl.isEmpty) 'SUPABASE_URL',
        if (supabasePublishableKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
        if (googleWebClientId.isEmpty) 'GOOGLE_WEB_CLIENT_ID',
      ];
}
