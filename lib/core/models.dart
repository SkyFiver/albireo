import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

typedef Json = Map<String, dynamic>;

enum Mode { daily, unlimited, themed, party }

enum Rarity { dust, orbital, anomaly, dark, singularity }

const categories = [
  'food',
  'movies',
  'games',
  'jobs',
  'tech',
  'music',
  'places',
  'home',
  'memes',
  'space',
];
const packTitles = [
  'Еда и кухня',
  'Кино, сериалы и аниме',
  'Игры и киберспорт',
  'Профессии и офис',
  'Технологии и гаджеты',
  'Музыка и звук',
  'Страны, города и места',
  'Быт и странные предметы',
  'Мемы и интернет-культура',
  'Космос и астрономия',
];
const ranks = [
  'Космопыль',
  'Орбитальный рой',
  'Аномалия',
  'Тёмный сектор',
  'Один на криллион',
];
const rankEnglish = ['Space Dust', 'Swarm', 'Rare', 'Deep Cut', 'Krillionaire'];
const comments = [
  'Космическая пыль. Вся пустота ещё впереди.',
  'Летят плотным строем. Безопасно, но скучно.',
  'Редкий сигнал за пределами пояса. Хороший заход.',
  'Глубокий срез. Уже пахнет тёмной материей.',
  'Один на криллион. Обитатель бездны. Абсурд.',
];
const limits = [0, 151, 251, 351, 450];
int rankIndex(int points) =>
    limits.lastIndexWhere((v) => points >= v).clamp(0, 4);
const zoneNames = [
  'Стартовый стол',
  'Птицы и облака',
  'Стратосфера',
  'Термосфера',
  'Планеты',
  'Вселенский уровень',
  'Рай',
];
const floors = [0, 501, 1501, 3001, 5001, 8001, 12000];
int zoneAt(int m) => floors.lastIndexWhere((v) => m >= v).clamp(0, 6);

@immutable
class FlightTelemetry {
  final int previousAltitudeM, targetAltitudeM;
  const FlightTelemetry(this.previousAltitudeM, this.targetAltitudeM)
    : assert(targetAltitudeM >= previousAltitudeM);
  int get deltaM => targetAltitudeM - previousAltitudeM;
  int get reachedZoneId => zoneAt(targetAltitudeM);
  bool get unlockedNewZone => zoneAt(previousAltitudeM) < reachedZoneId;
  Json toJson() => {
    'previousAltitudeM': previousAltitudeM,
    'targetAltitudeM': targetAltitudeM,
    'deltaM': deltaM,
    'reachedZoneId': reachedZoneId,
    'unlockedNewZone': unlockedNewZone,
  };
}

String dayKey(DateTime now) => now.toLocal().toIso8601String().substring(0, 10);
String today() => dayKey(DateTime.now());
String dateLabel(String day) => day.split('-').reversed.join('.');
String number(int v) => v.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]} ',
);
int stableSeed(String s) =>
    s.codeUnits.fold(17, (v, c) => (v * 31 + c) & 0x7fffffff);

@immutable
class AuthDraftArgs {
  final String email, nick;
  const AuthDraftArgs({this.email = '', this.nick = ''});
}

@immutable
class FriendProfileArgs {
  final String name;
  final int avatar, best, flights, bearing;
  const FriendProfileArgs(
    this.name,
    this.avatar,
    this.best,
    this.flights, [
    this.bearing = 0,
  ]);
}

