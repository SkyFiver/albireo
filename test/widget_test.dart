import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:albireo/main.dart';
import 'package:albireo/core/game.dart';

import 'dart:io';

import 'package:albireo/core/models.dart';
import 'package:albireo/core/repository.dart';
import 'package:albireo/core/notifications.dart';

Future<FlightDeck> start(
  WidgetTester t, {
  bool auth = true,
  double width = 390,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 844);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final state = FlightDeck(
    DeviceAuth(),
    LocalProfiles(prefs),
    LocalRuns(prefs),
    LocalCrew(),
    PushService(false),
    testing: true,
  );
  if (auth)
    await state.load((id: 'one', nick: 'Вега', email: 'vega@example.org'));
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        appState.overrideWith((_) => state),
        promptProvider.overrideWithValue(
          PromptRepository.parse(
            File('assets/data/prompts_catalog.json').readAsStringSync(),
          ),
        ),
      ],
      child: const RepaintBoundary(
        key: ValueKey('capture'),
        child: AlbireoApp(),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 2150));
  await transition(t);
  return state;
}

Future<void> transition(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 550));
  await t.pump();
}

Future<void> tap(WidgetTester t, String title) async {
  final item = find.text(title).first;
  await t.ensureVisible(item);
  await t.pump();
  await t.tap(item);
  await transition(t);
}

