import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'ball.dart';
import 'feel.dart';
import 'icons.dart';
import 'spring.dart';

/// Anything you can press. It gives way under the finger and springs back.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    this.onTap,
    this.onHold,
    this.label,
    this.holds = false,
    this.hint,
    this.picked,
    this.give = .04,
    this.wash,
  });

  final Widget child;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onHold;

  /// What a screen reader says instead of the content.
  final String? label;

  /// Whether there are buttons inside it that a screen reader has to find on their own.
  final bool holds;
  final String? hint;
  final bool? picked;

  /// How much smaller it gets while pressed.
  final double give;

  /// Shows a quiet surface with these corners while pressed.
  final double? wash;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _down = SpringValue(this, 0, spring: Springs.snap);

  void _up() => _down.to(0, spring: Springs.pop);

  @override
  void dispose() {
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null || widget.onHold != null;
    return Semantics(
      container: true,
      button: on,
      enabled: on ? true : null,
      selected: widget.picked,
      label: widget.label,
      hint: widget.hint,
      onTap: widget.onTap,
      excludeSemantics: widget.label != null && !widget.holds,
      explicitChildNodes: widget.holds,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: on ? (_) => _down.to(1) : null,
        onTapUp: on ? (_) => _up() : null,
        onTapCancel: on ? _up : null,
        onTap: widget.onTap,
        onLongPressStart: widget.onHold == null ? null : (d) => widget.onHold!(d.globalPosition),
        child: ValueListenableBuilder(
          valueListenable: _down,
          child: widget.child,
          builder: (context, v, child) {
            final scaled = Transform.scale(scale: 1 - widget.give * v, child: child);
            if (widget.wash == null) return scaled;
            final wash = context.c.wash;
            return DecoratedBox(
              decoration: ShapeDecoration(
                color: wash.withValues(alpha: v.clamp(0, 1)),
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(widget.wash!)),
              ),
              child: scaled,
            );
          },
        ),
      ),
    );
  }
}

ShapeBorder smooth(double radius, [BorderSide side = BorderSide.none]) =>
    RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius), side: side);

enum BtnKind { solid, soft, cloth, red }

/// A button with words on it.
class Btn extends StatelessWidget {
  const Btn(
    this.text, {
    super.key,
    required this.onTap,
    this.kind = BtnKind.solid,
    this.glyph,
    this.lead,
    this.small = false,
  });
  final String text;
  final VoidCallback? onTap;
  final BtnKind kind;
  final Glyph? glyph;
  final Widget? lead;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (back, ink) = switch (kind) {
      _ when onTap == null => (c.wash, c.ink3),
      BtnKind.solid => (c.ink, c.page),
      BtnKind.soft => (c.wash, c.ink),
      BtnKind.cloth => (c.cloth, const Color(0xFFFFFFFF)),
      BtnKind.red => (c.night ? c.wash : c.wash, c.red),
    };
    return Press(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Springs.still ? Duration.zero : const Duration(milliseconds: 160),
        constraints: BoxConstraints(minHeight: small ? 42 : 56),
        padding: EdgeInsets.symmetric(horizontal: small ? 16 : 22, vertical: 8),
        decoration: ShapeDecoration(color: back, shape: smooth(small ? 14 : 19)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 9,
          children: [
            ?lead,
            if (glyph != null) AppIcon(glyph!, size: small ? 18 : 21, color: ink),
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: c.text(small ? 15 : 17, 660, color: ink, height: 1.15, wide: 104),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Words you can tap.
class WordBtn extends StatelessWidget {
  const WordBtn(this.text, {super.key, required this.onTap, this.color, this.size = 16});
  final String text;
  final VoidCallback onTap;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    give: .03,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: Text(text, style: context.c.text(size, 660, color: color, wide: 104)),
      ),
    ),
  );
}

/// An icon you can tap.
class IconBtn extends StatelessWidget {
  const IconBtn(
    this.glyph, {
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.fill,
    this.size = 46,
    this.icon = 23,
    this.dot = false,
  });

  final Glyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Color? color, fill;
  final double size, icon;