@immutable
class DiveLaunchConfig {
  final Mode mode;
  final int? packId;
  final String seedOrDate;
  final String? roomCode;
  final int promptCount, timePerPromptSec;
  final bool english;
  final List<String> players;
  DiveLaunchConfig({
    this.mode = Mode.daily,
    this.packId,
    String? seedOrDate,
    this.roomCode,
    this.timePerPromptSec = 30,
    this.english = false,
    List<String> players = const [],
  }) : promptCount = 7,
       players = List.unmodifiable(players),
       seedOrDate = seedOrDate ?? today();
  String get title => switch (mode) {
    Mode.daily => 'Полёт дня',
    Mode.unlimited => 'Без лимита',
    Mode.themed => packTitles[packId!],
    Mode.party => 'Вечеринка',
  };
  factory DiveLaunchConfig.fromUri(Uri uri, {bool english = false}) {
    final q = uri.queryParameters;
    const legacy = {
      'pop_culture': 'movies',
      'gaming': 'games',
      'geography': 'places',
      'everyday': 'home',
      'internet': 'memes',
    };
    final pack = q['pack'] ?? '';
    final id = int.tryParse(pack) ?? categories.indexOf(legacy[pack] ?? pack);
    final ok = id >= 0 && id < packTitles.length;
    final mode = q['mode'] == 'unlimited'
        ? Mode.unlimited
        : q['mode'] == 'themed' && ok
        ? Mode.themed
        : Mode.daily;
    return DiveLaunchConfig(
      mode: mode,
      packId: ok ? id : null,
      english: english,
      seedOrDate: mode == Mode.daily
          ? today()
          : DateTime.now().microsecondsSinceEpoch.toString(),
    );
  }
}

@immutable
class PullEvaluationResult {
  final int promptIndex, pointsDelta, depthDeltaMeters;
  final String promptText, answerText, flavorText, player;
  final Rarity rarity;
  bool get isFinalPrompt => promptIndex == 6;
  const PullEvaluationResult(
    this.promptIndex,
    this.promptText,
    this.answerText,
    this.rarity,
    this.pointsDelta,
    this.depthDeltaMeters,
    this.flavorText,
    this.player, {
    required this.telemetry,
    required this.promptId,
    this.streak = 0,
  });
  final FlightTelemetry telemetry;
  final String promptId;
  final int streak;
  int get rarityTier => rarity.index + 1;
  String get flavorComment => flavorText;
  Json toJson() => {
    'i': promptIndex,
    'q': promptText,
    'a': answerText,
    'r': rarity.index,
    'p': pointsDelta,
    'd': depthDeltaMeters,
    'f': flavorText,
    'u': player,
    'promptId': promptId,
    'telemetry': telemetry.toJson(),
    'streak': streak,
  };
  factory PullEvaluationResult.fromJson(Json j, {int previous = 0}) {
    final int oldAltitude = j['telemetry']?['previousAltitudeM'] ?? previous;
    final int delta = j['d'];
    return PullEvaluationResult(
      j['i'],
      j['q'],
      j['a'],
      Rarity.values[j['r']],
      j['p'],
      delta,
      j['f'],
      j['u'] ?? '',
      telemetry: FlightTelemetry(oldAltitude, oldAltitude + delta),
      promptId: j['promptId'] ?? '',
      streak: j['streak'] ?? 0,
    );
  }
}

@immutable
class DiveSessionState {
  final DiveLaunchConfig config;
  final List<PullEvaluationResult> answers;
  final String sessionId;
  DiveSessionState(
    this.config, {
    String? id,
    List<PullEvaluationResult> entries = const [],
  }) : sessionId = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
       answers = List.unmodifiable(entries);
  int get currentIndex => answers.length;
  int get score => answers.fold<int>(0, (v, e) => v + e.pointsDelta);
  int get depthMeters => answers.fold<int>(0, (v, e) => v + e.depthDeltaMeters);
  DiveSessionState append(PullEvaluationResult e) {
    if (e.telemetry.previousAltitudeM != depthMeters ||
        e.telemetry.deltaM != e.depthDeltaMeters ||
        e.promptIndex != currentIndex ||
        currentIndex >= config.promptCount)
      throw StateError('Недопустимый шаг');
    return DiveSessionState(config, id: sessionId, entries: [...answers, e]);
  }
}

