part of '../main.dart';

class HomeHubScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final d = ref.watch(appState);
    final daily = d.log
        .where((r) => r.mode == Mode.daily && r.date == today())
        .firstOrNull;
    return Screen(
      [
        Row(
          children: [
            IconButton(
              tooltip: 'Меню',
              icon: const Icon(Icons.menu),
              onPressed: () => c.go('/menu'),
            ),
            Expanded(child: Center(child: pic('logo', 140))),
            IconButton(
              tooltip: 'Уведомления',
              onPressed: () =>
                  c.push('/settings/notifications?section=history'),
              icon: Badge(
                isLabelVisible: d.unread > 0,
                label: txt('${d.unread}', 11, night, 600),
                backgroundColor: coral,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ],
        ),
        gap(23),
        fit(txt('Орбитальная станция', 26, white, 700)),
        gap(23),
        const FloatingRocket(187),
        gap(15),
        tile(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: mint,
                  ),
                  gap(8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: fit(txt(dateLabel(today()), 14, mint, 600)),
                    ),
                  ),
                  const Icon(Icons.schedule, size: 17, color: muted),
                  gap(5),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: fit(const Countdown()),
                    ),
                  ),
                ],
              ),
              gap(21),
              txt('Полёт дня', 24, white, 700),
              gap(6),
              txt(
                daily == null
                    ? '7 вопросов  ·  30 секунд на ответ'
                    : '${number(daily.maxDepthMeters)} м  ·  ${daily.totalScore} очков',
                15,
                muted,
              ),
              gap(22),
              action(
                daily == null ? 'Начать полёт' : 'Посмотреть итог',
                () => daily == null
                    ? launch(c, Mode.daily)
                    : c.push(
                        '/dive/summary',
                        extra: ArchiveEntryArgs(daily).open(),
                      ),
                icon: daily == null
                    ? Icons.rocket_launch_rounded
                    : Icons.arrow_forward,
              ),
              gap(4),
            ],
          ),
          pad: 19,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff20365b), panel],
          ),
          stroke: const Color(0xff435b86),
        ),
        gap(17),
        Row(
          children: [
            for (int i = 0; i < 2; i++) ...[
              if (i == 1) gap(10),
              Expanded(
                child: tile(
                  Row(
                    children: [
                      if (i == 0)
                        const Icon(
                          Icons.local_fire_department_outlined,
                          color: coral,
                          size: 27,
                        )
                      else
                        pic('rank', 31),
                      gap(7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            fit(
                              txt(i == 0 ? 'Серия' : 'Текущий ранг', 13, muted),
                            ),
                            gap(4),
                            fit(
                              txt(
                                i == 0 ? '${d.streak} дн.' : ranks[d.rank],
                                16,
                                white,
                                700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  pad: 14,
                  tap: () => c.go(i == 0 ? '/archive' : '/profile'),
                ),
              ),
            ],
          ],
        ),
        gap(13),
        action(
          'Быстрый старт',
          () => launch(c, Mode.unlimited),
          icon: Icons.all_inclusive,
          secondary: true,
        ),
      ],
      nav: 0,
      scene: 'station',
    );
  }
}

class Countdown extends StatefulWidget {
  const Countdown();
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final Timer timer;
  String currentDay = today();
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (currentDay != today()) {
        currentDay = today();
        deck(context).dayChanged();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final now = DateTime.now();
    final rem = DateTime(now.year, now.month, now.day + 1).difference(now);
    return txt(
      [
        rem.inHours,
        rem.inMinutes % 60,
        rem.inSeconds % 60,
      ].map((x) => x.toString().padLeft(2, '0')).join(':'),
      14,
      muted,
      600,
    );
  }
}

class ModeMenuScreen extends StatelessWidget {
  @override
  Widget build(BuildContext c) {
    final d = deck(c);
    final daily = d.log
        .where((r) => r.mode == Mode.daily && r.date == today())
        .firstOrNull;
    return Screen([
      top(
        c,
        'Меню',
        left: IconButton(
          onPressed: () => c.go('/home'),
          icon: const Icon(Icons.close),
        ),
      ),
      gap(18),
      heading('Режимы игры'),
      gap(14),
      for (int j = 0; j < 2; j++)
        Padding(
          padding: const EdgeInsets.only(bottom: 13),
          child: Row(
            children: [
              for (int i = j * 2; i < j * 2 + 2; i++) ...[
                if (i.isOdd) gap(12),
                Expanded(
                  child: tile(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            Align(
                              alignment: const Alignment(.6, 0),
                              child: pic(
                                ['planet2', 'planet0', 'art3', 'art2'][i],
                                90,
                                74,
                              ),
                            ),
                            Icon(
                              [
                                Icons.calendar_today_outlined,
                                Icons.all_inclusive,
                                Icons.people_outline,
                                Icons.layers_outlined,
                              ][i],
                              size: 20,
                              color: [mint, violet, coral, gold][i],
                            ),
                          ],
                        ),
                        gap(6),
                        fit(
                          txt(
                            [
                              'Полёт дня',
                              'Без лимита',
                              'Вечеринка',
                              'Наборы тем',
                            ][i],
                            16,
                            white,
                            700,
                          ),
                        ),
                      ],
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        [
                          const Color(0xff183857),
                          const Color(0xff302755),
                          const Color(0xff49234b),
                          const Color(0xff5b2b3c),
                        ][i],
                        panel,
                      ],
                    ),
                    pad: 13,
                    tap: () {
                      if (i == 0 && daily != null) {
                        c.push(
                          '/dive/summary',
                          extra: ArchiveEntryArgs(daily).open(),
                        );
                        return;
                      }
                      if (i < 2) {
                        launch(c, Mode.values[i]);
                      } else {
                        c.push(i == 2 ? '/party' : '/packs');
                      }
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      gap(12),
      heading('Станция'),
      gap(14),
      tile(
        Column(
          children: [
            for (int i = 0; i < 5; i++)
              rowLink(
                [
                  Icons.inventory_2_outlined,
                  Icons.people_outline,
                  Icons.person_outline,
                  Icons.tune,
                  Icons.help_outline,
                ][i],
                [
                  'Архив',
                  'Друзья',
                  'Профиль',
                  'Настройки',
                  'Вопросы и ответы',
                ][i],
                () {
                  if (i < 3) {
                    c.go(['/archive', '/friends', '/profile'][i]);
                  } else {
                    c.push(
                      i == 3
                          ? '/settings/notifications'
                          : '/settings/notifications?section=faq',
                    );
                  }
                },
                color: [blue, mint, violet, gold, muted][i],
              ),
          ],
        ),
        pad: 0,
      ),
    ], nav: 2);
  }
}

class ThemedPacksScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<ThemedPacksScreen> createState() => _ThemedPacksState();
}

class _ThemedPacksState extends ConsumerState<ThemedPacksScreen> {
  int filter = 0, selected = 0;
  @override
  Widget build(BuildContext c) {
    final d = ref.watch(appState);
    final ids = [
      for (int i = 0; i < categories.length; i++)
        if (filter == 0 || unlocked(d, i) == (filter == 1)) i,
    ];
    return Screen([
      top(c, 'Наборы тем'),
      gap(14),
      choices(
        ['Все', 'Доступные', 'Закрытые'],
        filter,
        (i) => setState(() => filter = i),
      ),
      gap(14),
      if (filter != 2) ...[
        action(
          'Играть · ${packTitles[selected]}',
          () => launch(c, Mode.themed, pack: selected),
          icon: Icons.north,
        ),
        gap(20),
      ],
      if (ids.isEmpty) centerText('Все наборы уже открыты!', 17, mint),
      for (int j = 0; j < ids.length; j += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              for (int k = j; k <= j + 1; k++) ...[
                if (k != j) gap(12),
                Expanded(
                  child: k >= ids.length
                      ? const SizedBox()
                      : pack(c, d, ids[k]),
                ),
              ],
            ],
          ),
        ),
      gap(8),
      if (filter != 2)
        action(
          'Начать с выбранным набором',
          () => launch(c, Mode.themed, pack: selected),
          icon: Icons.play_arrow_outlined,
        ),
    ]);
  }

  Widget pack(BuildContext c, FlightDeck d, int i) {
    final ok = unlocked(d, i);
    return tile(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Center(
                child: Opacity(
                  opacity: ok ? 1 : .4,
                  child: Container(
                    height: 94,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          colors[i % 5].withValues(alpha: .3),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: i == 9
                        ? pic('planet0', 113, 91)
                        : Icon(
                            const [
                              Icons.ramen_dining,
                              Icons.movie_outlined,
                              Icons.sports_esports_outlined,
                              Icons.work_outline,
                              Icons.devices,
                              Icons.headphones,
                              Icons.public,
                              Icons.chair_outlined,
                              Icons.alternate_email,
                            ][i],
                            size: 51,
                            color: colors[i % 5],
                          ),
                  ),
                ),
              ),
              if (!ok)
                const Positioned.fill(child: Icon(Icons.lock_outline))
              else if (selected == i)
                const Align(
                  alignment: Alignment.topRight,
                  child: Icon(Icons.check_circle, color: mint, size: 20),
                ),
            ],
          ),
          gap(6),
          SizedBox(
            height: 42,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                packTitles[i],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style(15, white, 700),
              ),
            ),
          ),
          gap(5),
          fit(
            txt(
              ok ? '10 вопросов · 7 за полёт' : 'Ранг «${ranks[i - 5]}»',
              13,
              muted,
            ),
          ),
        ],
      ),
      stroke: selected == i ? mint : border,
      pad: 12,
      tap: () => ok
          ? setState(() => selected = i)
          : toast('Нужен средний балл от ${limits[i - 5]}.'),
    );
  }
}

class ArchiveScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveState();
}

class _ArchiveState extends ConsumerState<ArchiveScreen> {
  int filter = 0;
  @override
  Widget build(BuildContext c) {
    final all = ref.watch(appState).log;
    final entries = all.where(
      (e) =>
          filter == 0 ||
          filter == 1 && e.mode == Mode.daily ||
          filter == 2 && e.mode == Mode.themed,
    );
    return Screen([
      top(c, 'Архив'),
      gap(14),
      choices(
        ['Все', 'Дня', 'Тематические'],
        filter,
        (i) => setState(() => filter = i),
      ),
      gap(22),
      if (all.isNotEmpty) ...[
        tile(
          Row(
            children: [
              Icon(
                zoneIcons[ref.watch(appState).highestZoneReached],
                color: gold,
              ),
              gap(10),
              Expanded(
                child: txt(
                  zoneNames[ref.watch(appState).highestZoneReached],
                  15,
                  white,
                  700,
                ),
              ),
              txt('${number(ref.watch(appState).best)} м', 15, mint, 700),
            ],
          ),
        ),
        gap(18),
      ],
      heading('Журнал полётов', txt('${entries.length}', 16, mint)),
      gap(15),
      if (entries.isEmpty) ...[
        gap(40),
        pic('planet0', 160, 135),
        gap(18),
        centerText('Здесь появятся итоги полётов', 17, muted),
        gap(30),
        action('Выбрать режим', () => c.go('/menu')),
      ],
      for (final e in entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: reportTile(c, e),
        ),
    ], nav: 1);
  }
}

Widget reportTile(BuildContext c, DiveSummaryArgs e) => tile(
  Row(
    children: [
      pic(['planet2', 'planet0', 'art2', 'art3'][e.mode.index], 46, 45),
      gap(8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fit(txt(e.title, 15, white, 700)),
            gap(4),
            txt(dateLabel(e.date), 13, muted),
            fit(txt(zoneNames[e.highestZoneReached], 13, gold, 500)),
          ],
        ),
      ),
      gap(6),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          txt('${number(e.maxDepthMeters)} м', 15, mint, 600),
          txt('${number(e.totalScore)} оч.', 13, muted),
        ],
      ),
      const Icon(Icons.chevron_right, color: muted, size: 18),
    ],
  ),
  pad: 12,
  tap: () => c.push('/dive/summary', extra: ArchiveEntryArgs(e).open()),
);
