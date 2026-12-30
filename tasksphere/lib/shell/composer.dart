import 'dart:math';

import 'package:flutter/material.dart';

import '../data/sample.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/glide.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../scope.dart';
import '../theme.dart';

/// The bar at the bottom when there is something to write: the same black shape,
/// which stretches from where the bar was to the full width.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.open,
    required this.hint,
    required this.label,
    required this.onSend,
    this.from = const ['AM', 'RJ', 'KV', 'NS'],
    this.text,
    this.focus,
    this.above,
    this.lead,
    this.finds = false,
  });

  /// It looks for something while you type; the text stays, and the button empties it.
  final bool finds;

  /// How far the page around it has opened.
  final Animation<double> open;
  final String hint, label;

  /// The text, and where on the screen it was written.
  final void Function(String text, Rect? from) onSend;

  /// Who can be mentioned.
  final List<String> from;

  /// Pass one in to keep an unfinished text after the page is gone.
  final TextEditingController? text;
  final FocusNode? focus;

  /// Something above the text, inside the bar: what you answer to.
  final Widget? above, lead;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> with SingleTickerProviderStateMixin {
  late final _text = widget.text ?? TextEditingController();
  late final _focus = widget.focus ?? FocusNode();
  late final Nav _nav = context.app.nav;
  late final ValueGetter<Rect?>? _before = _nav.bars.lastOrNull;
  final _shape = GlobalKey(), _field = GlobalKey();
  List<String> _found = const [];

  @override
  void initState() {
    super.initState();
    _before;
    _nav.bars.add(_where);
    _text.addListener(_look);
    _focus.addListener(_look);
  }

  @override
  void dispose() {
    _nav.bars.remove(_where);
    WidgetsBinding.instance.addPostFrameCallback((_) => _nav.slots.remove(this));
    _text.removeListener(_look);
    _focus.removeListener(_look);
    if (widget.text == null) _text.dispose();
    if (widget.focus == null) _focus.dispose();
    super.dispose();
  }

  /// It gets higher with every line, and with what it answers to.
  bool _resized(SizeChangedLayoutNotification n) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
    return true;
  }

  Rect? _where() {
    final box = mounted ? _shape.currentContext?.findRenderObject() : null;
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _tell() {
    if (!mounted) return;
    final r = _where();
    if (r == null) return;
    _nav.slots.put(this, (up: MediaQuery.sizeOf(context).height - r.top + 10, right: 0, calls: true));
  }

  String get _before0 {
    final at = _text.selection.baseOffset;
    return at < 0 ? _text.text : _text.text.substring(0, at);
  }

  void _look() {
    if (!mounted) return;
    if (_focus.hasFocus) context.app.store.toast.value = null;
    final m = RegExp(r'(?:^|\s)@(\w*)$').firstMatch(_before0), typed = m?[1]?.toLowerCase();
    setState(() {
      _found = typed == null || !_focus.hasFocus
          ? const []
          : [
              for (final w in widget.from)
                if (people[w]!.first.toLowerCase().startsWith(typed)) w,
            ];
    });
  }

  void _put(String who) {
    Feel.tick();
    final before = _before0, start = before.replaceFirst(RegExp(r'@\w*$'), '@${people[who]!.first} ');
    _text.value = TextEditingValue(
      text: start + _text.text.substring(before.length),
      selection: TextSelection.collapsed(offset: start.length),
    );
  }

  void _send() {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    if (widget.finds) return widget.onSend(body, null);
    Feel.tick();
    final box = _field.currentContext?.findRenderObject();
    final from = box is RenderBox && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
    _text.clear();
    widget.onSend(body, from);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, media = MediaQuery.of(context), size = media.size;
    final wide = min(size.width - 32, 560.0), ready = _text.text.trim().isNotEmpty;
    final rest = max(media.viewInsets.bottom + 10, max(16.0, media.viewPadding.bottom + 8));
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
    final inside = SizedBox(
      width: wide,
      child: SpringSize(
        rises: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_found.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Row(
                  children: [
                    for (final (i, w) in _found.indexed)
                      Arrive(
                        key: ValueKey(w),
                        order: i,
                        from: const Offset(0, 14),
                        child: Press(
                          label: people[w]!.name,
                          onTap: () => _put(w),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            child: Row(
                              spacing: 8,
                              children: [
                                Face(w, size: 34),
                                Text(people[w]!.first, style: c.text(16, 620, color: c.barInk)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ?widget.above,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(width: widget.lead == null ? 22 : 8),
                if (widget.lead != null) Padding(padding: const EdgeInsets.only(bottom: 7), child: widget.lead),
                Expanded(
                  child: Padding(
                    key: _field,
                    padding: const EdgeInsets.symmetric(vertical: 19),
                    child: Semantics(
                      label: widget.label,
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.text,
                        textInputAction: widget.finds ? TextInputAction.go : TextInputAction.send,
                        textCapitalization: widget.finds ? TextCapitalization.none : TextCapitalization.sentences,
                        autocorrect: !widget.finds,
                        onEditingComplete: _send, // keeps the keyboard open
                        cursorColor: c.barInk,
                        style: c.text(17, 480, color: c.barInk, height: 24 / 17),
                        decoration: InputDecoration.collapsed(
                          hintText: widget.hint,
                          hintMaxLines: 1,
                          hintStyle: c.text(17, 480, color: c.barInk2, height: 24 / 17),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(7),
                  child: Sprung(
                    value: ready ? 1 : 0,
                    spring: Springs.pop,
                    builder: (_, v, child) => v < .01
                        ? const SizedBox(width: 10, height: 48)
                        : Transform.scale(
                            scale: max(0, v),
                            child: Transform.rotate(angle: (1 - v) * 1.4, child: child),
                          ),
                    child: IconBtn(
                      widget.finds ? Glyph.close : Glyph.up,
                      label: widget.finds ? 'Clear' : 'Send',
                      size: 48,
                      icon: widget.finds ? 20 : 24,
                      color: widget.finds ? c.barInk : const Color(0xFF131313),
                      fill: widget.finds ? null : const Color(0xFFFAFAF7),
                      onTap: !ready
                          ? null
                          : widget.finds
                          ? () {
                              Feel.tick();
                              _text.clear();
                              _focus.requestFocus();
                            }
                          : _send,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: widget.open,
      child: inside,
      builder: (context, child) {
        final t = widget.open.value, from = _before?.call();
        final left = (size.width - wide) / 2;
        final a = from ?? Rect.fromLTWH(left, size.height + 20, wide, 62);
        final x = mix(a.left, left, t), w = max(20.0, mix(a.width, wide, t));
        final y = mix(size.height - a.bottom, rest, t);
        return Stack(
          children: [
            Positioned(
              left: x,
              bottom: y,
              child: Opacity(
                opacity: from == null ? 1 : part(t, 0, .12),
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: _resized,
                  child: SizeChangedLayoutNotifier(
                    child: DecoratedBox(
                      key: _shape,
                      decoration: BoxDecoration(
                        color: c.bar,
                        borderRadius: BorderRadius.circular(31),
                        border: c.night ? Border.all(color: c.barLine) : null,
                        boxShadow: [BoxShadow(color: c.shade, offset: const Offset(0, 7), blurRadius: 20)],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(31),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: w / wide,
                          heightFactor: 1,
                          child: Opacity(opacity: part(t, .45, .95), child: child),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