@immutable
class DiveSummaryArgs {
  final String sessionId, date, title;
  final Mode mode;
  final List<PullEvaluationResult> entries;
  final bool isReadOnly;
  DiveSummaryArgs(
    this.sessionId,
    this.date,
    this.title,
    this.mode,
    List<PullEvaluationResult> items, {
    this.isReadOnly = false,
  }) : entries = List.unmodifiable(items);
  factory DiveSummaryArgs.finish(DiveSessionState s) => DiveSummaryArgs(
    s.sessionId,
    today(),
    s.config.title,
    s.config.mode,
    s.answers,
  );
  int get totalScore => entries.fold<int>(0, (v, e) => v + e.pointsDelta);
  int get maxDepthMeters =>
      entries.fold<int>(0, (v, e) => v + e.depthDeltaMeters);
  int get percentile =>
      (100 * (1 - exp(-pow(maxDepthMeters / 5600, 2)))).round().clamp(0, 99);
  String get rankTitle => ranks[rankBadge];
  int get bearingScore => entries.isEmpty ? 0 : totalScore ~/ entries.length;
  int get rankBadge => rankIndex(bearingScore);
  List<FlightTelemetry> get telemetry =>
      List.unmodifiable(entries.map((e) => e.telemetry));
  int get highestZoneReached => zoneAt(maxDepthMeters);
  int get altitudeM => maxDepthMeters;
  List<int> get routeZones => List.generate(highestZoneReached + 1, (i) => i);
  Json toJson() => {
    'id': sessionId,
    'date': date,
    'title': title,
    'mode': mode.name,
    'highestZoneReached': highestZoneReached,
    'altitudeM': altitudeM,
    'bearingScore': bearingScore,
    'entries': entries.map((e) => e.toJson()).toList(),
  };
  factory DiveSummaryArgs.fromJson(Json j) {
    final results = <PullEvaluationResult>[];
    int previous = 0;
    for (final item in j['entries']) {
      final e = PullEvaluationResult.fromJson(item, previous: previous);
      results.add(e);
      previous = e.telemetry.targetAltitudeM;
    }
    return DiveSummaryArgs(
      j['id'],
      j['date'],
      j['title'],
      Mode.values.byName(j['mode']),
      results,
      isReadOnly: true,
    );
  }
}

@immutable
class ArchiveEntryArgs {
  final DiveSummaryArgs report;
  const ArchiveEntryArgs(this.report);
  String get diveId => report.sessionId;
  String get date => report.date;
  String get packTitle => report.title;
  int get score => report.totalScore;
  int get depthMeters => report.maxDepthMeters;
  DiveSummaryArgs open() => DiveSummaryArgs.fromJson(report.toJson());
}

@immutable
class NotificationPayload {
  final String route, title, body, argsJson;
  const NotificationPayload(
    this.route,
    this.title,
    this.body, [
    this.argsJson = '{}',
  ]);
  static const daily = NotificationPayload(
    '/dive/play',
    'Альбирео',
    'Семь новых вопросов уже на орбите.',
    '{"mode":"daily"}',
  );
  Json toJson() => {
    'route': route,
    'title': title,
    'body': body,
    'argsJson': argsJson,
  };
  factory NotificationPayload.parse(Json j) => NotificationPayload(
    (j['route'] ?? '/home').toString(),
    (j['title'] ?? 'Альбирео').toString(),
    (j['body'] ?? '').toString(),
    (j['argsJson'] ?? '{}').toString(),
  );
  Uri get target {
    const routes = {
      '/dive/play',
      '/home',
      '/menu',
      '/friends',
      '/profile',
      '/party',
      '/packs',
      '/archive',
      '/settings/notifications',
    };
    final u = Uri.tryParse(route);
    if (u == null || !routes.contains(u.path)) return Uri(path: '/home');
    var args = {...u.queryParameters};
    try {
      final j = jsonDecode(argsJson) as Json;
      for (final key in ['mode', 'pack', 'code']) {
        if (j[key] != null) args[key] = j[key].toString();
      }
    } catch (_) {}
    return Uri(path: u.path, queryParameters: args.isEmpty ? null : args);
  }
}
