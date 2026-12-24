part of '../main.dart';

const tierIcons = [
  Icons.grain,
  Icons.hub_outlined,
  Icons.auto_awesome,
  Icons.brightness_3,
  Icons.diamond_outlined,
];
const zoneIcons = [
  Icons.rocket_launch_outlined,
  Icons.cloud_outlined,
  Icons.air,
  Icons.satellite_alt,
  Icons.public,
  Icons.blur_circular,
  Icons.wb_sunny_outlined,
];

Widget bearing(int score, {bool expand = false}) {
  final rank = rankIndex(score);
  return tile(
    ExpansionTile(
      initiallyExpanded: expand,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Icon(tierIcons[rank], color: colors[rank], size: 29),
      title: txt('THE BEARING  ·  $score', 12, muted, 700),
      subtitle: txt(ranks[rank], 17, colors[rank], 700),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 13),
      children: [
        for (int i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(tierIcons[i], size: 18, color: colors[i]),
                gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      txt(ranks[i], 14, colors[i], 600),
                      txt(rankEnglish[i], 12, muted),
                    ],
                  ),
                ),
                txt(
                  i == 4 ? '450+' : '${limits[i]}–${limits[i + 1] - 1}',
                  13,
                  i == rank ? white : muted,
                  600,
                ),
              ],
            ),
          ),
      ],
    ),
    pad: 0,
    stroke: colors[rank].withValues(alpha: .55),
  );
}

