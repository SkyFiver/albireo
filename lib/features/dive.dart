part of '../main.dart';

class AnswerHints extends StatelessWidget {
  final List<String> options;
  final ValueChanged<String> choose;
  final VoidCallback close;
  final bool english;
  const AnswerHints(
    this.options, {
    required this.choose,
    required this.close,
    required this.english,
  });
  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    return TextFieldTapRegion(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: tile(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.manage_search_rounded,
                    color: mint,
                    size: 21,
                  ),
                  gap(7),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: txt(
                        english
                            ? 'Did you mean…'
                            : 'Возможно, вы имели в виду…',
                        13,
                        muted,
                        500,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: english ? 'Dismiss' : 'Скрыть подсказки',
                    onPressed: close,
                    icon: const Icon(Icons.close, size: 18, color: muted),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 34,
                    ),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              for (final option in options)
                TextButton(
                  onPressed: () => choose(option),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    minimumSize: const Size(0, 43),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: txt(option, 16, mint, 600)),
                      gap(6),
                      const Icon(
                        Icons.north_west_rounded,
                        size: 18,
                        color: mint,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          pad: 7,
          stroke: mint.withValues(alpha: .45),
          fill: const Color(0xff112b42),
        ),
      ),
    );
  }
}

class DiveGameplayScreen extends StatefulWidget {
  final DiveLaunchConfig config;
  const DiveGameplayScreen(this.config, {super.key});
  @override
  State<DiveGameplayScreen> createState() => _GameState();
}