GoRouter current(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Screen).last));
void main() {
  testWidgets('Music and effects save independently for each pilot', (t) async {
    final d = await start(t, width: 320);
    final pilot = d.user!;
    current(t).push('/settings/notifications');
    await transition(t);
    expect(d.soundtrack.name, 'orbit');
    await tap(t, 'Звуковые эффекты');
    expect(d.flag('sound'), isFalse);
    expect(d.flag('music'), isTrue);
    await tap(t, 'Tower of Heaven');
    expect(d.soundtrack.name, 'tower');
    await tap(t, 'Музыка');
    expect(d.flag('music'), isFalse);
    await d.load((id: 'two', nick: 'Орион', email: 'two@example.org'));
    expect(d.flag('music'), isTrue);
    expect(d.flag('sound'), isTrue);
    expect(d.soundtrack.name, 'orbit');
    await d.load(pilot);
    expect(d.flag('sound'), isFalse);
    expect(d.flag('music'), isFalse);
    expect(d.soundtrack.name, 'tower');
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Previous mute also applies to the new soundtrack', (t) async {
    final d = await start(t);
    await d.profiles.save('one', {'sound': false});
    await d.load(d.user!);
    expect(d.flag('music'), isFalse);
    await t.pumpWidget(const SizedBox());
  });
  test('Exactly 16 unique routes', () => expect(routes.toSet(), hasLength(16)));
  testWidgets('Hints are optional, editable and scoped to the current turn', (
    t,
  ) async {
    await start(t);
    final ctx = t.element(find.byType(Screen).first);
    final catalog = ProviderScope.containerOf(
      ctx,
      listen: false,
    ).read(promptProvider);
    DiveLaunchConfig config(int i) =>
        DiveLaunchConfig(mode: Mode.themed, packId: 2, seedOrDate: 'seed$i');
    final cfg = List.generate(
      200,
      config,
    ).firstWhere((v) => catalog.select(v).first.id == 'games_06');
    current(t).push('/dive/play', extra: cfg);
    await transition(t);
    expect(find.text('Назови игрового персонажа'), findsOneWidget);
    final field = find.byType(TextField);
    t.view.viewInsets = const FakeViewPadding(bottom: 310);
    addTearDown(t.view.resetViewInsets);
    await t.enterText(field, 'Леон');
    await transition(t);
    expect(find.byType(AnswerHints), findsOneWidget);
    expect(find.text('Леон Кеннеди').hitTestable(), findsOneWidget);
    expect(find.textContaining('310'), findsNothing);
    await tap(t, 'Леон Кеннеди');
    final controller = t.widget<TextField>(field).controller!;
    expect(controller.text, 'Леон Кеннеди');
    expect(controller.selection.baseOffset, controller.text.length);
    expect(find.byType(AnswerHints), findsNothing);
    expect(find.byType(PullResultScreen), findsNothing);
    await t.enterText(field, 'Леон');
    await transition(t);
    await t.tap(find.byTooltip('Скрыть подсказки'));
    await transition(t);
    expect(controller.text, 'Леон');
    expect(find.byType(AnswerHints), findsNothing);
    await t.enterText(field, 'Кенн');
    await transition(t);
    await tap(t, 'Леон Кеннеди');
    t.view.resetViewInsets();
    await transition(t);
    await tap(t, 'Запустить ракету');
    await t.pump(const Duration(milliseconds: 2800));
    await transition(t);
    final r = t.widget<PullResultScreen>(find.byType(PullResultScreen)).result;
    expect(r.answerText, 'Леон Кеннеди');
    expect(r.pointsDelta, 310);
    await tap(t, 'Лететь дальше');
    expect(controller.text, isEmpty);
    expect(find.byType(AnswerHints), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Transfer draft email to registration and reset', (t) async {
    await start(t, auth: false);
    await tap(t, 'У меня уже есть аккаунт');
    await t.enterText(find.byType(TextField).first, 'vega@example.org');
    await tap(t, 'Забыли пароль?');
    expect(find.text('vega@example.org'), findsOneWidget);
    await tap(t, 'Вернуться ко входу');
    await tap(t, 'Создать аккаунт');
    expect(find.text('vega@example.org'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Layout, friend profile, deep links and hub destinations', (
    t,
  ) async {
    final d = await start(t, width: 340);
    final router = current(t);
    for (final p in [
      '/menu',
      '/friends',
      '/profile',
      '/party',
      '/settings/notifications?section=faq',
      '/settings/notifications?section=history',
      '/archive',
      '/packs',
    ]) {
      router.go(p);
      await transition(t);
      expect(find.byType(Screen), findsOneWidget, reason: p);
    }
    router.push('/profile', extra: d.friends.first);
    await transition(t);
    expect(find.text('Луна'), findsOneWidget);
    router.go('/home');
    await transition(t);
    router.go(NotificationPayload.daily.target.toString());
    await transition(t);
    expect(
      t.widget<DiveGameplayScreen>(find.byType(DiveGameplayScreen)).config.mode,
      Mode.daily,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Protected deep link survives sign-in and selects the right pack',
    (t) async {
      final state = await start(t, auth: false);
      final router = current(t);
      router.go('albireo://app/dive/play?mode=themed&pack=1');
      await transition(t);
      expect(find.text('Войти'), findsOneWidget);
      await state.load((id: 'one', nick: 'Вега', email: 'vega@example.org'));
      router.go(destination(state));
      await transition(t);
      final cfg = t
          .widget<DiveGameplayScreen>(find.byType(DiveGameplayScreen))
          .config;
      expect(cfg.packId, 1);
      expect(cfg.mode, Mode.themed);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Party mode rotates turns and preserves the code', (t) async {
    await start(t);
    final cfg = DiveLaunchConfig(
      mode: Mode.party,
      roomCode: 'TEST',
      seedOrDate: 'TEST',
      players: ['Вега', 'Орёл'],
    );
    current(t).push('/dive/play', extra: cfg);
    await transition(t);
    expect(find.text('Ход пилота · Вега'), findsOneWidget);
    expect(
      t
          .widget<DiveGameplayScreen>(find.byType(DiveGameplayScreen))
          .config
          .roomCode,
      'TEST',
    );
    await tap(t, 'Пропустить вопрос');
    await t.pump(const Duration(milliseconds: 2800));
    await transition(t);
    expect(
      t
          .widget<PullResultScreen>(find.byType(PullResultScreen))
          .result
          .pointsDelta,
      0,
    );
    await tap(t, 'Лететь дальше');
    expect(find.text('Ход пилота · Орёл'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Launch, seven answers, summary, archive and user isolation', (
    t,
  ) async {
    final d = await start(t);
    await tap(t, 'Начать полёт');
    for (int i = 0; i < 7; i++) {
      expect(find.byType(DiveGameplayScreen), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Звёздный свет $i');
      await tap(t, 'Запустить ракету');
      await t.pump(const Duration(milliseconds: 2800));
      await transition(t);
      if (i < 6) {
        expect(find.byType(PullResultScreen), findsOneWidget);
        expect(
          t
              .widget<PullResultScreen>(find.byType(PullResultScreen))
              .result
              .promptIndex,
          i,
        );
        await tap(t, 'Лететь дальше');
      } else {
        await tap(t, 'Итоги полёта');
      }
    }
    expect(find.byType(DiveSummaryScreen), findsOneWidget);
    expect(d.log.single.entries, hasLength(7));
    expect(d.log.single.telemetry, hasLength(7));
    expect(find.text('Маршрут полёта'), findsOneWidget);
    expect(d.log.single.totalScore, greaterThan(0));
    final saved = d.log.single;
    await tap(t, 'На орбиту');
    await tap(t, 'Архив');
    await tap(t, 'Полёт дня');
    final r = t
        .widget<DiveSummaryScreen>(find.byType(DiveSummaryScreen))
        .result;
    expect(r.isReadOnly, isTrue);
    expect(r.sessionId, saved.sessionId);
    expect(r.totalScore, saved.totalScore);
    await t.pumpWidget(const SizedBox());
    expect(d.runs.read('one').single.entries, hasLength(7));
    expect(d.runs.read('two'), isEmpty);
  });
}
