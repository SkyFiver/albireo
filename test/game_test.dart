import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:albireo/core/repository.dart';
import 'package:albireo/core/game.dart';
import 'package:albireo/core/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PromptRepository bank;
  setUpAll(() async {
    bank = await PromptRepository.load();
  });
  test('Catalog is bilingual and all ten packs are playable', () {
    expect(bank.all, hasLength(100));
    for (final q in bank.all) {
      expect(q.textRu, isNot(q.textEn));
      expect(q.answers, isNotEmpty);
    }
    for (int i = 0; i < 10; i++) {
      expect(bank.byCategory(categories[i]), hasLength(10));
      final picks = bank.select(DiveLaunchConfig(mode: Mode.themed, packId: i));
      expect(picks.map((q) => q.id).toSet(), hasLength(7));
      expect(picks.every((q) => q.category == categories[i]), isTrue);
    }
  });
  test('Daily selection has 7 categories and repeats across locales', () {
    List<Prompt> daily(String day, bool en) =>
        bank.select(DiveLaunchConfig(seedOrDate: day, english: en));
    final ru = daily('2026-12-21', false);
    expect(ru.map((q) => q.category).toSet(), hasLength(7));
    expect(daily('2026-12-21', true), ru);
    expect(daily('2026-12-22', false), isNot(ru));
  });
  test('The Bearing includes every endpoint', () {
    expect([0, 150, 151, 250, 251, 350, 351, 449, 450, 520].map(rankIndex), [
      0,
      0,
      1,
      1,
      2,
      2,
      3,
      3,
      4,
      4,
    ]);
    expect([0, 85, 151, 251, 351, 450].map((p) => deltaMeters(p, 1)), [
      0,
      15,
      45,
      120,
      260,
      450,
    ]);
  });
  test('Altitude thresholds and crossings', () {
    expect(
      [
        0,
        500,
        501,
        1500,
        1501,
        3000,
        3001,
        5000,
        5001,
        8000,
        8001,
        11999,
        12000,
        13000,
      ].map(zoneAt),
      [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6],
    );
    const jump = FlightTelemetry(448, 1530);
    expect(jump.unlockedNewZone, isTrue);
    expect(jump.reachedZoneId, 2);
    expect(jump.deltaM, 1082);
    expect(const FlightTelemetry(520, 1500).unlockedNewZone, isFalse);
  });
  test('Both languages score all 2851 catalog pairs exactly', () {
    final state = DiveSessionState(DiveLaunchConfig());
    const game = LocalEvaluator();
    expect(bank.all.expand((q) => q.answers), hasLength(2851));
    for (final q in bank.all) {
      var hasHint = false;
      for (final a in q.answers) {
        for (final name in [a.ru, a.en]) {
          final value = game.evaluate(state, q, name);
          expect(value.pointsDelta, a.points, reason: '${q.id} $name');
          expect(value.rarity, a.rarity, reason: name);
          expect(q.suggest(name), isEmpty);
          if (!hasHint && name.length >= 4)
            hasHint = q
                .suggest(name.substring(0, name.length - 1))
                .contains(name);
        }
      }
      expect(hasHint, isTrue, reason: q.id);
    }
  });
  test('Name, surname, alternate spellings and question-specific matches', () {
    Prompt get(String id) => bank.all.firstWhere((q) => q.id == id);
    final games = get('games_06');
    for (final input in [
      'Леон',
      'леоН!',
      'кеннеди',
      'Леон Кенеди',
      'Леон Кенндеи',
    ]) {
      expect(games.suggest(input), contains('Леон Кеннеди'), reason: input);
    }
    expect(games.suggest('Leon', english: true).first, 'Leon Kennedy');
    expect(games.suggest('Le'), isNotEmpty);
    expect(games.suggest('Л'), isEmpty);
    expect(games.suggest(''), isEmpty);
    expect(games.suggest('Леон Кеннеди'), isEmpty);
    expect(get('movies_03').suggest('Леон'), isEmpty);
    expect(get('movies_03').exact('Леон')!.points, 190);
    expect(get('food_01').suggest('Леон'), isEmpty);
    expect(get('food_01').suggest('яблоки'), contains('Яблоко'));
    expect(get('food_01').suggest('эппл'), isNot(contains('Яблоко')));
    expect(get('games_01').suggest('майн'), contains('Minecraft'));
    expect(get('tech_01').suggest('самсунг'), contains('Samsung'));
    expect(get('space_06').suggest('Юрий Гагарин'), contains('Гагарин'));
    final prog = get('tech_02');
    for (final name in ['C', 'C++', 'C#']) {
      expect(prog.exact(name)!.ru, name);
    }
    expect(get('memes_01').suggest('zzzz123'), isEmpty);
    expect(
      DiveLaunchConfig.fromUri(Uri.parse('/dive/play?mode=themed&pack=gaming'))
          .packId,
      2,
    );
    expect(
      DiveLaunchConfig.fromUri(Uri.parse('/dive/play?mode=themed&pack=games'))
          .packId,
      2,
    );
  });
  test(
    'Free input is not silently replaced and duplicate points are blocked',
    () {
      final q = bank.all.firstWhere((q) => q.id == 'games_06');
      final s = DiveSessionState(DiveLaunchConfig());
      const game = LocalEvaluator();
      final accepted = game.evaluate(s, q, 'Леон Кеннеди');
      expect(accepted.pointsDelta, 310);
      expect(accepted.depthDeltaMeters, 120);
      expect(game.evaluate(s, q, 'Леон').answerText, 'Леон');
      expect(game.evaluate(s, q, 'Мой персонаж').pointsDelta, greaterThan(0));
      expect(
        game.evaluate(s.append(accepted), q, 'Leon Kennedy').pointsDelta,
        0,
      );
      expect(game.evaluate(s, q, '').depthDeltaMeters, 0);
      expect(normalize('THE   Ёж, и кот!'), 'еж кот');
    },
  );
  test(
    'Seven specific answers reach Zenith, logs survive JSON and legacy format',
    () {
      var s = DiveSessionState(DiveLaunchConfig());
      final answers = [
        'Серебряный маяк на мысе 34',
        'Кассета с записью дождя 1997 года',
        'Запасной винт из латуни номер 43',
        'Пирожное с цветами жасмина 200 граммов',
        'Трамвай до пляжа тихих лисиц 72',
        'Бронзовый оркестр из старого подъезда 8',
        'Портативный телескоп для ночных смен 11',
      ];
      for (int i = 0; i < 7; i++) {
        final e = const LocalEvaluator().evaluate(s, bank.all[i], answers[i]);
        expect(e.streak, i + 1);
        s = s.append(e);
      }
      final report = DiveSummaryArgs.finish(s);
      expect(report.highestZoneReached, 6);
      expect(report.routeZones, [0, 1, 2, 3, 4, 5, 6]);
      expect(report.telemetry.last.targetAltitudeM, report.altitudeM);
      final raw = report.toJson();
      expect(DiveSummaryArgs.fromJson(raw).toJson(), raw);
      for (final e in raw['entries']) {
        e.remove('telemetry');
        e.remove('promptId');
        e.remove('streak');
      }
      final copy = DiveSummaryArgs.fromJson(raw);
      expect(copy.altitudeM, report.altitudeM);
      expect(copy.telemetry.last.targetAltitudeM, report.altitudeM);
    },
  );
  test('Push and invalid target', () {
    final u = NotificationPayload.daily.target;
    expect(u.path, '/dive/play');
    expect(DiveLaunchConfig.fromUri(u).mode, Mode.daily);
    expect(const NotificationPayload('/bad', '', '').target.path, '/home');
    expect(
      DiveLaunchConfig.fromUri(Uri.parse('/dive/play?mode=themed&pack=99'))
          .mode,
      Mode.daily,
    );
  });
  test(
    'Offline registration, persisted session, logout, recovery and login',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final auth = DeviceAuth();
      const mail = 'pilot@example.org';
      final result = await auth.register(mail, 'password1', 'Вега');
      expect(result.recovery, hasLength(24));
      expect(await auth.restore(), result.user);
      await auth.logout();
      expect(await auth.restore(), isNull);
      await expectLater(
        auth.reset(mail, 'bad', 'password2'),
        throwsA(isA<String>()),
      );
      await auth.reset(mail, result.recovery!, 'password2');
      await expectLater(auth.login(mail, 'password1'), throwsA(isA<String>()));
      expect(await auth.login(mail, 'password2'), result.user);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
