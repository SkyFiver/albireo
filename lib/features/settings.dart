part of '../main.dart';

class NotificationsSettingsScreen extends ConsumerStatefulWidget {
  final String? section;
  const NotificationsSettingsScreen(this.section);
  @override
  ConsumerState<NotificationsSettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<NotificationsSettingsScreen> {
  bool working = false;
  final target = GlobalKey();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && target.currentContext != null) {
        Scrollable.ensureVisible(target.currentContext!, alignment: .15);
        if (widget.section == 'history') deck(context).update({'unread': 0});
      }
    });
  }

  Future<void> change(String key, bool value) async {
    if (working) return;
    setState(() => working = true);
    final d = deck(context);
    try {
      if (value && !await d.push.allow()) {
        toast('Разреши уведомления в настройках телефона.');
        return;
      }
      if (key == 'test') {
        const p = NotificationPayload(
          '/dive/play',
          'Альбирео · Проверка',
          'Нажми, чтобы начать полёт.',
          '{"mode":"unlimited"}',
        );
        await d.push.show(p);
        d.record(p);
        toast('Уведомление отправлено на устройство.');
      } else {
        if (key == 'daily') {
          await d.push.schedule(value);
        } else {
          await d.push.topic(key, value);
        }
        d.update({key: value});
      }
    } catch (e) {
      toast('Проверь разрешения на уведомления и сеть.');
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final d = ref.watch(appState);
    Widget sw(
      String key,
      String title,
      IconData icon, {
      bool push = false,
      String? sub,
    }) {
      final enabled =
          (!push || !working) &&
          (key != 'friendsPush' && key != 'events' || d.cloud);
      void toggle(bool v) {
        if (!enabled) return;
        if (push) {
          change(key, v);
        } else {
          d.update({key: v});
          if (key == 'sound' && v) d.audio.play(Cue.select);
        }
      }

      return SwitchListTile(
        activeThumbColor: mint,
        value: d.flag(key),
        secondary: Icon(icon, color: muted, size: 21),
        title: txt(title, 15, white, 500),
        subtitle: sub == null ? null : txt(sub, 12, muted),
        onChanged: enabled ? toggle : null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      );
    }

    return Screen([
      top(c, 'Настройки'),
      gap(20),
      heading('Аккаунт и игра'),
      gap(13),
      tile(
        Column(
          children: [
            rowLink(
              Icons.person_outline,
              'Аккаунт',
              () => c.go('/profile'),
              sub: d.nick,
            ),
            sw('english', 'Вопросы на английском', Icons.language),
            sw('crt', 'Эффект ЭЛТ (CRT)', Icons.tv),
          ],
        ),
        pad: 0,
      ),
      gap(24),
      heading('Звук'),
      gap(13),
      tile(
        Column(
          children: [
            sw('sound', 'Звуковые эффекты', Icons.volume_up_outlined),
            sw(
              'music',
              'Музыка',
              Icons.music_note_rounded,
              sub: d.soundtrack == Soundtrack.orbit
                  ? 'Orbit · Альбирео'
                  : 'Tower of Heaven · Feint',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: choices(
                [for (final track in Soundtrack.values) track.label],
                d.soundtrack.index,
                (i) => d.update({'track': Soundtrack.values[i].name}),
              ),
            ),
          ],
        ),
        pad: 0,
      ),
      gap(24),
      heading('Уведомления'),
      gap(13),
      tile(
        Column(
          children: [
            sw(
              'daily',
              'Полёт дня',
              Icons.calendar_today_outlined,
              push: true,
              sub: 'Каждый день около 19:00',
            ),
            sw('friendsPush', 'Друзья', Icons.group_outlined, push: true),
            sw('events', 'События', Icons.auto_awesome_outlined, push: true),
            if (!d.cloud)
              Padding(
                padding: side,
                child: txt(
                  'Облачные рассылки требуют подключения Firebase. Напоминания работают локально.',
                  13,
                  muted,
                ),
              ),
            if (kDebugMode || !d.cloud)
              rowLink(
                Icons.notifications_active_outlined,
                'Проверить уведомления',
                () => change('test', true),
              ),
            ExpansionTile(
              key: widget.section == 'history' ? target : null,
              initiallyExpanded: widget.section == 'history',
              onExpansionChanged: (v) {
                if (v) d.update({'unread': 0});
              },
              title: txt('История уведомлений', 15, white, 600),
              children: [
                if (d.history.isEmpty)
                  const ListTile(title: Text('Сообщений пока нет')),
                for (final p in d.history)
                  rowLink(
                    Icons.mail_outline,
                    p.title,
                    () => c.go(p.target.toString()),
                    sub: p.body,
                  ),
              ],
            ),
          ],
        ),
        pad: 0,
      ),
      gap(24),
      KeyedSubtree(
        key: widget.section == 'faq' ? target : null,
        child: heading('Вопросы и ответы'),
      ),
      gap(14),
      tile(
        Column(
          children: [
            for (final q in const [
              (
                'Как определяется редкость?',
                'У каждого ответа из базы своя редкость. Введи несколько букв и коснись подходящего варианта, чтобы вставить его. Свою формулировку тоже можно отправить — её оценит локальный алгоритм. Повтор в одном полёте не даёт очков.',
              ),
              (
                'Как получить новый ранг?',
                'Ранг полёта зависит от среднего балла семи ответов. Пороги — 151, 251, 351 и 450 очков. За каждое продолжение серии от 351 очка бонус к высоте растёт на 500 м. Зенит начинается на 12 000 м.',
              ),
              (
                'Где хранятся результаты?',
                'На этом устройстве, отдельно для каждого аккаунта. График итогов использует модель распределения.',
              ),
            ])
              ExpansionTile(
                title: txt(q.$1, 15),
                childrenPadding: const EdgeInsets.all(16),
                children: [txt(q.$2, 14, muted)],
              ),
          ],
        ),
        pad: 0,
      ),
    ]);
  }
}
