// Only public connection settings belong in the app. AI/provider secrets live
// exclusively in Supabase Edge Function secrets, never in bundled assets.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'Nothing',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'Nothing',
  );
}