  /// Something new waits behind it.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Press(
      label: label,
      onTap: onTap,
      give: .12,
      child: Container(
        width: size,
        height: size,
        decoration: fill == null ? null : BoxDecoration(color: fill, shape: BoxShape.circle),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AppIcon(glyph, color: color ?? c.ink, size: icon),
            if (dot)
              Transform.translate(
                offset: Offset(icon * .36, -icon * .36),
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: c.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.page, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A switch: a ball that rolls from one end of its groove to the other.
class BallSwitch extends StatelessWidget {
  const BallSwitch({super.key, required this.on, required this.onChanged, required this.label});
  final bool on;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      toggled: on,
      label: label,
      onTap: () => onChanged(!on),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {
          on ? Feel.off() : Feel.on();
          onChanged(!on);
        },
        child: Sprung(
          value: on ? 1 : 0,
          builder: (_, v, _) => CustomPaint(size: const Size(58, 34), painter: _SwitchPainter(v, c)),
        ),
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  _SwitchPainter(this.v, this.c);
  final double v;
  final Palette c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)),
      Paint()..color = Color.lerp(c.wash2, c.cloth, v.clamp(0, 1))!,
    );
    const r = 14.0;
    final x = mix(17, size.width - 17, v);
    paintBall(canvas, Offset(x, size.height / 2), r, BallSkin.logo, Turn.front.roll((v - 1) * 24 / r), night: c.night);
  }

  @override
  bool shouldRepaint(_SwitchPainter old) => old.v != v || old.c != c;
}

