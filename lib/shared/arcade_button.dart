part of '../main.dart';

VoidCallback? withClick(BuildContext context, VoidCallback? tap) => tap == null
    ? null
    : () {
        deck(context).audio.play(Cue.select);
        tap();
      };

Widget action(
  String label,
  VoidCallback? tap, {
  IconData? icon,
  bool secondary = false,
  bool sound = true,
}) => _ArcadeButton(label, tap, icon, secondary, sound);

class _ArcadeButton extends StatelessWidget {
  final String label;
  final VoidCallback? tap;
  final IconData? icon;
  final bool secondary, sound;
  const _ArcadeButton(
    this.label,
    this.tap,
    this.icon,
    this.secondary,
    this.sound,
  );

  @override
  Widget build(BuildContext context) {
    final disabled = tap == null;
    final ink = disabled
        ? muted
        : secondary
        ? white
        : night;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        clipBehavior: Clip.none,
        onPressed: sound ? withClick(context, tap) : tap,
        style: FilledButton.styleFrom(
          backgroundBuilder: (c, values, child) {
            final down = values.contains(WidgetState.pressed);
            return TweenAnimationBuilder<double>(
              duration: Duration(
                milliseconds: MediaQuery.disableAnimationsOf(c)
                    ? 0
                    : down
                    ? 45
                    : 110,
              ),
              curve: Curves.easeOut,
              tween: Tween(end: down ? 4 : 0),
              builder: (c, shift, child) => CustomPaint(
                painter: _Bezel(
                  secondary,
                  disabled,
                  shift,
                  values.contains(WidgetState.focused),
                ),
                child: Transform.translate(
                  offset: Offset(0, shift),
                  child: child,
                ),
              ),
              child: child,
            );
          },
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: ink,
          minimumSize: const Size(0, 56),
          enableFeedback: false,
          shape: const BeveledRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(9)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 7, 16, 12),
        ),
        child: Row(
          children: [
            if (icon != null) const SizedBox(width: 30),
            Expanded(child: fit(txt(label, 17, ink, 700))),
            if (icon != null)
              SizedBox(
                width: 30,
                child: Icon(
                  icon,
                  size: 22,
                  color: secondary && !disabled ? mint : ink,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Draw the underside independently so the face moves without shifting the layout.
class _Bezel extends CustomPainter {
  const _Bezel(this.secondary, this.disabled, this.shift, this.focus);
  final bool secondary, disabled, focus;
  final double shift;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()..isAntiAlias = false;
    void plate(double inset, double y, double bottom, Color color) {
      final x = inset, r = w - inset;
      final shape = Path()
        ..moveTo(x + 8, y)
        ..lineTo(r - 8, y)
        ..lineTo(r - 8, y + 4)
        ..lineTo(r - 4, y + 4)
        ..lineTo(r - 4, y + 8)
        ..lineTo(r, y + 8)
        ..lineTo(r, bottom - 8)
        ..lineTo(r - 4, bottom - 8)
        ..lineTo(r - 4, bottom - 4)
        ..lineTo(r - 8, bottom - 4)
        ..lineTo(r - 8, bottom)
        ..lineTo(x + 8, bottom)
        ..lineTo(x + 8, bottom - 4)
        ..lineTo(x + 4, bottom - 4)
        ..lineTo(x + 4, bottom - 8)
        ..lineTo(x, bottom - 8)
        ..lineTo(x, y + 8)
        ..lineTo(x + 4, y + 8)
        ..lineTo(x + 4, y + 4)
        ..lineTo(x + 8, y + 4)
        ..close();
      canvas.drawPath(shape, paint..color = color);
    }

    final dark = disabled || secondary;
    final edge = disabled
        ? border
        : secondary
        ? const Color(0xff9582e2)
        : const Color(0xffbafffa);
    plate(0, 5, h, dark ? const Color(0xff423675) : const Color(0xff168b9e));
    plate(0, shift, h - 5 + shift, focus ? gold : edge);
    plate(
      2,
      shift + 2,
      h - 7 + shift,
      disabled
          ? panel
          : secondary
          ? const Color(0xff29294f)
          : const Color(0xff59e5d9),
    );
    if (disabled) return;
    canvas.drawRect(
      Rect.fromLTWH(10, shift + 2, w - 20, 3),
      paint
        ..color = secondary ? const Color(0xff484575) : const Color(0xff8affec),
    );
    canvas.drawRect(
      Rect.fromLTWH(10, h - 10 + shift, w - 20, 3),
      paint
        ..color = secondary ? const Color(0xff1c1b39) : const Color(0xff37c9c6),
    );
    canvas.drawRect(
      Rect.fromLTWH(12, shift + 6, 14, 3),
      paint..color = secondary ? violet : white,
    );
    canvas.drawRect(Rect.fromLTWH(29, shift + 6, 3, 3), paint);
  }

  @override
  bool shouldRepaint(_Bezel old) =>
      old.shift != shift ||
      old.focus != focus ||
      old.disabled != disabled ||
      old.secondary != secondary;
}