class FlightView extends StatelessWidget {
  final FlightTelemetry flight;
  final double time, height;
  final int tier;
  final bool active;
  const FlightView(
    this.flight, {
    this.height = 211,
    this.time = 1,
    this.tier = 0,
    this.active = false,
  });
  @override
  Widget build(BuildContext c) {
    final p = Curves.easeOutCubic.transform(time);
    final alt = flight.previousAltitudeM + flight.deltaM * p;
    final zone = zoneAt(alt.floor());
    final thrust = active && flight.deltaM > 0 ? sin(pi * time) : 0.0;
    final shake = MediaQuery.disableAnimationsOf(c)
        ? 0.0
        : thrust * max(0, tier - 2) * 1.3;
    final progress = zone == 6
        ? 1.0
        : (alt - floors[zone]) / (floors[zone + 1] - floors[zone]);
    final center =
        .655 -
        min(1.0, alt / 500) * .135 -
        thrust * (.07 + .055 * min(1.0, flight.deltaM / 400));
    final camera = alt + thrust * 42;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform.translate(
                  offset: Offset(
                    shake * sin(time * 134),
                    shake * cos(time * 162),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        left: -5,
                        right: -5,
                        top: -5,
                        bottom: -5,
                        child: CustomPaint(
                          painter: FlightSky(camera, alt, time, thrust, zone),
                        ),
                      ),
                      if (zone == 4)
                        Positioned(
                          right: 18,
                          top: height * (.015 + .08 * sin(alt / 220)),
                          child: pic('planet1', 116, height * .58),
                        ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: Plume(center, thrust, time, zone),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: height * (center - .265),
                        height: height * .53,
                        child: pic('rocket', height * .31, height * .53),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  top: 9,
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: fit(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: night.withValues(alpha: .8),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    zoneIcons[zone],
                                    color: zone == 6 ? gold : mint,
                                    size: 16,
                                  ),
                                  gap(6),
                                  txt(
                                    '${zone + 1} · ${zoneNames[zone]}',
                                    12,
                                    white,
                                    600,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      gap(6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: night.withValues(alpha: .82),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: txt('${number(alt.floor())} м', 15, white, 700),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: night.withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 6; i >= 0; i--)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2.5),
                            child: Container(
                              width: zone == i ? 10 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: i > zone
                                    ? muted.withValues(alpha: .48)
                                    : i == zone
                                    ? gold
                                    : mint,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (active && flight.deltaM > 0)
                  Positioned(
                    bottom: 15,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: night.withValues(alpha: .82),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: txt(
                        '+${number((p * flight.deltaM).floor())} м',
                        16,
                        mint,
                        700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        gap(9),
        Row(
          children: [
            Expanded(child: meter(progress, zone == 6 ? gold : mint)),
            gap(10),
            Flexible(
              child: fit(
                txt(
                  zone == 6
                      ? 'Зенит достигнут'
                      : '${zoneNames[zone + 1]} · ${number(floors[zone + 1] - alt.floor())} м',
                  12,
                  muted,
                  500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class FlightSky extends CustomPainter {
  final double camera, alt, t, thrust;
  final int zone;
  FlightSky(this.camera, this.alt, this.t, this.thrust, this.zone);
  static const palette = [
    [0xff111d50, 0xff693b83, 0xffffac6a],
    [0xff205bc8, 0xff57bcf4, 0xffffede0],
    [0xff080d31, 0xff173c96, 0xff67e4ff],
    [0xff080b23, 0xff14205b, 0xff693b9b],
    [0xff080b21, 0xff202156, 0xff5a3259],
    [0xff08091f, 0xff402477, 0xff1d456e],
    [0xff1d497d, 0xff64dbe5, 0xffffd179],
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 360, size.height / 220);
    final paint = Paint()..isAntiAlias = false;
    void box(double x, double y, double w, double h, Color color) {
      canvas.drawRect(
        Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), w, h),
        paint..color = color,
      );
    }

    void line(
      double x,
      double y,
      double xx,
      double yy,
      Color c, [
      double w = 1,
    ]) {
      canvas.drawLine(
        Offset(x, y),
        Offset(xx, yy),
        paint
          ..color = c
          ..strokeWidth = w,
      );
    }

    void glow(double x, double y, double r, Color c) {
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..shader = RadialGradient(colors: [c, c.withAlpha(0)])
              .createShader(Rect.fromCircle(center: Offset(x, y), radius: r)),
      );
    }

    void orb(double x, double y, double r, Color color) {
      for (int i = 0; i < r; i++) {
        final w = sqrt(max(0.0, r * r - pow(i * 2 - r, 2)));
        box(x - w, y - r + 2 * i, w * 2, 2, color);
      }
    }

    void cloud(double x, double y, double s) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(s);
      for (final layer in [0, 1]) {
        final c = layer == 0
            ? const Color(0xffa4bddd)
            : const Color(0xfffff5da);
        final f = layer * 5.0;
        orb(0, 0 - f, 14, c);
        orb(19, -6 - f, 20, c);
        orb(41, 0 - f, 13, c);
        box(-10, 0 - f, 60, 12, c);
      }
      canvas.restore();
    }

    final upper = min(zone + 1, 6);
    final blend = zone == 6
        ? 0.0
        : 1 -
              ((floors[upper] - alt) /
                      min(180, (floors[upper] - floors[zone]) * .30))
                  .clamp(0.0, 1.0);
    final shades = [
      for (int i = 0; i < 3; i++)
        Color.lerp(Color(palette[zone][i]), Color(palette[upper][i]), blend)!,
    ];
    const frame = Rect.fromLTWH(0, 0, 360, 220);
    canvas.drawRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: shades,
        ).createShader(frame),
    );
    final rng = Random(185);
    if (zone != 1) {
      for (int j = 0; j < (zone == 3 ? 55 : 125); j++) {
        final x = rng.nextDouble() * 360,
            y =
                (rng.nextDouble() * 220 + camera * (.009 + .013 * (j % 3))) %
                220;
        final col = j % 4 == 0 ? gold : white;
        box(x, y, j % 4 == 0 ? 2 : 1, 1.5, col.withAlpha(170));
        if (j % 17 == 1) {
          glow(x, y, 9, col.withAlpha(110));
          box(x - 3, y, 7, 1, col);
          box(x, y - 3, 1, 7, col);
        }
      }
    }
    if (zone == 0) {
      final y = 191 + camera * .43;
      glow(219, 160, 100, const Color(0x66ff9844));
      for (int i = 0; i < 36; i++) {
        final h = 8 + rng.nextDouble() * 27;
        box(i * 11.0, y - h, 11, h + 2, const Color(0xff483461));
        box(i * 11.0 + 3, y - h + 2, 3, 3, gold);
      }
      for (final x in [58.0, 291.0]) {
        final h = x < 100 ? 101.0 : 72.0;
        final base = y - h;
        canvas.drawPath(
          Path()
            ..moveTo(x + 10, base)
            ..lineTo(x - 65, base - 100)
            ..lineTo(x - 17, base - 100)
            ..close(),
          Paint()..color = const Color(0x29fff4d1),
        );
        for (int i = 0; i < 6; i++) {
          final a = base + h * i / 6;
          line(x, a, x + 20, a + h / 6, night, 2);
          line(x + 20, a, x, a + h / 6, night, 2);
          box(x, a, 22, 3, night);
        }
        box(x, base, 3, h, night);
        box(x + 20, base, 3, h, night);
        box(x + 10, base - 15, 2, 16, night);
        glow(x + 11, base - 14, 14, coral);
        box(x + 9, base - 16, 4, 4, white);
      }
      box(0, y, 360, 40, night);
      box(112, y - 6, 136, 6, border);
      box(119, y - 6, 122, 2, gold);
      for (int i = 0; i < 9; i++) {
        box(i * 42.0, y + 6, 15, 3, mint);
      }
      for (int i = 0; i < 12; i++) {
        orb(
          180 + (i.isEven ? -1 : 1) * (20 + 5 * i + thrust * 18),
          y - 6 - (i % 3) * 4,
          7 + thrust * 6,
          const Color(0xffffddb9),
        );
      }
      for (int i = 0; i < 3; i++) {
        cloud(i * 136.0, -140 + camera * .28 + i * 7, .85);
      }
    } else if (zone == 1) {
      for (int i = 0; i < 10; i++) {
        cloud(
          (i * 117.0) % 370 - 18,
          (i * 83 + camera * (i.isEven ? .11 : .31)) % 300 - 40,
          i.isEven ? .68 : 1.14,
        );
      }
      for (int i = 0; i < 8; i++) {
        final x = 242.0 + i * 12, y = 65 + (i - 3).abs() * 7 + camera * .026;
        final wing = 3 + 3 * sin(i + 8 * t);
        line(x - 5, y - wing, x, y, night, 1.6);
        line(x, y, x + 5, y - wing, night, 1.6);
      }
    } else if (zone == 2) {
      final y = (camera - 1500) * .062;
      glow(315, 52, 40, const Color(0x88ecfbff));
      for (int i = 0; i < 360; i += 3) {
        final h = 164 + (i - 180) * (i - 180) * .001 + y * .37;
        box(i.toDouble(), h, 3, 58, const Color(0xff2157a0));
        box(i.toDouble(), h, 3, 3, mint);
        box(i.toDouble(), h - 3, 3, 2, white);
      }
      for (final x in [68.0, 275.0]) {
        final cy = x < 100 ? 50 + y : 86 + y * .43;
        line(x - 9, cy, x, cy + 32, white);
        line(x + 9, cy, x, cy + 32, white);
        orb(x, cy, 15, white);
        orb(x + 4, cy - 3, 9, const Color(0xffb3dffa));
        box(x - 5, cy + 29, 10, 9, gold);
        box(x - 2, cy + 31, 4, 3, night);
      }
    } else if (zone == 3) {
      for (int i = 0; i < 360; i += 2) {
        final edge =
            86 + 24 * sin(i * .03 + camera * .002) + 17 * sin(i * .057);
        for (int j = 0; j < 17; j++) {
          box(
            i.toDouble(),
            edge - 4 * j,
            2,
            4,
            Color.lerp(mint, violet, i / 360)!.withAlpha(130 - j * 7),
          );
        }
      }
      for (final x in [71.0, 276.0]) {
        canvas.save();
        canvas.translate(x, 38 + (camera * .064 + x) % 144);
        canvas.rotate(x < 120 ? .42 : -.4);
        box(-35, -2, 70, 4, white);
        for (final a in [-34.0, 14.0]) {
          box(a, -9, 20, 18, blue);
          for (int i = 0; i < 3; i++)
            box(a + 2 + i * 6, -8, 4, 16, const Color(0xff394f98));
        }
        box(-9, -11, 18, 22, gold);
        box(-6, -7, 12, 11, night);
        box(-2, -15, 4, 4, coral);
        canvas.restore();
      }
    } else if (zone == 4) {
      glow(74, 99, 50, violet.withAlpha(120));
      orb(72, 100, 29, const Color(0xff665bb6));
      orb(64, 94, 23, const Color(0xffaea7f9));
      for (int i = 0; i < 48; i++) {
        final x = rng.nextDouble() * 360;
        final y =
            116 +
            x * .14 +
            22 * sin(x / 70) +
            rng.nextDouble() * 30 +
            (camera - 5000) * .012;
        final r = rng.nextDouble() * 4 + 2;
        orb(x, y, r, border);
        box(x - 2, y - 2, r, 2, muted);
      }
      for (int i = 0; i < 3; i++) {
        final x = (camera * .24 + i * 89) % 360, y = 136 + i * 26.0;
        box(x - 19, y, 19, 1, mint);
        box(x, y - 2, 7, 5, white);
        box(x - 5, y - 1, 5, 3, gold);
      }
    } else if (zone == 5) {
      glow(83, 123, 122, const Color(0x99b15eee));
      glow(277, 134, 91, const Color(0x7755ccee));
      for (final cx in [78.0, 282.0]) {
        final cy = 60 + (cx + camera * .014) % 99;
        for (int i = 0; i < 460; i++) {
          final radius = rng.nextDouble() * 66,
              angle =
                  radius * .13 +
                  (i % 3) * 2 * pi / 3 +
                  rng.nextDouble() * .36 +
                  camera * .00065;
          final x = cos(angle) * radius, y = sin(angle) * radius;
          box(
            cx + x,
            cy + y * .5 - x * .28,
            2,
            2,
            (i.isEven ? white : mint).withAlpha(125),
          );
        }
        glow(cx, cy, 17, white);
        box(cx - 19, cy, 38, 1, white);
        box(cx, cy - 10, 1, 20, white);
      }
      for (int i = 0; i < 32; i++) {
        final x = rng.nextDouble() * 360,
            y = (rng.nextDouble() * 220 + camera * .24) % 220;
        line(x, y, x, y + 7 + thrust * 23, const Color(0x886fe5ff));
      }
    } else {
      glow(180, 104, 144, const Color(0xeefff4ac));
      for (int i = 0; i < 20; i++) {
        final a = i * pi / 10;
        line(
          180 + cos(a) * 53,
          104 + sin(a) * 53,
          180 + cos(a) * 190,
          104 + sin(a) * 190,
          const Color(0x44ffffff),
          3,
        );
      }
      for (final x in [74.0, 281.0]) {
        final y = 142 + 8 * sin(t * pi + x);
        box(x - 31, y, 62, 6, gold);
        for (int j = -2; j <= 2; j++) {
          box(x + j * 12 - 3, y - 35, 6, 35, white);
          box(x + j * 12 - 3, y - 6, 6, 6, gold);
        }
        for (int j = 0; j < 7; j++)
          box(
            x - 35 + j * 5,
            y - 34 - j * 3,
            70 - j * 10,
            4,
            j == 0 ? gold : white,
          );
        cloud(x - 24, y + 14, 1.22);
      }
      for (int j = 0; j < 4; j++) {
        final u = (t * 1.8 + j * .23) % 1;
        final x = 53 + j * 85.0, y = 52 + 29 * (j % 2);
        for (int i = 0; i < 22; i++) {
          final a = 2 * pi * i / 22;
          box(
            x + u * 41 * cos(a),
            y + u * 41 * sin(a) + 11 * u * u,
            3,
            3,
            [gold, mint, white, coral][j].withValues(alpha: 1 - u),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(FlightSky old) =>
      old.camera != camera || old.t != t || old.zone != zone;
}

class Plume extends CustomPainter {
  final double center, power, time;
  final int zone;
  Plume(this.center, this.power, this.time, this.zone);
  @override
  void paint(Canvas canvas, Size size) {
    if (power <= 0) return;
    final rng = Random(28);
    final p = Paint();
    for (int i = 0; i < 68; i++) {
      final v = (rng.nextDouble() + time * 3.7) % 1;
      final x =
          size.width * .5 +
          (i.isEven ? -1 : 1) * size.height * .039 +
          (rng.nextDouble() - .5) * v * 43;
      final y = size.height * (center + .17) + v * (26 + power * 54);
      p.color = [
        gold,
        coral,
        white,
        mint,
      ][i % 4].withValues(alpha: (1 - v) * power);
      canvas.drawRect(
        Rect.fromLTWH(x, y, 2 + rng.nextDouble() * 3, 3 + rng.nextDouble() * 5),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(Plume old) => old.time != time || old.power != power;
}