/// A few choices of the same width; the marker slides, and follows a finger.
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.value, required this.options, required this.onPick, this.height = 46});
  final T value;
  final List<({T value, String label, Glyph? glyph})> options;
  final ValueChanged<T> onPick;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c, n = options.length, at = options.indexWhere((o) => o.value == value);
    void pick(int i) {
      if (i < 0 || i >= n || i == at) return;
      Feel.tick();
      onPick(options[i].value);
    }

    return LayoutBuilder(
      builder: (context, room) {
        final w = room.maxWidth, each = (w - 8) / n;
        return GestureDetector(
          excludeFromSemantics: true,
          onHorizontalDragUpdate: (d) => pick((d.localPosition.dx - 4) ~/ each),
          child: DecoratedBox(
            decoration: ShapeDecoration(color: c.wash, shape: smooth(height * .36)),
            child: SizedBox(
              height: height * context.big.clamp(1, 1.2),
              child: Stack(
                children: [
                  if (at >= 0)
                    Sprung(
                      value: at.toDouble(),
                      builder: (_, v, child) =>
                          Positioned(left: 4 + v * each, top: 4, bottom: 4, width: each, child: child!),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(color: c.ink, shape: smooth(height * .36 - 3)),
                      ),
                    ),
                  Positioned.fill(
                    left: 4,
                    right: 4,
                    child: Row(
                      children: [
                        for (final (i, o) in options.indexed)
                          Expanded(
                            child: Press(
                              label: o.label,
                              picked: i == at,
                              onTap: () => pick(i),
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 7,
                                  children: [
                                    if (o.glyph != null) AppIcon(o.glyph!, size: 18, color: i == at ? c.page : c.ink2),
                                    Flexible(
                                      child: Text(
                                        o.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.fade,
                                        softWrap: false,
                                        style: c.text(15, 620, color: i == at ? c.page : c.ink2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Text whose digits roll to their new value.
class RollText extends StatefulWidget {
  const RollText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  State<RollText> createState() => _RollTextState();
}

class _RollTextState extends State<RollText> with TickerProviderStateMixin {
  /// By place from the right, so that the last digit stays the last digit.
  final _digits = <int, SpringValue>{};
  final _made = <String, TextPainter>{};
  TextScaler _scaler = TextScaler.noScaling;

  void _read() {
    final n = widget.text.length;
    for (var i = 0; i < n; i++) {
      final d = int.tryParse(widget.text[i]), place = n - 1 - i, now = _digits[place];
      if (d == null) {
        _digits.remove(place)?.dispose();
      } else if (now == null) {
        _digits[place] = SpringValue(this, d.toDouble());
      } else {
        // The short way round: 9 to 0 is one step.
        var way = (d - now.target.round()) % 10;
        if (way > 5) way -= 10;
        if (way != 0) now.to(now.target + way);
      }
    }
    for (final place in [..._digits.keys]) {
      if (place >= n) _digits.remove(place)!.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(RollText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) _forget();
    if (oldWidget.text != widget.text) _read();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler != _scaler) _forget();
    _scaler = scaler;
  }

  void _forget() {
    for (final p in _made.values) {
      p.dispose();
    }
    _made.clear();
  }

  @override
  void dispose() {
    _forget();
    for (final v in _digits.values) {
      v.dispose();
    }
    super.dispose();
  }

  TextPainter _word(String text) => _made.putIfAbsent(
    text,
    () => TextPainter(
      text: TextSpan(text: text, style: widget.style),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
    )..layout(),
  );

  double _wide(SpringValue v) {
    final low = v.value.floor();
    return mix(_word('${low % 10}').width, _word('${(low + 1) % 10}').width, v.value - low);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.text,
    child: ListenableBuilder(
      listenable: Listenable.merge(_digits.values),
      builder: (_, _) {
        final n = widget.text.length;
        var wide = 0.0;
        for (var i = 0; i < n; i++) {
          final v = _digits[n - 1 - i];
          wide += v == null ? _word(widget.text[i]).width : _wide(v);
        }
        return CustomPaint(size: Size(wide, _word('0').height), painter: _RollPainter(this));
      },
    ),
  );
}

class _RollPainter extends CustomPainter {
  _RollPainter(this.s);
  final _RollTextState s;

  @override
  void paint(Canvas canvas, Size size) {
    var x = 0.0;
    final n = s.widget.text.length;
    for (var i = 0; i < n; i++) {
      final v = s._digits[n - 1 - i];
      if (v == null) {
        final p = s._word(s.widget.text[i])..paint(canvas, Offset(x, 0));
        x += p.width;
        continue;
      }
      final low = v.value.floor(), k = v.value - low, wide = s._wide(v);
      void one(int d, double y, double see) {
        if (see <= 0) return;
        final p = s._word('${d % 10}'), at = Offset(x + (wide - p.width) / 2, y);
        if (see < 1) canvas.saveLayer((at & p.size).inflate(4), Paint()..color = Color.fromRGBO(0, 0, 0, see));
        p.paint(canvas, at);
        if (see < 1) canvas.restore();
      }

      if (k < .002) {
        one(low, 0, 1);
      } else {
        one(low, -k * size.height * .7, 1 - k * 1.3);
        one(low + 1, (1 - k) * size.height * .7, k * 1.3 - .3);
      }
      x += wide;
    }
  }

  @override
  bool shouldRepaint(_RollPainter old) => true;
}

/// The heading of a part of a page.
class Head extends StatelessWidget {
  const Head(this.text, {super.key, this.after, this.top = 34, this.side = 20});
  final String text;
  final Widget? after;
  final double top, side;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(side, top, side, 8),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: context.c.title(23))),
        ),
        ?after,
      ],
    ),
  );
}

/// What a list says when there is nothing in it.
class Nothing extends StatelessWidget {
  const Nothing({super.key, required this.title, required this.text, this.action, this.onAction});
  final String title, text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: c.title(23)),
          const SizedBox(height: 6),
          Text(text, style: c.text(16, 440, color: c.ink2, height: 1.45)),
          if (action != null && onAction != null) WordBtn(action!, onTap: onAction!),
        ],
      ),
    );
  }
}

/// A tick that draws itself.
class Tick extends StatelessWidget {
  const Tick({super.key, required this.on, required this.color, this.size = 24, this.weight = 2.6});
  final bool on;
  final Color color;
  final double size, weight;

  @override
  Widget build(BuildContext context) => Sprung(
    value: on ? 1 : 0,
    spring: Springs.glide,
    builder: (_, v, _) => CustomPaint(size: Size.square(size), painter: _TickPainter(v, color, weight)),
  );
}

class _TickPainter extends CustomPainter {
  _TickPainter(this.v, this.color, this.weight);
  final double v, weight;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (v <= .01) return;
    canvas.scale(size.width / 24);
    final whole = Glyph.check.path;
    for (final m in whole.computeMetrics()) {
      canvas.drawPath(
        m.extractPath(0, m.length * min(1, v)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = weight
          ..strokeJoin = StrokeJoin.miter,
      );
    }
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.v != v || old.color != color;
}
