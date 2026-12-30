import 'package:flutter/material.dart';

import '../data/sample.dart';
import '../theme.dart';
import 'face.dart';
import 'feel.dart';
import 'glide.dart';
import 'press.dart';
import 'spring.dart';

/// Text you can change where it stands: it only looks like a field while you write.
class QuietField extends StatefulWidget {
  const QuietField({
    super.key,
    required this.value,
    required this.onDone,
    required this.style,
    required this.label,
    this.hint,
    this.oneLine = false,
    this.wash,
    this.hintColor,
    this.cursor,
    this.onChanged,
  });

  /// While you write, before it is taken over.
  final ValueChanged<String>? onChanged;
  final String value, label;
  final String? hint;
  final TextStyle style;
  final ValueChanged<String> onDone;

  /// Enter finishes instead of starting a new line.
  final bool oneLine;

  /// The surface that shows while you write.
  final Color? wash;
  final Color? hintColor, cursor;

  @override
  State<QuietField> createState() => _QuietFieldState();
}

class _QuietFieldState extends State<QuietField> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _finish();
      if (mounted) setState(() {});
    });
  }

  void _finish() {
    final v = _text.text.trim();
    if (v == widget.value) return;
    widget.onDone(v);
    // An empty title is not taken over: show the old one again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focus.hasFocus) _text.text = widget.value;
    });
  }

  @override
  void didUpdateWidget(QuietField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && widget.value != oldWidget.value) _text.text = widget.value;
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: widget.label,
      child: AnimatedContainer(
        duration: Springs.still ? Duration.zero : const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(
          color: (widget.wash ?? c.wash).withValues(alpha: _focus.hasFocus ? (widget.wash ?? c.wash).a : 0),
          shape: smooth(16),
        ),
        child: TextField(
          controller: _text,
          focusNode: _focus,
          maxLines: null,
          keyboardType: widget.oneLine ? TextInputType.text : TextInputType.multiline,
          textInputAction: widget.oneLine ? TextInputAction.done : TextInputAction.newline,
          textCapitalization: TextCapitalization.sentences,
          onTapOutside: (_) => _focus.unfocus(),
          onChanged: widget.onChanged,
          cursorColor: widget.cursor,
          style: widget.style,
          decoration: InputDecoration.collapsed(
            hintText: widget.hint,
            hintStyle: widget.style.copyWith(color: widget.hintColor ?? c.ink3),
          ),
        ),
      ),
    );
  }
}

/// Everyone you can pick. Picked ones hop up and are in colour, the others are grey.
class FacePick extends StatelessWidget {
  const FacePick({
    super.key,
    required this.from,
    required this.picked,
    required this.onToggle,
    this.fixed,
    this.size = 54,
  });
  final List<String> from, picked;
  final ValueChanged<String> onToggle;

  /// Always in: you, in your own meeting.
  final String? fixed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final w in from)
          Press(
            label: people[w]!.name,
            picked: picked.contains(w),
            give: .1,
            onTap: w == fixed
                ? null
                : () {
                    picked.contains(w) ? Feel.off() : Feel.on();
                    onToggle(w);
                  },
            child: Sprung(
              value: picked.contains(w) ? 1 : 0,
              spring: Springs.pop,
              builder: (_, v, _) => SizedBox(
                width: size + 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Transform.translate(
                      offset: Offset(0, 3 - 3 * v),
                      child: Transform.scale(
                        scale: .86 + .14 * v,
                        child: CustomPaint(
                          size: Size.square(size),
                          painter: FacePainter(w, grey: (1 - v).clamp(0, 1)),
                        ),
                      ),
                    ),
                    Text(
                      w == me ? 'You' : people[w]!.first,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: c.text(13, 600, color: Color.lerp(c.ink3, c.ink, v.clamp(0, 1))),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One fact about something: its name on the left, its value on the right.
/// What you can change it to opens below it.
class Fact extends StatelessWidget {
  const Fact({
    super.key,
    required this.name,
    required this.value,
    required this.onTap,
    this.open = false,
    this.below,
    this.label,
  });
  final String name;
  final Widget value;
  final VoidCallback? onTap;
  final bool open;
  final Widget? below;

  /// For screen readers.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SpringSize(
      down: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Press(
            label: label,
            onTap: onTap,
            give: .015,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                spacing: 16,
                children: [
                  Text(name, style: c.text(16, 460, color: c.ink2)),
                  Expanded(
                    child: Align(alignment: Alignment.centerRight, child: value),
                  ),
                ],
              ),
            ),
          ),
          if (open && below != null)
            Arrive(
              from: const Offset(0, -10),
              child: Padding(padding: const EdgeInsets.fromLTRB(20, 2, 20, 18), child: below),
            ),
        ],
      ),
    );
  }
}
