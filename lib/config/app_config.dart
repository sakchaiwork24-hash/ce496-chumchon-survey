/// Runtime configuration for the Chumchon Survey (สำรวจชุมชน) app.
///
/// Supports overriding at launch time via `--dart-define`:
/// ```bash
/// flutter run -d chrome --dart-define=TEAM_ID=team-2569-0010
/// ```
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://buapi.gamification.in.th',
  );

  static const String defaultTeamId = String.fromEnvironment(
    'TEAM_ID',
    defaultValue: 'team-2569-0010',
  );

  static const String domainSlug = 'community-surveys';
  static const Duration requestTimeout = Duration(seconds: 40);
  static const int defaultPageLimit = 100;
}
