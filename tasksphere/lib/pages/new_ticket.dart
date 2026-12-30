import 'dart:math';

import 'package:flutter/material.dart';

import '../data/dates.dart';
import '../data/models.dart';
import '../data/sample.dart';
import '../look/ball.dart';
import '../look/face.dart';
import '../look/feel.dart';
import '../look/fields.dart';
import '../look/grow.dart';
import '../look/icons.dart';
import '../look/press.dart';
import '../look/spring.dart';
import '../look/words.dart';
import '../scope.dart';
import '../theme.dart';
import 'open.dart';
import 'ticket.dart';

/// What was typed when the tray was closed by the way; it is there again the next time.
String _kept = '';

/// A new ticket, growing out of the plus or out of the pocket it was dropped into.
void newTicket(BuildContext context, {Rect? from, Stage stage = Stage.todo, String title = '', Color? color}) {
  final c = context.c;
  grow<void>(
    context,
    (_) => _NewTicket(stage: stage, title: title),
    tray: true,
    label: 'New ticket',
    from: from == null ? null : Origin(() => from, radius: min(from.width, from.height) / 2, color: color ?? c.bar),
  );
}

/// What was understood in the title: who, when and how urgent.
class _Heard {
  _Heard(this.start, this.end, {this.who, this.due, this.priority});
  final int start, end;
  final String? who;
  final DateTime? due;
  final Priority? priority;
}

/// Finds people, dates and priorities in what is typed: "@Riya tomorrow urgent".
List<_Heard> _listen(String text, DateTime today) {
  final out = <_Heard>[], low = text.toLowerCase();
  for (final m in RegExp(r'@(\w+)').allMatches(low)) {
    for (final w in team) {
      if (people[w]!.first.toLowerCase() == m[1]) out.add(_Heard(m.start, m.end, who: w));
    }
  }
  for (final m in RegExp(
    r'(?<=^|\s)(today|tomorrow|next week|(?:on )?(?:mon|tues|wednes|thurs|fri|satur)day)(?=$|\s|,|\.)',
  ).allMatches(low)) {
    final word = m[1]!.replaceFirst('on ', '');
    var d = switch (word) {
      'today' => today,
      'tomorrow' => addDays(today, 1),
      'next week' => addDays(mondayOf(today), 7),
      _ => addDays(today, 1),
    };
    if (word.endsWith('day') && word != 'today') {
      while (weekdays[d.weekday - 1].toLowerCase() != word) {
        d = addDays(d, 1);
      }
    }
    out.add(_Heard(m.start, m.end, due: d));
  }
  for (final m in RegExp(r'(?<=^|\s)(urgent|high priority|low priority)(?=$|\s|,|\.|!)').allMatches(low)) {
    out.add(
      _Heard(
        m.start,
        m.end,
        priority: switch (m[1]) {
          'urgent' => Priority.urgent,
          'high priority' => Priority.high,
          _ => Priority.low,
        },
      ),
    );
  }
  return out..sort((a, b) => a.start - b.start);
}

/// Marks what was understood while you type.
class _Words extends TextEditingController {
  _Words(this.today);
  final DateTime today;
  Color mark = const Color(0x22000000);

  List<_Heard> get heard => _listen(text, today);

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final parts = <TextSpan>[];
    var at = 0;
    for (final h in heard) {
      if (h.start < at) continue;
      parts
        ..add(TextSpan(text: text.substring(at, h.start)))
        ..add(
          TextSpan(
            text: text.substring(h.start, h.end),
            style: TextStyle(backgroundColor: mark),
          ),
        );
      at = h.end;
    }
    parts.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: parts);
  }

  /// The title without the words that were understood.
  String get rest {
    final b = StringBuffer();
    var at = 0;
    for (final h in heard) {
      if (h.start < at) continue;
      b.write(text.substring(at, h.start));
      at = h.end;
    }
    b.write(text.substring(at));
    final clean = b.toString().replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'[\s,]+$'), '');
    return clean.isEmpty ? text.trim() : clean;
  }
}

enum _Part { who, due, priority, stage }

class _NewTicket extends StatefulWidget {
  const _NewTicket({required this.stage, required this.title});
  final Stage stage;
  final String title;

  @override
  State<_NewTicket> createState() => _NewTicketState();
}

class _NewTicketState extends State<_NewTicket> {
  late final _title = _Words(context.app.clock.today)
    ..value = _atEnd(widget.title.isEmpty ? _kept : widget.title)
    ..addListener(() => setState(() {}));
  final _focus = FocusNode();
  late Stage _stage = widget.stage;
  Priority? _priority;
  List<String>? _who;
  DateTime? _due;
  bool _noDue = false, _finished = false;
  _Part? _open;

  static TextEditingValue _atEnd(String text) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  /// Its number, and so its ball, stays the same while the tray closes.
  late final int id = context.app.store.nextId;

