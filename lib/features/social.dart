part of '../main.dart';

class PartyLobbyScreen extends StatefulWidget {
  final String? code;
  const PartyLobbyScreen(this.code);
  @override
  State<PartyLobbyScreen> createState() => _PartyState();
}

class _PartyState extends State<PartyLobbyScreen> {
  late String code =
      widget.code != null && RegExp(r'^[A-Z0-9]{4}$').hasMatch(widget.code!)
      ? widget.code!
      : newCode();
  String newCode() => List.generate(
    4,
    (_) =>
        'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[Random.secure().nextInt(
          'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'.length,
        )],
  ).join();
  final guests = <String>[];
  final ready = <String>{};
  Future<void> join() async {
    final value = (await ask(
      context,
      'Войти по коду',
      hint: '4 буквы или цифры',
    ))?.toUpperCase();
    if (value == null || !mounted) return;
    if (!RegExp(r'^[A-Z0-9]{4}$').hasMatch(value)) {
      toast('Нужны 4 латинские буквы или цифры.');
      return;
    }
    setState(() {
      code = value;
      guests.clear();
      ready.clear();
    });
  }

  Future<void> add() async {
    final name = await ask(context, 'Добавить игрока');
    if (name == null || !mounted) return;
    if (guests.contains(name) || name == deck(context).nick) {
      toast('Этот позывной занят');
      return;
    }
    setState(() => guests.add(name));
  }

  @override
  Widget build(BuildContext c) {
    final players = [deck(c).nick, ...guests];
    return Screen([
      top(
        c,
        'Вечеринка',
        right: IconButton(
          icon: const Icon(Icons.help_outline),
          onPressed: () => message(
            c,
            'Как играть',
            'Добавьте участников на одном телефоне и передавайте его по очереди. На всех 7 вопросов. Одинаковый код даёт одинаковый порядок вопросов на разных телефонах. Результаты хранятся отдельно.',
          ),
        ),
      ),
      gap(10),
      Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: [
          link('Новая комната', () {
            setState(() {
              code = newCode();
              ready.clear();
              guests.clear();
            });
          }),
          link('Войти по коду', join, muted),
        ],
      ),
      gap(10),
      tile(
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  txt('Код комнаты', 15, muted),
                  gap(8),
                  Row(
                    children: [
                      Flexible(child: fit(txt(code, 32, white, 700))),
                      IconButton(
                        tooltip: 'Копировать код',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: code));
                          toast('Код скопирован');
                        },
                        icon: const Icon(Icons.copy, color: mint, size: 20),
                      ),
                    ],
                  ),
                  link('Пригласить', () => copyInvite(code)),
                ],
              ),
            ),
            pic('art3', 100, 122),
          ],
        ),
        gradient: const LinearGradient(colors: [Color(0xff30285b), panel]),
      ),
      gap(22),
      heading('Экипаж', txt('${players.length} из 7', 14, mint)),
      gap(12),
      tile(
        Column(
          children: [
            for (int i = 0; i < players.length; i++)
              ListTile(
                leading: pic('pilot${i == 0 ? deck(c).avatar : i % 5}', 40, 40),
                title: txt(players[i], 16, white, 600),
                subtitle: i == 0
                    ? txt('Ведущий', 13, gold)
                    : txt(
                        ready.contains(players[i])
                            ? 'Готов'
                            : 'Нажми для готовности',
                        13,
                        ready.contains(players[i]) ? mint : muted,
                      ),
                onTap: i == 0
                    ? null
                    : () {
                        setState(() {
                          if (!ready.add(players[i])) ready.remove(players[i]);
                        });
                      },
                trailing: i == 0
                    ? null
                    : IconButton(
                        tooltip: 'Убрать',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          ready.remove(players[i]);
                          guests.remove(players[i]);
                        }),
                      ),
              ),
            if (players.length < 7) link('+ Добавить игрока', add),
          ],
        ),
        pad: 4,
      ),
      gap(20),
      centerText(
        'Локальная игра • Передавайте телефон по очереди. Код задаёт общий набор вопросов.',
        14,
        muted,
      ),
      gap(20),
      action(
        'Начать игру',
        guests.isNotEmpty && ready.length == guests.length
            ? () => launch(c, Mode.party, code: code, players: players)
            : null,
        icon: Icons.play_arrow,
      ),
      gap(8),
      link('Покинуть комнату', () => back(c), coral),
    ]);
  }
}

void copyInvite(String code) {
  Clipboard.setData(
    ClipboardData(
      text:
          'Сыграем в «Альбирео»? Код полёта $code · albireo://app/party?code=$code',
    ),
  );
  toast('Приглашение скопировано. Отправь его другу.');
}

class FriendsScreen extends ConsumerStatefulWidget {
  @override
  ConsumerState<FriendsScreen> createState() => _FriendsState();
}

class _FriendsState extends ConsumerState<FriendsScreen> {
  bool showLocal = false;
  Future<void> add() async {
    final name = await ask(context, 'Добавить друга');
    if (name == null || !mounted) return;
    final d = deck(context);
    if (name == d.nick || d.friends.any((e) => e.name == name)) {
      toast('Этот позывной уже есть.');
      return;
    }
    d.update({
      'friends': [...?d.data['friends'] as List?, name],
    });
  }