class _GameState extends State<DiveGameplayScreen>
    with SingleTickerProviderStateMixin {
  late DiveSessionState run = DiveSessionState(widget.config);
  late final promptsList = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(promptProvider).select(widget.config);
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  PullEvaluationResult? pending;
  final input = TextEditingController();
  final scroll = ScrollController();
  final fieldFocus = FocusNode();
  final hintsKey = GlobalKey();
  List<String> suggestions = const [];

  void inputChanged(String value) {
    final choices = promptsList[run.currentIndex].suggest(
      value,
      english: run.config.english,
    );
    setState(() => suggestions = choices);
    if (choices.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = hintsKey.currentContext;
      if (mounted && target != null && !busy && suggestions.isNotEmpty) {
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void acceptHint(String value) {
    if (busy || paused) return;
    deck(context).audio.play(Cue.select);
    input.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() => suggestions = const []);
    fieldFocus.requestFocus();
  }

  Timer? timer;
  late int left = widget.config.timePerPromptSec;
  bool busy = false, paused = false;
  late DateTime until;
  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    fieldFocus.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void start() {
    until = DateTime.now().add(Duration(seconds: left));
    timer?.cancel();
    timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final remaining = max(
        0,
        (until.difference(DateTime.now()).inMilliseconds / 1000).ceil(),
      );
      if (remaining != left) setState(() => left = remaining);
      if (remaining == 0) submit(timeout: true);
    });
  }

  Future<void> pause() async {
    if (busy || paused) return;
    paused = true;
    timer?.cancel();
    FocusScope.of(context).unfocus();
    final quit = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: txt('Пауза', 21, white, 700),
        content: txt(
          'Если покинуть полёт, ответы этого захода не сохранятся.',
          15,
          muted,
        ),
        actions: [
          link('На орбиту', () => Navigator.pop(c, true), coral),
          link('Продолжить', () => Navigator.pop(c, false)),
        ],
      ),
    );
    if (!mounted) return;
    if (quit == true) {
      context.go('/home');
      return;
    }
    paused = false;
    start();
  }

  Future<void> submit({bool skip = false, bool timeout = false}) async {
    if (busy || paused) return;
    if (!timeout && !skip && input.text.trim().isEmpty) {
      toast('Напиши ответ или пропусти вопрос.');
      return;
    }
    timer?.cancel();
    FocusScope.of(context).unfocus();
    final d = deck(context);
    final result = const LocalEvaluator().evaluate(
      run,
      promptsList[run.currentIndex],
      skip ? '' : input.text,
      history: d.log,
    );
    setState(() {
      busy = true;
      pending = result;
      suggestions = const [];
    });
    d.audio.play(result.depthDeltaMeters > 0 ? Cue.launch : Cue.miss);
    if (scroll.hasClients) scroll.jumpTo(0);
    controller.duration = Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context)
          ? 260
          : result.depthDeltaMeters == 0
          ? 500
          : 1550 + result.rarityTier * 175,
    );
    try {
      await controller.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    if (result.depthDeltaMeters > 0 &&
        (result.rarityTier >= 3 || result.telemetry.unlockedNewZone)) {
      d.audio.play(Cue.reward);
    }
    final updated = run.append(result);
    if (result.isFinalPrompt) {
      final report = DiveSummaryArgs.finish(updated);
      try {
        await d.save(report);
      } catch (_) {
        toast('Не удалось записать полёт в архив.');
      }
      if (!mounted) return;
      await context.push<bool>('/dive/pull', extra: result);
      if (mounted) context.go('/dive/summary', extra: report);
      return;
    }
    final more = await context.push<bool>('/dive/pull', extra: result);
    if (!mounted) return;
    if (more == false) {
      context.go('/home');
      return;
    }
    input.clear();
    setState(() {
      run = updated;
      pending = null;
      left = run.config.timePerPromptSec;
      busy = false;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    start();
  }

  @override
  Widget build(BuildContext c) {
    final i = run.currentIndex;
    final small =
        MediaQuery.viewInsetsOf(c).bottom > 0 ||
        MediaQuery.sizeOf(c).height < 730;
    final party = run.config.players;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) pause();
      },
      child: Screen([
        top(
          c,
          run.config.title,
          left: IconButton(
            onPressed: pause,
            tooltip: 'Прервать',
            icon: const Icon(Icons.close),
          ),
          right: IconButton(
            onPressed: pause,
            tooltip: 'Пауза',
            icon: const Icon(Icons.pause),
          ),
        ),
        gap(12),
        steps(i + 1),
        gap(13),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            txt('ВОПРОС ${i + 1} / 7', 14, muted, 600),
            txt('${number(run.score)} ОЧКОВ', 14, gold, 700),
          ],
        ),
        if (party.isNotEmpty) ...[
          gap(12),
          centerText(
            'Ход пилота · ${party[i % party.length]}',
            16,
            violet,
            600,
          ),
        ],
        gap(13),
        if (MediaQuery.viewInsetsOf(c).bottom == 0 || busy)
          AnimatedBuilder(
            animation: controller,
            builder: (_, _) => FlightView(
              pending?.telemetry ??
                  FlightTelemetry(run.depthMeters, run.depthMeters),
              tier: pending?.rarityTier ?? 0,
              active: busy,
              time: busy ? controller.value : 1,
              height: small && !busy ? 153 : 218,
            ),
          )
        else
          centerText(
            '${zoneNames[zoneAt(run.depthMeters)]} · ${number(run.depthMeters)} м',
            14,
            mint,
            600,
          ),
        gap(12),
        if (busy) ...[
          gap(15),
          centerText(
            pending!.pointsDelta == 0
                ? 'Нет сигнала'
                : ranks[pending!.rarity.index],
            23,
            colors[pending!.rarity.index],
            700,
          ),
          gap(12),
          centerText(
            pending!.answerText.isEmpty
                ? 'Пропуск'
                : '«${pending!.answerText}»',
            18,
            white,
            500,
          ),
          gap(10),
          centerText(
            '+${pending!.pointsDelta} очков   ·   +${number(pending!.depthDeltaMeters)} м',
            16,
            mint,
            700,
          ),
        ] else ...[
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: small ? 50 : 75),
            child: Center(
              child: centerText(
                promptsList[i].display(run.config.english),
                small ? 19 : 21,
                white,
                700,
              ),
            ),
          ),
          gap(small ? 7 : 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.timer_outlined,
                color: left <= 5 ? coral : gold,
                size: 22,
              ),
              gap(8),
              txt(
                '0:${left.toString().padLeft(2, '0')}',
                21,
                left <= 5 ? coral : gold,
                700,
              ),
            ],
          ),
          gap(10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 80),
            child: meter(
              left / run.config.timePerPromptSec,
              left <= 5 ? coral : gold,
            ),
          ),
          gap(small ? 11 : 17),
          TextField(
            controller: input,
            focusNode: fieldFocus,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: inputChanged,
            style: style(18),
            maxLength: 80,
            minLines: 1,
            maxLines: 3,
            scrollPadding: const EdgeInsets.only(bottom: 130),
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              hintText: run.config.english ? 'Your answer' : 'Твой ответ',
              enabledBorder: edge(mint),
            ),
          ),
          if (suggestions.isNotEmpty)
            KeyedSubtree(
              key: hintsKey,
              child: AnswerHints(
                suggestions,
                choose: acceptHint,
                close: () => setState(() => suggestions = const []),
                english: run.config.english,
              ),
            ),
          gap(12),
          action(
            'Запустить ракету',
            () => submit(),
            sound: false,
            icon: Icons.north,
          ),
          gap(6),
          link('Пропустить вопрос', () => submit(skip: true), muted),
        ],
      ], controller: scroll),
    );
  }
}