  @override
  void dispose() {
    if (widget.title.isEmpty) _kept = _finished ? '' : _title.text;
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  // What was picked by hand counts more than what was typed.
  List<String> get who =>
      _who ?? (_title.heard.any((h) => h.who != null) ? {for (final h in _title.heard) ?h.who}.toList() : const [me]);
  DateTime? get due => _noDue ? null : _due ?? _title.heard.where((h) => h.due != null).lastOrNull?.due;
  Priority get priority =>
      _priority ?? _title.heard.where((h) => h.priority != null).lastOrNull?.priority ?? Priority.normal;

  void _toggle(_Part p) {
    Feel.tick();
    _focus.unfocus();
    setState(() => _open = _open == p ? null : p);
  }

  void _create() {
    if (_title.text.trim().isEmpty) return;
    _finished = true;
    Feel.done();
    final store = context.app.store, navigator = Navigator.of(context);
    final others = who.map((w) => people[w]!.first).join(' and ');
    store.addTicket(title: _title.rest, stage: _stage, priority: priority, who: who, due: due);
    navigator.pop();
    final where = who.contains(me)
        ? 'on your table'
        : who.isEmpty
        ? 'on the board'
        : 'with $others';
    store.say('Ticket $id is $where', action: 'Open', onAction: () => openTicket(navigator.context, id), ball: id);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, today = context.app.clock.today, d = due, p = priority;
    _title.mark = c.wash2;
    final empty = _title.text.trim().isEmpty;
    final style = c.text(15.5, 600);

    Widget fact(_Part part, String label, Widget child) => Press(
      label: label,
      picked: _open == part,
      onTap: () => _toggle(part),
      child: AnimatedContainer(
        duration: Springs.still ? Duration.zero : const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: ShapeDecoration(color: _open == part ? c.wash2 : c.wash2.withValues(alpha: 0), shape: smooth(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [child]),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              // It rolls in, ready to go.
              Sprung(
                value: 1,
                from: 0,
                spring: Springs.slow,
                builder: (_, v, _) => Transform.translate(
                  offset: Offset(-70 * (1 - v), 0),
                  child: Ball.of(id, size: 52, turn: Turn.front.roll(-2.7 * (1 - v))),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 14),
                  child: Semantics(
                    label: 'Title of the new ticket',
                    child: TextField(
                      controller: _title,
                      focusNode: _focus,
                      autofocus: widget.title.isEmpty,
                      minLines: 1,
                      maxLines: 4,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.sentences,
                      onEditingComplete: _create,
                      style: c.title(24, weight: 700, height: 1.22, wide: 108),
                      decoration: InputDecoration.collapsed(
                        hintText: 'What needs doing?',
                        hintStyle: c.title(24, weight: 700, height: 1.22, color: c.ink3, wide: 108),
                      ),
                    ),
                  ),
                ),
              ),
              IconBtn(
                Glyph.close,
                label: 'Close',
                icon: 21,
                onTap: () {
                  _finished = true;
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Wrap(
            children: [
              fact(
                _Part.who,
                'People: ${who.isEmpty ? 'nobody' : who.map((w) => people[w]!.name).join(', ')}. Change',
                who.isEmpty
                    ? Text('Nobody', style: style.copyWith(color: c.ink2))
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 7,
                        children: [
                          Faces(who, size: 28, ring: _open == _Part.who ? c.wash2 : c.sheet),
                          if (who.length == 1) Text(who.first == me ? 'You' : people[who.first]!.first, style: style),
                        ],
                      ),
              ),
              fact(
                _Part.due,
                'Due: ${d == null ? 'no date' : shortDate(d)}. Change',
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 7,
                  children: [
                    AppIcon(Glyph.day, size: 21, color: d == null ? c.ink2 : c.ink),
                    SwapText(
                      d == null ? 'No date' : capital(nearDay(d, today)),
                      style: d == null ? style.copyWith(color: c.ink2) : style,
                    ),
                  ],
                ),
              ),
              fact(
                _Part.priority,
                'Priority: ${p.label}. Change',
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 7,
                  children: [
                    Sprung(
                      value: 4.0 - p.index,
                      builder: (_, v, _) => Bars(v, on: p == Priority.urgent ? c.red : c.ink, off: c.wash2),
                    ),
                    SwapText(p.label, style: style),
                  ],
                ),
              ),
              fact(_Part.stage, 'Stage: ${_stage.label}. Change', SwapText(_stage.label, style: style)),
            ],
          ),
        ),
        if (_open != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Arrive(
              key: ValueKey(_open),
              from: const Offset(0, -8),
              child: switch (_open!) {
                _Part.who => FacePick(
                  from: team,
                  picked: who,
                  onToggle: (w) => setState(() => _who = who.contains(w) ? ([...who]..remove(w)) : [...who, w]),
                ),
                _Part.due => DuePick(
                  value: d,
                  onPick: (d) => setState(() {
                    _due = d;
                    _noDue = d == null;
                  }),
                ),
                _Part.priority => PriorityPick(value: p, onPick: (p) => setState(() => _priority = p)),
                _Part.stage => StageTrack(
                  id: id,
                  stage: _stage,
                  onOver: (s) => setState(() => _stage = s),
                  onPick: (s) => setState(() => _stage = s),
                ),
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Btn('Add ticket', onTap: empty ? null : _create),
        ),
      ],
    );
  }
}
