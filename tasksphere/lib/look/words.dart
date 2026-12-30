import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sample.dart';
import '../theme.dart';
import 'ball.dart';
import 'spring.dart';

/// Text that gets crossed out from left to right.
class StrikeText extends StatelessWidget {
  const StrikeText(this.text, {super.key, required this.style, required this.struck, this.quiet});
  final String text;
  final TextStyle style;
  final bool struck;

  /// Colour once it is crossed out.
  final Color? quiet;

  @override
  Widget build(BuildContext context) => Sprung(
    value: struck ? 1 : 0,
    spring: Springs.slow,
    builder: (context, v, _) {
      final k = v.clamp(0.0, 1.0), now = style.copyWith(color: Color.lerp(style.color, quiet ?? style.color, k));
      return CustomPaint(
        foregroundPainter: k == 0 ? null : _Strike(text, now, MediaQuery.textScalerOf(context), k),
        child: Text(text, style: now),
      );
    },
  );
}

class _Strike extends CustomPainter {
  _Strike(this.text, this.style, this.scaler, this.done);
  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final double done;

  @override
  void paint(Canvas canvas, Size size) {
    final words = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: size.width);
    final lines = words.computeLineMetrics();
    var left = done * lines.fold(0.0, (sum, l) => sum + l.width);
    for (final l in lines) {
      if (left <= 0) break;
      final y = l.baseline - scaler.scale(style.fontSize!) * .28;
      canvas.drawRect(Rect.fromLTWH(l.left, y, min(left, l.width), 1.6), Paint()..color = style.color!);
      left -= l.width;
    }
    words.dispose();
  }

  @override
  bool shouldRepaint(_Strike old) => old.done != done || old.text != text || old.style != style;
}

final _special = RegExp(r'@[A-Z][a-z]+|RW-\d+');

/// Text in which people stand out and tickets show their ball.
class RichWords extends StatelessWidget {
  const RichWords(this.text, {super.key, required this.style, this.name, this.onTicket});
  final String text;
  final TextStyle style;

  /// The ball of a ticket was tapped; it is at this place.
  final void Function(int id, BuildContext ball)? onTicket;

  /// The colour of a person's name; the same as the text when not given.
  final Color? name;

  @override
  Widget build(BuildContext context) {
    final parts = <InlineSpan>[];
    var at = 0;
    for (final m in _special.allMatches(text)) {
      final word = m[0]!, ticket = int.tryParse(word.startsWith('RW-') ? word.substring(3) : '');
      if (ticket == null && !people.values.any((p) => p.first == word.substring(1))) continue;
      parts.add(TextSpan(text: text.substring(at, m.start)));
      if (ticket != null && ticket > 0) {
        final size = MediaQuery.textScalerOf(context).scale(style.fontSize!) * 1.36;
        parts.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Builder(
                builder: (ball) => Semantics(
                  label: word,
                  button: onTicket != null,
                  child: GestureDetector(
                    onTap: onTicket == null ? null : () => onTicket!(ticket, ball),
                    child: Ball.of(ticket, size: size, night: (style.color ?? context.c.ink).computeLuminance() > .4),
                  ),
                ),
              ),
            ),
          ),
        );
      } else {
        parts.add(
          TextSpan(
            text: word,
            style: TextStyle(
              color: name,
              fontWeight: const FontWeight(720),
              fontVariations: const [FontVariation('wght', 720), FontVariation('wdth', 100)],
            ),
          ),
        );
      }
      at = m.end;
    }
    parts.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(children: parts), style: style);
  }
}

/// A thin line between two parts.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.left = 20, this.right = 20});
  final double left, right;

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    margin: EdgeInsets.only(left: left, right: right),
    color: context.c.line,
  );
}

/// One word that is replaced by another: the old one leaves upwards, the new one follows.
class SwapText extends StatelessWidget {
  const SwapText(this.text, {super.key, required this.style, this.align = Alignment.centerLeft});
  final String text;
  final TextStyle style;
  final Alignment align;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Springs.still ? Duration.zero : const Duration(milliseconds: 260),
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (now, before) => Stack(alignment: align, children: [...before, ?now]),
    transitionBuilder: (child, run) {
      final comes = child.key == ValueKey(text);
      return AnimatedBuilder(
        animation: run,
        child: child,
        builder: (_, child) => Opacity(
          opacity: run.value.clamp(0, 1),
          child: FractionalTranslation(translation: Offset(0, (comes ? .55 : -.45) * (1 - run.value)), child: child),
        ),
      );
    },
    child: Text(text, key: ValueKey(text), style: style, maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
  );
}

/// One line that says it in full when there is room, and shorter when there is not.
class FitText extends StatelessWidget {
  const FitText(this.ways, {super.key, required this.style});

  /// The same thing from long to short.
  final List<String> ways;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        bool fits(String words) {
          final p = TextPainter(
            text: TextSpan(text: words, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final fits = p.width <= box.maxWidth;
          p.dispose();
          return fits;
        }

        return Text(
          ways.firstWhere(fits, orElse: () => ways.last),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

final _laid = <(String, TextStyle), TextPainter>{};

/// A short text for a painter, laid out once and kept.
TextPainter laid(String text, TextStyle style) {
  if (_laid.length > 400) {
    for (final p in _laid.values) {
      p.dispose();
    }
    _laid.clear();
  }
  return _laid.putIfAbsent(
    (text, style),
    () => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(),
  );
}
