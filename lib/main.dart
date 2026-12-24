import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;

import 'core/game.dart';
import 'core/game_audio.dart';
import 'core/models.dart';
import 'core/repository.dart';
import 'core/notifications.dart';

part 'core/router.dart';
part 'shared/widgets.dart';
part 'shared/arcade_button.dart';
part 'features/auth.dart';
part 'features/home.dart';
part 'features/dive.dart';
part 'shared/flight.dart';
part 'features/social.dart';
part 'features/settings.dart';

final promptProvider = Provider<PromptRepository>(
  (ref) => throw StateError('Catalogue not loaded'),
);
final appState = ChangeNotifierProvider<FlightDeck>(
  (ref) => throw StateError('Missing FlightDeck'),
);
FlightDeck deck(BuildContext c) =>
    ProviderScope.containerOf(c, listen: false).read(appState);
final messenger = GlobalKey<ScaffoldMessengerState>();
void toast(String message) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

class FlightDeck extends ChangeNotifier {
  final AuthRepository auth;
  final ProfileRepository profiles;
  final RunRepository runs;
  final FriendsRepository crew;
  final PushService push;
  final bool testing;
  final audio = GameAudio();
  FlightDeck(
    this.auth,
    this.profiles,
    this.runs,
    this.crew,
    this.push, {
    this.testing = false,
  });
  Pilot? user;
  Json data = {};
  List<DiveSummaryArgs> log = [];
  String? pending;
  bool started = false;
  bool get cloud => auth is CloudAuth;
  Soundtrack get soundtrack => data['track'] == Soundtrack.tower.name
      ? Soundtrack.tower
      : Soundtrack.orbit;
  bool flag(String key) => data[key] ?? (key == 'sound' || key == 'music');
  String get nick => data['nick'] ?? user?.nick ?? 'Пилот';
  int get avatar => data['avatar'] ?? 0;
  int get best => log.fold<int>(0, (v, e) => max(v, e.maxDepthMeters));
  int get bestBearing => log.fold<int>(0, (v, e) => max(v, e.bearingScore));
  int get rank => rankIndex(bestBearing);
  int get highestZoneReached => zoneAt(best);
  List<FriendProfileArgs> get friends => crew.list(data);
  void dayChanged() => notifyListeners();
  int get streak {
    final days = log.map((e) => e.date).toSet();
    final now = DateTime.now();
    int n = 0;
    final shift = days.contains(today()) ? 0 : 1;
    while (days.contains(
      dayKey(DateTime(now.year, now.month, now.day - n - shift)),
    )) {
      n++;
    }
    return n;
  }

  List<NotificationPayload> get history => [
    for (final m in data['history'] ?? []) NotificationPayload.parse(m),
  ];
  int get unread => data['unread'] ?? 0;
  Future<void> load(Pilot p) async {
    final saved = profiles.read(p.id);
    final records = runs.read(p.id);
    user = p;
    data = {
      ...saved,
      if (saved['sound'] == false && !saved.containsKey('music'))
        'music': false,
    };
    log = records;
    notifyListeners();
    if (testing) return;
    await SharedPreferencesAsync().setString('push_owner', p.id);
    await drain();
    if (cloud) {
      for (final key in ['events', 'friendsPush']) {
        if (flag(key))
          unawaited(push.topic(key, true).catchError((Object _) {}));
      }
    }
    if (flag('daily')) {
      try {
        await push.schedule(true);
      } catch (_) {
        toast('Не удалось включить напоминание.');
      }
    }
  }

  Future<void> drain() async {
    if (user == null || testing) return;
    final key = 'queue_${user!.id}';
    final store = SharedPreferencesAsync();
    final messages = await store.getStringList(key);
    if (messages == null || messages.isEmpty || key != 'queue_${user?.id}')
      return;
    for (final s in messages.reversed) {
      record(NotificationPayload.parse(jsonDecode(s)));
    }
    await store.remove(key);
  }

  void record(NotificationPayload p, {bool read = false}) {
    if (user == null) return;
    final items = history;
    if (items.isNotEmpty &&
        items.first.title == p.title &&
        items.first.body == p.body &&
        read)
      return;
    update({
      'history': [p.toJson(), ...items.take(29).map((n) => n.toJson())],
      'unread': unread + (read ? 0 : 1),
    });
  }