class PullResultScreen extends StatelessWidget {
  final PullEvaluationResult result;
  const PullResultScreen(this.result);
  @override
  Widget build(BuildContext c) {
    final r = result, idx = result.rarity.index;
    final color = colors[idx];
    return Screen([
      top(
        c,
        'Результат ответа',
        left: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => c.pop(r.isFinalPrompt),
        ),
      ),
      gap(12),
      steps(r.promptIndex + 1),
      gap(20),
      centerText('ВОПРОС ${r.promptIndex + 1} / 7', 14, muted, 600),
      gap(14),
      FlightView(r.telemetry, height: 176),
      if (r.telemetry.unlockedNewZone) ...[
        gap(13),
        centerText(
          'Новая локация · ${zoneNames[r.telemetry.reachedZoneId]}',
          15,
          gold,
          700,
        ),
      ],
      gap(16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(tierIcons[idx], size: 18, color: color),
          gap(8),
          Flexible(
            child: fit(
              txt('THE BEARING · ${rankEnglish[idx]}', 13, color, 600),
            ),
          ),
        ],
      ),
      gap(4),
      centerText(
        r.pointsDelta == 0 ? 'Нет сигнала' : rarities[idx],
        31,
        color,
        700,
      ),
      gap(16),
      centerText(
        r.answerText.isEmpty ? 'Вопрос пропущен' : '«${r.answerText}»',
        20,
        white,
        600,
      ),
      gap(22),
      centerText(r.flavorText, 16, muted),
      gap(17),
      if (r.streak > 1) ...[
        centerText(
          'Серия ×${r.streak}   ·   бонус +${number((r.streak - 1) * 500)} м',
          14,
          gold,
          700,
        ),
        gap(12),
      ],
      tile(
        Row(
          children: [
            stat('+${r.pointsDelta}', 'Очки', gold),
            stat('+${number(r.depthDeltaMeters)} м', 'Высота'),
          ],
        ),
      ),
      gap(20),
      action(
        r.isFinalPrompt ? 'Итоги полёта' : 'Лететь дальше',
        () => c.pop(true),
        icon: r.isFinalPrompt ? Icons.flag_outlined : Icons.north,
      ),
      if (!r.isFinalPrompt) link('На орбиту', () => c.pop(false), muted),
    ]);
  }
}

