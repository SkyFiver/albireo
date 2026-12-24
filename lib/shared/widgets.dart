part of '../main.dart';

const night = Color(0xff080f21),
    panel = Color(0xff111f3b),
    border = Color(0xff304268),
    white = Color(0xfff4f7ff),
    muted = Color(0xffadbdDC),
    mint = Color(0xff71f5e8),
    coral = Color(0xffff878d),
    gold = Color(0xffffc773),
    violet = Color(0xffc39bff),
    blue = Color(0xff80c6ff);
const colors = [muted, mint, coral, violet, gold], rarities = ranks;
const side = EdgeInsets.symmetric(horizontal: 20);
TextStyle style([double size = 15, Color color = white, int weight = 400]) =>
    TextStyle(
      color: color,
      fontSize: size,
      fontWeight: FontWeight.values[weight ~/ 100 - 1],
      height: 1.28,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
Widget txt(
  String s, [
  double size = 15,
  Color color = white,
  int weight = 400,
]) => Text(s, style: style(size, color, weight));
Widget centerText(
  String s, [
  double size = 15,
  Color color = white,
  int weight = 400,
]) => Text(s, style: style(size, color, weight), textAlign: TextAlign.center);
Widget gap(double h) => SizedBox(height: h, width: h);
Widget pic(String id, double w, [double? h]) => Image.asset(
  'assets/$id.png',
  width: w,
  height: h,
  fit: BoxFit.contain,
  filterQuality: FilterQuality.medium,
  excludeFromSemantics: true,
);
Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
OutlineInputBorder edge(Color c) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(14),
  borderSide: BorderSide(color: c),
);

class Lines extends CustomPainter {
  const Lines();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = const Color(0x10000000);
    for (double y = 1; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
  }

  @override
  bool shouldRepaint(Lines oldDelegate) => false;
}

Widget tile(
  Widget child, {
  VoidCallback? tap,
  Color fill = panel,
  Color stroke = border,
  double pad = 16,
  Gradient? gradient,
}) => Builder(
  builder: (c) => Material(
    color: Colors.transparent,
    child: Ink(
      decoration: BoxDecoration(
        color: fill,
        gradient: gradient,
        border: Border.all(color: stroke),
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: withClick(c, tap),
        enableFeedback: false,
        borderRadius: BorderRadius.circular(16),
        child: Padding(padding: EdgeInsets.all(pad), child: child),
      ),
    ),
  ),
);
Widget link(String label, VoidCallback? tap, [Color color = mint]) => Builder(
  builder: (c) => TextButton(
    onPressed: withClick(c, tap),
    child: txt(label, 15, color, 500),
  ),
);
Widget heading(String title, [Widget? right]) => Row(
  children: [
    Expanded(child: txt(title, 18, white, 700)),
    ?right,
  ],
);
Widget top(BuildContext c, String title, {Widget? left, Widget? right}) =>
    SizedBox(
      height: 56,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child:
                left ??
                IconButton(
                  tooltip: 'Назад',
                  onPressed: () => back(c),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
          ),
          Expanded(child: fit(txt(title, 19, white, 700))),
          SizedBox(width: 44, child: right),
        ],
      ),
    );
Widget info(IconData icon, Color color, String title, String sub) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 11),
  child: Row(
    children: [
      Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: color),
      ),
      gap(14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [txt(title, 16, white, 700), gap(4), txt(sub, 14, muted)],
        ),
      ),
    ],
  ),
);
Widget stat(String value, String label, [Color color = mint]) => Expanded(
  child: Column(
    children: [
      fit(txt(value, 22, color, 700)),
      gap(4),
      centerText(label, 13, muted),
    ],
  ),
);
Widget rowLink(
  IconData icon,
  String label,
  VoidCallback tap, {
  String? sub,
  Color color = mint,
  Widget? trailing,
}) => Builder(
  builder: (c) => ListTile(
    onTap: withClick(c, tap),
    enableFeedback: false,
    leading: Icon(icon, color: color, size: 21),
    title: txt(label, 15, white, 500),
    subtitle: sub == null ? null : txt(sub, 13, muted),
    trailing: trailing ?? const Icon(Icons.chevron_right, color: muted),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
  ),
);
Widget meter(double v, [Color col = mint]) => ClipRRect(
  borderRadius: BorderRadius.circular(6),
  child: LinearProgressIndicator(
    value: v.clamp(0, 1),
    backgroundColor: border,
    color: col,
    minHeight: 6,
  ),
);
Widget steps(int step) => Row(
  children: [
    for (int i = 0; i < 7; i++)
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.8),
          child: meter(i < step ? 1 : 0),
        ),
      ),
  ],
);
Widget choices(List<String> labels, int selected, ValueChanged<int> choose) =>
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (int i = 0; i < labels.length; i++)
          ChoiceChip(
            showCheckmark: false,
            selected: i == selected,
            onSelected: (_) => choose(i),
            backgroundColor: panel,
            selectedColor: mint.withValues(alpha: .16),
            side: BorderSide(color: i == selected ? mint : border),
            shape: const StadiumBorder(),
            label: txt(labels[i], 13, i == selected ? mint : muted, 500),
          ),
      ],
    );