  void update(Json patch) {
    if (user == null) return;
    data = {
      ...data,
      if (patch.containsKey('sound')) 'music': flag('music'),
      ...patch,
    };
    notifyListeners();
    unawaited(
      profiles.save(user!.id, data).catchError((Object _) {
        toast('Не удалось сохранить изменения.');
      }),
    );
  }

  Future<void> save(DiveSummaryArgs result) async {
    final uid = user?.id;
    if (uid == null ||
        result.isReadOnly ||
        log.any((e) => e.sessionId == result.sessionId))
      return;
    await runs.append(uid, result);
    if (user?.id != uid) return;
    log = [result, ...log];
    update({
      'highestZoneReached': highestZoneReached,
      'bestAltitudeM': best,
      'bestBearing': bestBearing,
    });
  }

  Future<void> logout() async {
    await auth.logout();
    user = null;
    pending = null;
    data = {};
    log = [];
    notifyListeners();
    if (!testing) {
      try {
        await SharedPreferencesAsync().remove('push_owner');
        await push.clear();
      } catch (_) {
        toast('Проверь разрешение на уведомления в системе.');
      }
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final catalogue = await PromptRepository.load();
  final prefs = await SharedPreferences.getInstance();
  var cloud = false;
  try {
    cloud = await configureFirebase();
  } catch (e) {
    debugPrint('Firebase configuration failed: $e');
  }
  final state = FlightDeck(
    cloud ? CloudAuth() : DeviceAuth(),
    LocalProfiles(prefs),
    LocalRuns(prefs),
    LocalCrew(),
    PushService(cloud),
  );
  try {
    final p = await state.auth.restore();
    if (p != null) await state.load(p);
  } catch (_) {
    debugPrint('Session restore failed');
  }
  runApp(
    ProviderScope(
      overrides: [
        appState.overrideWith((_) => state),
        promptProvider.overrideWithValue(catalogue),
      ],
      child: const AlbireoApp(),
    ),
  );
}

class AlbireoApp extends ConsumerStatefulWidget {
  const AlbireoApp({super.key});
  @override
  ConsumerState<AlbireoApp> createState() => _AlbireoAppState();
}

class _AlbireoAppState extends ConsumerState<AlbireoApp> {
  late final state = ref.read(appState);
  late final router = makeRouter(state);
  late final lifecycle = AppLifecycleListener(
    onResume: state.drain,
    onStateChange: (_) => syncAudio(),
  );

  void syncAudio() {
    if (state.testing) return;
    final active =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    final music =
        active &&
        state.user != null &&
        state.flag('music') &&
        path != '/splash';
    state.audio.sync(
      effects: active && state.flag('sound'),
      track: state.soundtrack,
      musicVolume: !music
          ? 0
          : path.startsWith('/dive/')
          ? .43
          : 1,
    );
  }

  @override
  void initState() {
    super.initState();
    lifecycle;
    state.addListener(syncAudio);
    router.routerDelegate.addListener(syncAudio);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) syncAudio();
    });
    if (!state.testing) unawaited(setup());
  }

  Future<void> setup() async {
    try {
      await state.push.init(
        (p) {
          state.record(p, read: true);
          if (!state.started || state.user == null) {
            state.pending = p.target.toString();
            return;
          }
          router.go(p.target.toString());
        },
        (p) {
          if (state.user == null) return;
          state.record(p);
          unawaited(
            state.push.show(p).catchError((Object _) {
              toast(p.title);
            }),
          );
        },
      );
      if (state.flag('daily')) await state.push.schedule(true);
    } catch (e) {
      debugPrint('Notifications: $e');
    }
  }

  @override
  void dispose() {
    state.removeListener(syncAudio);
    router.routerDelegate.removeListener(syncAudio);
    state.audio.dispose();
    lifecycle.dispose();
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final crt = ref.watch(appState.select((s) => s.flag('crt')));
    return MaterialApp.router(
      title: 'Альбирео',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      scaffoldMessengerKey: messenger,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: night,
        colorScheme: ColorScheme.fromSeed(
          seedColor: mint,
          brightness: Brightness.dark,
          surface: panel,
        ).copyWith(primary: mint, secondary: violet, error: coral),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: panel,
          hintStyle: style(15, muted),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          enabledBorder: edge(border),
          focusedBorder: edge(mint),
          border: edge(border),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: mint,
          contentTextStyle: style(14, night, 600),
        ),
      ),
      builder: (c, child) => Stack(
        children: [
          child!,
          if (crt)
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: Lines())),
            ),
        ],
      ),
    );
  }
}