class DiveSummaryScreen extends StatelessWidget {
  final DiveSummaryArgs result;
  const DiveSummaryScreen(this.result);
  @override
  Widget build(BuildContext c) {
    final r = result;
    final scores = <String, int>{};
    for (final e in r.entries) {
      if (e.player.isNotEmpty)
        scores[e.player] = (scores[e.player] ?? 0) + e.pointsDelta;
    }
    return Screen([
      top(
        c,
        r.isReadOnly ? 'Запись из архива' : 'Итоги полёта',
        left: IconButton(
          onPressed: () => r.isReadOnly ? back(c) : c.go('/home'),
          icon: Icon(r.isReadOnly ? Icons.arrow_back : Icons.close),
        ),
        right: IconButton(
          tooltip: 'Скопировать результат',
          icon: const Icon(Icons.copy_rounded),
          onPressed: () {
            Clipboard.setData(
              ClipboardData(
                text:
                    'Альбирео · ${r.title} · ${r.maxDepthMeters} м · ${r.totalScore} очков',
              ),
            );
            toast('Итог скопирован');
          },
        ),
      ),
      gap(10),
      centerText('${r.title}  /  ${dateLabel(r.date)}', 14, muted, 500),
      gap(9),
      centerText('${number(r.maxDepthMeters)} м', 38, mint, 700),
      centerText('${number(r.totalScore)} очков', 17, white, 500),
      gap(9),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(tierIcons[r.rankBadge], color: colors[r.rankBadge], size: 18),
          gap(6),
          Flexible(
            child: fit(
              txt(
                '${r.rankTitle} · ${r.bearingScore}',
                15,
                colors[r.rankBadge],
                600,
              ),
            ),
          ),
        ],
      ),
      gap(18),
      tile(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            txt('Выше ${r.percentile}% · оценка по модели', 15, white, 600),
            gap(7),
            SizedBox(
              height: 87,
              width: double.infinity,
              child: CustomPaint(painter: Distribution(r.maxDepthMeters)),
            ),
          ],
        ),
      ),
      if (scores.isNotEmpty) ...[
        gap(18),
        heading('Командный зачёт'),
        for (final e in scores.entries)
          txt('${e.key} · ${e.value} очков', 14, violet),
      ],
      gap(18),
      heading('Маршрут полёта'),
      gap(12),
      tile(
        Column(
          children: [
            for (final zone in r.routeZones)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Icon(
                      zoneIcons[zone],
                      color: zone == r.highestZoneReached ? gold : mint,
                      size: 19,
                    ),
                    gap(11),
                    Expanded(child: txt(zoneNames[zone], 14, white, 600)),
                    txt(
                      zone == 0
                          ? 'Старт'
                          : 'Ответ №${r.telemetry.indexWhere((m) => m.reachedZoneId >= zone) + 1}',
                      13,
                      muted,
                    ),
                  ],
                ),
              ),
            gap(8),
            meter(r.altitudeM / 12000, gold),
            gap(6),
            centerText(
              r.highestZoneReached == 6
                  ? 'Зенит достигнут!'
                  : 'До Зенита ${number(12000 - r.altitudeM)} м',
              13,
              gold,
            ),
          ],
        ),
      ),
      gap(18),
      heading('Журнал полёта', txt('7 вопросов', 14, mint)),
      gap(12),
      tile(
        Column(
          children: [
            for (final e in r.entries)
              InkWell(
                onTap: () => message(
                  c,
                  rarities[e.rarity.index],
                  '${e.promptText}\n\n${e.answerText.isEmpty ? 'Пропуск' : e.answerText}\n\n+${e.pointsDelta} очков  ·  +${e.depthDeltaMeters} м\n${e.flavorText}',
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 8,
                  ),
                  child: Row(
                    children: [
                      txt('0${e.promptIndex + 1}', 13, muted),
                      gap(9),
                      Icon(
                        tierIcons[e.rarity.index],
                        size: 16,
                        color: colors[e.rarity.index],
                      ),
                      gap(9),
                      Expanded(
                        child: Text(
                          e.answerText.isEmpty ? 'Пропуск' : e.answerText,
                          overflow: TextOverflow.ellipsis,
                          style: style(14, white, 500),
                        ),
                      ),
                      gap(7),
                      txt('+${e.pointsDelta}', 14, colors[e.rarity.index], 600),
                    ],
                  ),
                ),
              ),
          ],
        ),
        pad: 7,
      ),
      gap(18),
      bearing(r.bearingScore, expand: true),
      gap(7),
      centerText('Ранг полёта по среднему баллу семи ответов', 13, muted),
      gap(24),
      action(
        r.isReadOnly ? 'Назад' : 'На орбиту',
        () => r.isReadOnly ? back(c) : c.go('/home'),
        icon: Icons.home_outlined,
      ),
    ]);
  }
}

class Distribution extends CustomPainter {
  final int depth;
  Distribution(this.depth);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double y(double t) => h - 4 - (h - 26) * t * 4.99 * exp(-4.99 * t * t);
    final p = Path()..moveTo(0, h - 4);
    for (int i = 1; i <= 120; i++) {
      p.lineTo(i * w / 120, y(i / 120));
    }
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = mint,
    );
    p.lineTo(w, h);
    p.lineTo(0, h);
    p.close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x7771f5e8), Color(0x0071f5e8)],
        ).createShader(Offset.zero & size),
    );
    final x = (depth / 12500).clamp(.05, .95) * w;
    canvas.drawLine(Offset(x, 19), Offset(x, h), Paint()..color = gold);
    canvas.drawCircle(Offset(x, y(x / w)), 5, Paint()..color = gold);
    final label = TextPainter(
      text: TextSpan(
        text: 'ВЫ',
        style: style(12, gold, 700).copyWith(fontFamily: 'Roboto'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(x - label.width / 2, 0));
    label.dispose();
  }

  @override
  bool shouldRepaint(Distribution oldDelegate) => oldDelegate.depth != depth;
}
