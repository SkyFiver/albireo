part of '../main.dart';

const routes = [
  '/splash',
  '/onboarding',
  '/auth/login',
  '/auth/register',
  '/auth/reset',
  '/home',
  '/menu',
  '/dive/play',
  '/dive/pull',
  '/dive/summary',
  '/archive',
  '/packs',
  '/party',
  '/friends',
  '/profile',
  '/settings/notifications',
];
String destination(FlightDeck d) {
  final target = d.pending;
  if (d.user == null) return target == null ? '/onboarding' : '/auth/login';
  d.pending = null;
  return target ?? '/home';
}

GoRouter makeRouter(FlightDeck d) => GoRouter(
  initialLocation: '/splash',
  redirect: (context, s) {
    final p = s.uri.path;
    if (s.uri.hasScheme) {
      if (s.uri.scheme != 'albireo' || s.uri.host != 'app') return '/home';
      return Uri(
        path: p,
        queryParameters: s.uri.hasQuery ? s.uri.queryParameters : null,
      ).toString();
    }
    if (!routes.contains(p)) return '/home';
    if (!d.started && p != '/splash') {
      if (p != '/home') d.pending = s.uri.toString();
      return '/splash';
    }
    final auth = p.startsWith('/auth') || p == '/onboarding';
    if (p == '/splash') return null;
    if (d.user == null && !auth) {
      d.pending = s.uri.toString();
      return '/auth/login';
    }
    if (d.user != null && auth) return '/home';
    if (p == '/dive/pull' && s.extra is! PullEvaluationResult) return '/home';
    if (p == '/dive/summary' && s.extra is! DiveSummaryArgs) return '/archive';
    if (p == '/dive/play') {
      final cfg = s.extra is DiveLaunchConfig
          ? s.extra as DiveLaunchConfig
          : DiveLaunchConfig.fromUri(s.uri);
      if (cfg.mode == Mode.themed && !unlocked(d, cfg.packId!)) return '/packs';
    }
    return null;
  },
  errorBuilder: (c, s) => const SplashScreen(),
  routes: [
    for (final p in routes)
      GoRoute(
        path: p,
        builder: (c, s) {
          final arg = s.extra;
          return switch (p) {
            '/splash' => const SplashScreen(),
            '/onboarding' => OnboardingScreen(),
            '/auth/login' || '/auth/register' || '/auth/reset' => AccessScreen(
              p,
              arg is AuthDraftArgs ? arg : const AuthDraftArgs(),
              key: ValueKey(p),
            ),
            '/home' => HomeHubScreen(),
            '/menu' => ModeMenuScreen(),
            '/dive/play' => DiveGameplayScreen(
              arg is DiveLaunchConfig
                  ? arg
                  : DiveLaunchConfig.fromUri(s.uri, english: d.flag('english')),
              key: s.pageKey,
            ),
            '/dive/pull' => PullResultScreen(arg as PullEvaluationResult),
            '/dive/summary' => DiveSummaryScreen(arg as DiveSummaryArgs),
            '/archive' => ArchiveScreen(),
            '/packs' => ThemedPacksScreen(),
            '/party' => PartyLobbyScreen(s.uri.queryParameters['code']),
            '/friends' => FriendsScreen(),
            '/profile' => ProfileScreen(arg is FriendProfileArgs ? arg : null),
            _ => NotificationsSettingsScreen(s.uri.queryParameters['section']),
          };
        },
      ),
  ],
);
bool unlocked(FlightDeck s, int id) => id < 8 || s.rank >= id - 5;
void launch(
  BuildContext c,
  Mode mode, {
  int? pack,
  List<String> players = const [],
  String? code,
}) {
  final cfg = DiveLaunchConfig(
    mode: mode,
    packId: pack,
    players: players,
    roomCode: code,
    english: deck(c).flag('english'),
    seedOrDate: mode == Mode.daily
        ? today()
        : code ?? DateTime.now().microsecondsSinceEpoch.toString(),
  );
  c.push('/dive/play', extra: cfg);
}

void back(BuildContext c, {String fallback = '/home'}) {
  if (c.canPop()) {
    c.pop();
  } else {
    c.go(fallback);
  }
}