  @override
  Widget build(BuildContext c) {
    final d = ref.watch(appState);
    final other = d.friends.skip(showLocal ? 4 : 0);
    final me = FriendProfileArgs(d.nick, d.avatar, d.best, d.log.length);
    final all = [me, ...other]..sort((a, b) => b.best.compareTo(a.best));
    return Screen([
      top(
        c,
        'Друзья',
        right: IconButton(
          tooltip: 'Добавить',
          onPressed: add,
          icon: const Icon(Icons.add),
        ),
      ),
      gap(12),
      choices(
        ['Все пилоты', 'Мои друзья'],
        showLocal ? 1 : 0,
        (v) => setState(() => showLocal = v == 1),
      ),
      gap(21),
      heading('Лучшая высота'),
      gap(9),
      txt(
        showLocal
            ? 'Список на этом устройстве'
            : 'Включены 4 демонстрационных пилота',
        13,
        muted,
      ),
      gap(16),
      for (int i = 0; i < all.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: tile(
            Row(
              children: [
                txt('${i + 1}', 15, i == 0 ? gold : muted, 700),
                gap(11),
                pic('pilot${all[i].avatar}', 42, 42),
                gap(11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      txt(
                        '${all[i].name}${all[i] == me ? ' (вы)' : ''}',
                        16,
                        white,
                        600,
                      ),
                      txt('Полёты · ${all[i].flights}', 13, muted),
                    ],
                  ),
                ),
                gap(5),
                txt(
                  '${number(all[i].best)} м',
                  15,
                  all[i] == me ? mint : white,
                  700,
                ),
                const Icon(Icons.chevron_right, color: muted, size: 18),
              ],
            ),
            stroke: all[i] == me ? mint : border,
            fill: all[i] == me ? const Color(0xff113344) : panel,
            pad: 13,
            tap: () => c.push('/profile', extra: all[i] == me ? null : all[i]),
          ),
        ),
      gap(20),
      action(
        'Пригласить друга',
        () => c.push('/party'),
        icon: Icons.send_outlined,
      ),
    ], nav: 3);
  }
}

class ProfileScreen extends ConsumerWidget {
  final FriendProfileArgs? friend;
  const ProfileScreen(this.friend);
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final d = ref.watch(appState);
    final other = friend;
    final best = other?.best ?? d.best;
    final score = other?.bearing ?? d.bestBearing;
    final list = [...d.log]
      ..sort((a, b) => b.maxDepthMeters.compareTo(a.maxDepthMeters));
    return Screen([
      top(
        c,
        'Профиль',
        right: other != null
            ? null
            : IconButton(
                tooltip: 'Настройки',
                onPressed: () => c.push('/settings/notifications'),
                icon: const Icon(Icons.tune),
              ),
      ),
      gap(20),
      Center(
        child: Stack(
          children: [
            pic('pilot${other?.avatar ?? d.avatar}', 105, 105),
            if (other == null)
              Positioned(
                bottom: 1,
                right: 0,
                child: IconButton.filled(
                  tooltip: 'Изменить аватар',
                  icon: const Icon(Icons.edit, size: 16),
                  onPressed: () => d.update({'avatar': (d.avatar + 1) % 5}),
                ),
              ),
          ],
        ),
      ),
      gap(14),
      centerText(other?.name ?? d.nick, 26, white, 700),
      gap(4),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(tierIcons[rankIndex(score)], color: colors[rankIndex(score)]),
          gap(5),
          Flexible(
            child: fit(
              txt(ranks[rankIndex(score)], 16, colors[rankIndex(score)], 700),
            ),
          ),
        ],
      ),
      if (other == null) ...[
        gap(6),
        centerText(d.user?.email ?? '', 14, muted),
        link('Изменить позывной', () async {
          final name = await ask(c, 'Новый позывной', initial: d.nick);
          if (name != null && name.length >= 2) d.update({'nick': name});
        }),
      ],
      gap(20),
      tile(
        Row(
          children: [
            stat('${other?.flights ?? d.log.length}', 'Полёты', white),
            stat('${number(best)} м', 'Рекорд'),
            if (other == null) stat('${d.streak} дн.', 'Серия', gold),
          ],
        ),
      ),
      gap(12),
      centerText('Высшая точка · ${zoneNames[zoneAt(best)]}', 14, mint, 600),
      gap(14),
      bearing(score),
      gap(8),
      centerText('Лучший средний балл за полёт', 13, muted),
      gap(18),
      if (other == null) ...[
        heading('Лучшие полёты', link('Архив', () => c.go('/archive'))),
        if (list.isEmpty) ...[
          gap(12),
          centerText('Заверши полёт, чтобы увидеть первый рекорд.', 15, muted),
          gap(16),
          action('Начать полёт', () => launch(c, Mode.daily)),
        ],
        for (final e in list.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: reportTile(c, e),
          ),
        gap(16),
        link('Выйти из аккаунта', () async {
          final confirm = await showDialog<bool>(
            context: c,
            builder: (ctx) => AlertDialog(
              title: txt('Выйти из аккаунта?', 20, white, 700),
              content: txt('История полётов останется на устройстве.'),
              actions: [
                link('Отмена', () => Navigator.pop(ctx)),
                link('Выйти', () => Navigator.pop(ctx, true), coral),
              ],
            ),
          );
          if (confirm != true || !c.mounted) return;
          await d.logout();
          if (c.mounted) c.go('/auth/login');
        }, coral),
      ] else ...[
        gap(20),
        centerText(
          'Разница с твоим рекордом · ${number((best - d.best).abs())} м',
          16,
          muted,
        ),
        gap(25),
        action(
          'Пригласить в игру',
          () => c.push('/party'),
          icon: Icons.send_outlined,
        ),
      ],
    ], nav: other == null ? 4 : null);
  }
}
