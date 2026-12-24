part of '../main.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen();
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  Widget build(BuildContext c) => Scaffold(
    body: Center(
      child: AspectRatio(
        aspectRatio: 390 / 844,
        child: LayoutBuilder(
          builder: (c, b) {
            final h = b.maxHeight, w = b.maxWidth;
            return Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/sky.png', fit: BoxFit.fill),
                Positioned(
                  top: h * .268,
                  left: 0,
                  right: 0,
                  child: Column(
                    children: [
                      pic('logo', w),
                      gap(h * .014),
                      centerText(
                        'Насколько высоко ты мыслишь?',
                        w * .04,
                        muted,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: h * .484,
                  left: 0,
                  right: 0,
                  child: FloatingRocket(h * .332),
                ),
                Positioned(
                  left: w * .192,
                  right: w * .192,
                  top: h * .83,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 2100),
                    onEnd: () {
                      if (!mounted) return;
                      final d = deck(c);
                      d.started = true;
                      c.go(destination(d));
                    },
                    builder: (c, v, _) => Column(
                      children: [
                        centerText('Готовим ракету…', w * .039),
                        gap(h * .022),
                        Row(
                          children: [
                            for (int i = 0; i < 24; i++)
                              Expanded(
                                child: Container(
                                  height: w * .025,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  color: i < v * 24 ? mint : border,
                                ),
                              ),
                          ],
                        ),
                        gap(h * .021),
                        centerText(
                          '${(v * 100).round()}%',
                          w * .038,
                          mint,
                          600,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class OnboardingScreen extends StatelessWidget {
  @override
  Widget build(BuildContext c) => Screen([
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        pic('logo', 130),
        link('Пропустить', () => c.go('/auth/login')),
      ],
    ),
    gap(15),
    const FloatingRocket(200, angle: .45),
    gap(62),
    centerText('Как играть', 29, white, 700),
    gap(19),
    info(
      Icons.layers_outlined,
      mint,
      '7 вопросов за полёт',
      'На каждый ответ есть 30 секунд.',
    ),
    info(
      Icons.auto_awesome_outlined,
      violet,
      'Редкие ответы поднимают выше',
      'Чем необычнее идея, тем больше очков.',
    ),
    info(
      Icons.shield_outlined,
      gold,
      'Повышай свой ранг',
      'Бей рекорды и открывай новые звания.',
    ),
    gap(32),
    action('Начать', () => c.go('/auth/register'), icon: Icons.arrow_forward),
    gap(12),
    link('У меня уже есть аккаунт', () => c.go('/auth/login')),
  ], scene: 'orbit');
}

class AccessScreen extends StatefulWidget {
  final String route;
  final AuthDraftArgs draft;
  const AccessScreen(this.route, this.draft, {super.key});
  @override
  State<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends State<AccessScreen> {
  late final email = TextEditingController(text: widget.draft.email);
  late final nick = TextEditingController(text: widget.draft.nick);
  final password = TextEditingController(), code = TextEditingController();
  bool hide = true, busy = false, accept = false;
  String error = '';
  bool get reset => widget.route.endsWith('reset');
  bool get register => widget.route.endsWith('register');
  @override
  void dispose() {
    for (final x in [nick, email, password, code]) {
      x.dispose();
    }
    super.dispose();
  }

  void switchTo(String route) {
    if (!busy)
      context.go(
        route,
        extra: AuthDraftArgs(email: email.text.trim(), nick: nick.text.trim()),
      );
  }

  Future<void> submit() async {
    if (busy) return;
    final d = deck(context),
        mail = email.text.toLowerCase().trim(),
        pass = password.text,
        name = nick.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(mail))
        throw 'Введи корректный адрес почты.';
      if (register && name.length < 2)
        throw 'Позывной должен содержать хотя бы два символа.';
      if (!(reset && d.cloud) && pass.length < 8)
        throw 'В пароле нужно хотя бы 8 символов.';
      if (register && !accept) throw 'Прими правила игры, чтобы продолжить.';
      if (reset) {
        await d.auth.reset(mail, code.text.trim(), pass);
        if (!mounted) return;
        toast(
          d.cloud
              ? 'Ссылка для восстановления отправлена.'
              : 'Пароль изменён. Теперь можно войти.',
        );
        context.go('/auth/login', extra: AuthDraftArgs(email: mail));
        return;
      }
      if (register) {
        final r = await d.auth.register(mail, pass, name);
        await d.load(r.user);
        if (!mounted) return;
        if (r.recovery != null)
          await message(
            context,
            'Сохрани код восстановления',
            'Аккаунт хранится на этом устройстве. Запиши код отдельно, чтобы сменить забытый пароль. Никому его не сообщай.\n\n${r.recovery}',
          );
      } else {
        await d.load(await d.auth.login(mail, pass));
      }
      if (mounted) context.go(destination(d));
    } on FirebaseAuthException catch (e) {
      error = switch (e.code) {
        'email-already-in-use' => 'Почта уже занята.',
        'network-request-failed' => 'Проверь подключение к сети.',
        'weak-password' => 'Выбери более длинный пароль.',
        _ => 'Проверь данные учётной записи.',
      };
    } catch (e) {
      error = e is String ? e : 'Не удалось открыть аккаунт. Повтори попытку.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String label,
    String hint,
    IconData icon,
    TextEditingController ctrl, {
    bool secret = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        txt(label, 14, white, 500),
        gap(8),
        TextField(
          controller: ctrl,
          enabled: !busy,
          obscureText: secret && hide,
          keyboardType: ctrl == email
              ? TextInputType.emailAddress
              : TextInputType.text,
          maxLength: ctrl == nick
              ? 18
              : ctrl == password
              ? 128
              : 254,
          autocorrect: false,
          enableSuggestions: !secret,
          textInputAction: secret ? TextInputAction.done : TextInputAction.next,
          onSubmitted: secret ? (_) => submit() : null,
          decoration: InputDecoration(
            counterText: '',
            prefixIcon: Icon(icon, size: 21, color: muted),
            hintText: hint,
            suffixIcon: secret
                ? IconButton(
                    tooltip: 'Показать пароль',
                    onPressed: () => setState(() => hide = !hide),
                    icon: Icon(
                      hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 21,
                    ),
                  )
                : null,
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext c) {
    final cloud = deck(c).cloud;
    return Screen([
      Align(
        alignment: Alignment.centerLeft,
        child: IconButton(
          tooltip: 'Назад',
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              switchTo(register || reset ? '/auth/login' : '/onboarding'),
        ),
      ),
      if (reset)
        pic('mail', 185, 152)
      else if (register)
        pic('planet2', 152, 115)
      else ...[
        pic('twins', 350, 110),
        pic('logo', 235, 46),
      ],
      gap(20),
      centerText(
        reset
            ? 'Восстановить доступ'
            : register
            ? 'Новый пилот'
            : 'Вход на станцию',
        27,
        white,
        700,
      ),
      gap(12),
      centerText(
        reset
            ? (cloud
                  ? 'На почту придёт ссылка для смены пароля.'
                  : 'Введи код, полученный при регистрации на этом устройстве.')
            : register
            ? 'Выбери позывной для полётов'
            : cloud
            ? 'Аккаунт Firebase'
            : 'Локальный аккаунт на этом устройстве',
        14,
        muted,
      ),
      gap(30),
      if (register) field('Позывной', 'Вега', Icons.person_outline, nick),
      field(
        'Электронная почта',
        'pilot@example.com',
        Icons.mail_outline,
        email,
      ),
      if (reset && !cloud)
        field('Код восстановления', 'Код из 24 символов', Icons.key, code),
      if (!reset || !cloud)
        field(
          reset ? 'Новый пароль' : 'Пароль',
          'Не менее 8 символов',
          Icons.lock_outline,
          password,
          secret: true,
        ),
      if (register)
        Row(
          children: [
            Checkbox(
              value: accept,
              onChanged: (v) => setState(() => accept = v!),
            ),
            Flexible(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  txt('Я принимаю'),
                  link(
                    'правила игры',
                    () => message(
                      c,
                      'Правила игры',
                      'Не указывай в ответах личные данные и не оскорбляй других игроков. Ответы и статистика хранятся на устройстве. Оценка идей носит игровой характер.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      if (!reset && !register)
        Align(
          alignment: Alignment.centerRight,
          child: link('Забыли пароль?', () => switchTo('/auth/reset')),
        ),
      if (error.isNotEmpty) centerText(error, 14, coral),
      gap(20),
      action(
        busy
            ? 'Подождите…'
            : register
            ? 'Зарегистрироваться'
            : reset
            ? (cloud ? 'Отправить ссылку' : 'Сменить пароль')
            : 'Войти',
        busy ? null : submit,
        icon: Icons.arrow_forward,
      ),
      gap(22),
      if (!reset)
        centerText(
          register ? 'Уже есть аккаунт?' : 'Впервые здесь?',
          14,
          muted,
        ),
      link(
        register
            ? 'Войти'
            : reset
            ? 'Вернуться ко входу'
            : 'Создать аккаунт',
        () => switchTo(register || reset ? '/auth/login' : '/auth/register'),
      ),
    ]);
  }
}