Future<void> message(BuildContext c, String title, String text) =>
    showDialog<void>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: txt(title, 20, white, 700),
        content: SingleChildScrollView(
          child: SelectableText(text, style: style()),
        ),
        actions: [link('Понятно', () => Navigator.pop(ctx))],
      ),
    );
Future<String?> ask(
  BuildContext c,
  String title, {
  String initial = '',
  String hint = 'Позывной',
}) async {
  var value = initial;
  return showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: txt(title, 19, white, 700),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        maxLength: 18,
        decoration: InputDecoration(hintText: hint),
        onChanged: (v) => value = v,
      ),
      actions: [
        link('Отмена', () => Navigator.pop(ctx), muted),
        link('Готово', () {
          if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
        }),
      ],
    ),
  );
}

Widget bottom(BuildContext c, int active) => ColoredBox(
  color: const Color(0xff0c172f),
  child: SafeArea(
    top: false,
    child: Row(
      children: [
        for (int i = 0; i < 5; i++)
          Expanded(
            child: InkWell(
              enableFeedback: false,
              onTap: withClick(
                c,
                () => c.go(
                  ['/home', '/archive', '/menu', '/friends', '/profile'][i],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 3,
                    color: i == active ? mint : Colors.transparent,
                  ),
                  gap(12),
                  Icon(
                    [
                      Icons.home_outlined,
                      Icons.inventory_2_outlined,
                      Icons.menu_rounded,
                      Icons.people_outline,
                      Icons.person_outline,
                    ][i],
                    color: i == active ? mint : muted,
                  ),
                  gap(5),
                  fit(
                    txt(
                      ['Станция', 'Архив', 'Меню', 'Друзья', 'Профиль'][i],
                      12,
                      i == active ? mint : muted,
                      500,
                    ),
                  ),
                  gap(12),
                ],
              ),
            ),
          ),
      ],
    ),
  ),
);

class Screen extends StatelessWidget {
  final List<Widget> items;
  final int? nav;
  final String? scene;
  final ScrollController? controller;
  const Screen(this.items, {this.nav, this.scene, this.controller});
  @override
  Widget build(BuildContext c) => Scaffold(
    bottomNavigationBar: nav == null ? null : bottom(c, nav!),
    body: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/space.png',
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
        SafeArea(
          bottom: nav == null,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.only(bottom: 28),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Stack(
                  children: [
                    if (scene != null)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: scene == 'orbit' ? 390 : 421,
                        child: Image.asset(
                          'assets/$scene.png',
                          fit: BoxFit.fill,
                        ),
                      ),
                    Padding(
                      padding: side,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [gap(6), ...items],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class FloatingRocket extends StatefulWidget {
  final double height;
  final double angle;
  const FloatingRocket(this.height, {this.angle = 0});
  @override
  State<FloatingRocket> createState() => _FloatingRocketState();
}

class _FloatingRocketState extends State<FloatingRocket>
    with SingleTickerProviderStateMixin {
  late final anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat(reverse: true);
  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
    animation: anim,
    child: Transform.rotate(
      angle: widget.angle,
      child: pic('rocket', widget.height * .58, widget.height),
    ),
    builder: (_, child) => Transform.translate(
      offset: Offset(0, 5 * cos(pi * anim.value)),
      child: child,
    ),
  );
}
