import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../scope.dart';
import '../theme.dart';
import 'edge.dart';
import 'feel.dart';
import 'glide.dart';
import 'icons.dart';
import 'press.dart';
import 'spring.dart';

/// Where on the screen the widget of [context] is right now.
Rect? screenRect(BuildContext? context) {
  if (context == null || !context.mounted) return null;
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
}

/// What a page grows out of, and goes back into when it closes.
class Origin {
  const Origin(this.where, {this.radius = 0, this.color, this.flier, this.same, this.away});

  /// True as long as the thing that flies is not in its own place, so that it is not there twice.
  final ValueNotifier<bool>? away;

  /// True when what it goes back into looks like the page itself, so that nothing has to fade.
  final ValueGetter<bool>? same;

  /// Asked again when the page closes, because things may have moved meanwhile.
  final ValueGetter<Rect?> where;
  final double radius;
  final Color? color;
  final Flier? flier;
}

/// One thing that is in both places and travels between them, instead of being there twice.
class Flier {
  const Flier(this.where, this.build);
  final ValueGetter<Rect?> where;

  /// [turns] is how far it still has to roll, in whole turns; 0 when it has arrived.
  final Widget Function(double turns) build;
}

/// Opens a page that grows out of [from]. A [tray] is only as high as its content.
/// [bar] stays at the bottom of the page and is told how far the page has opened.
Future<T?> grow<T>(
  BuildContext context,
  WidgetBuilder page, {
  Origin? from,
  bool tray = false,
  String? label,
  Color? color,
  Widget Function(BuildContext context, Animation<double> open)? bar,
}) {
  // What a message said belongs to the page that is covered now.
  context.app.store.toast.value = null;
  from?.away?.value = !Springs.still;
  return Navigator.of(context).push(GrowRoute<T>(page, from: from, tray: tray, label: label, color: color, bar: bar));
}

class GrowRoute<T> extends PageRoute<T> {
  GrowRoute(this.page, {this.from, this.tray = false, this.label, this.color, this.bar})
    : super(fullscreenDialog: true);

  final WidgetBuilder page;
  final Origin? from;
  final bool tray;
  final String? label;
  final Color? color;
  final Widget Function(BuildContext context, Animation<double> open)? bar;

  /// How fast it was let go, for the way back.
  double speed = 0;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get opaque => !tray;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 450);

  @override
  AnimationController createAnimationController() =>
      AnimationController(vsync: navigator!, duration: transitionDuration, upperBound: 1.15);

  static final _open = SpringDescription.withDampingRatio(mass: 1, stiffness: 340, ratio: .84);
  static final _shut = SpringDescription.withDampingRatio(mass: 1, stiffness: 430, ratio: 1);

  @override
  Simulation createSimulation({required bool forward}) => Springs.still
      ? _Done(forward ? 1 : 0)
      : SpringSimulation(
          forward ? _open : _shut,
          controller!.value,
          forward ? 1 : 0,
          forward ? 0 : -speed.clamp(0.0, 6.0),
          tolerance: forward
              ? const Tolerance(distance: .0008, velocity: .01)
              : const Tolerance(distance: .004, velocity: .08),
        );

  /// While a finger pulls the page, what is under it has to be there.
  void see(bool through) {
    if (overlayEntries.isNotEmpty && animation!.isCompleted) overlayEntries.first.opaque = !through && opaque;
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      _GrowView(this);
}

class _Done extends Simulation {
  _Done(this.at);
  final double at;
  @override
  double x(double time) => at;
  @override
  double dx(double time) => 0;
  @override
  bool isDone(double time) => true;
}

/// What a page can ask about the way it was opened.
class GrowScope extends InheritedWidget {
  const GrowScope._(this._view, {required super.child});
  final _GrowViewState _view;

  static GrowScope? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<GrowScope>();

  /// Is told whenever the page moves: opening, closing or being pulled.
  Listenable get moves => _view._moves;

  /// True once whatever flew here has landed.
  bool get landed => !_view._flying;

  /// A finger moves the page down, and lets go of it.
  void pull(double by) => _view._drag(by);
  void letGo(double speed) => _view._letGo(speed);

  @override
  bool updateShouldNotify(GrowScope oldWidget) => false;
}

/// A part of a page that does not scroll. Pulling it down pulls the page.
class PullHandle extends StatelessWidget {
  const PullHandle({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = GrowScope.maybeOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (d) => scope?.pull(d.delta.dy),
      onVerticalDragEnd: (d) => scope?.letGo(d.primaryVelocity ?? 0),
      onVerticalDragCancel: () => scope?.letGo(0),
      child: child,
    );
  }
}

/// The place in a page where a [Flier] lands. Its own content shows from then on.
class Landing extends StatefulWidget {
  const Landing({super.key, required this.child});
  final Widget child;

  @override
  State<Landing> createState() => _LandingState();
}

class _LandingState extends State<Landing> {
  GrowScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = GrowScope.maybeOf(context);
    _scope?._view._spot = context;
  }

  @override
  void dispose() {
    if (_scope?._view._spot == context) _scope!._view._spot = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _scope == null
      ? widget.child
      : ListenableBuilder(
          listenable: _scope!.moves,
          child: widget.child,
          builder: (_, child) => Visibility.maintain(visible: _scope!.landed, child: child!),
        );
}

class _GrowView extends StatefulWidget {
  const _GrowView(this.route);
  final GrowRoute<dynamic> route;

  @override
  State<_GrowView> createState() => _GrowViewState();
}

class _GrowViewState extends State<_GrowView> with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _pull = SpringValue(this, 0, exact: .3);
  late final _back = SpringValue(this, 0);
  late final Animation<double> _open = widget.route.animation!;
  late final Listenable _moves = Listenable.merge([_open, _pull, _back]);
  late final _scroll = _PullController(this);
  final _box = GlobalKey(), _page = GlobalKey();
  BuildContext? _spot;
  double _edge = 1;
  bool _ready = false, _closing = false;

  GrowRoute<dynamic> get _route => widget.route;
  bool get _flying => _route.from?.flier != null && !Springs.still && !_open.isCompleted;

  /// How far it has to be pulled before letting go closes it.
  double get _far => _route.tray ? 96 : 130;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _slots = context.app.nav.slots;
    // On its way out it already makes room for whatever comes next.
    _open.addStatusListener((s) {
      if (s == AnimationStatus.reverse) _slots.remove(this);
      if (s == AnimationStatus.dismissed) _route.from?.away?.value = false;
    });
    // A tray covers the bar; a page without a bar of its own has all the room at the bottom.
    if (_route.bar == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _slots.put(this, (up: MediaQuery.viewPaddingOf(context).bottom + 14, right: 0, calls: !_route.tray));
      });
    }
  }

  late final Slots _slots;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _slots.remove(this));
    _pull.dispose();
    _back.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _close([double speed = 0]) {
    if (_closing || !_route.isCurrent) return;
    _closing = true;
    final high = (_box.currentContext?.size ?? const Size(400, 800)).height;
    _route.speed = speed / high;
    Navigator.of(context).pop();
  }

  // ---------- pulled down by a finger ----------

  /// Moves the page with the finger; returns what is left over once it is back at the top.
  double _drag(double dy) {
    if (_closing || !_open.isCompleted) return dy;
    final before = _pull.value, now = before + dy;
    if (before == 0 && dy > 0) {
      _route.see(true);
      FocusManager.instance.primaryFocus?.unfocus();
    }
    _pull.jump(max(0, now));
    if ((_pull.value > _far) != _ready) {
      _ready = !_ready;
      _ready ? Feel.ready() : Feel.unready();
    }
    if (now <= 0) _route.see(false);
    return min(0, now);
  }

  void _letGo(double speed) {
    if (_pull.value == 0) return;
    if (_ready && speed > -200 || speed > 900) return _close(max(speed, 0));
    _ready = false;
    _pull.to(0, speed: speed);
    _whenBack(_pull);
  }

  /// Covers what is under the page again as soon as it fills the screen.
  void _whenBack(SpringValue v) {
    void look() {
      if (v.moving || v.value != 0) return;
      v.removeListener(look);
      if (mounted && !_closing) _route.see(false);
    }

    v.addListener(look);
    look();
  }

  // ---------- pulled in from the edge: Android's back gesture ----------

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (!_route.isCurrent || backEvent.isButtonEvent || _route.popDisposition != RoutePopDisposition.pop) return false;
    _edge = backEvent.swipeEdge == SwipeEdge.left ? 1 : -1;
    _route.see(true);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _back.jump(Curves.easeOut.transform(backEvent.progress.clamp(0, 1)));

  @override
  void handleCommitBackGesture() => _close();

  @override
  void handleCancelBackGesture() {
    _back.to(0);
    _whenBack(_back);
  }

  Rect? _flight(double t) {
    final flier = _route.from!.flier!, a = flier.where(), box = _box.currentContext?.findRenderObject();
    final spot = _spot, page = _page.currentContext?.findRenderObject();
    if (a == null) return null;
    if (box is! RenderGrow || spot == null || !spot.mounted || page is! RenderBox || !page.hasSize) return a;
    final target = spot.findRenderObject();
    if (target is! RenderBox || !target.attached || !target.hasSize) return a;
    final inside = MatrixUtils.transformRect(target.getTransformTo(page), Offset.zero & target.size);
    final b = box.lands(inside), r = Rect.lerp(a, b, t)!;
    // A small arc, as if it was thrown.
    return r.shift(Offset(0, -sin(pi * t.clamp(0, 1)) * min(46, (b.center - a.center).distance * .16)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, media = MediaQuery.of(context), from = _route.from;
    final keys = media.viewInsets.bottom, safe = media.viewPadding.bottom;
    final content = Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: _route.label != null,
      label: _route.label,
      child: GrowScope._(
        this,
        child: PrimaryScrollController(
          controller: _scroll,
          automaticallyInheritForPlatforms: const {},
          child: RepaintBoundary(
            key: _page,
            child: Material(
              type: MaterialType.transparency,
              // A tray scrolls when the screen is too small for it.
              child: _route.tray
                  ? SingleChildScrollView(primary: true, child: Builder(builder: _route.page))
                  : _route.bar == null
                  ? Builder(builder: _route.page)
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Builder(builder: _route.page),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: keys,
                          height: max(keys + 10, max(16.0, safe + 8)) + 76 - keys,
                          child: EdgeFade(color: _route.color),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_route.tray)
          Semantics(
            label: 'Close',
            button: true,
            onTap: _close,
            child: GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: _close),
          ),
        AnimatedBuilder(
          animation: _moves,
          child: _route.tray
              ? GestureDetector(
                  excludeFromSemantics: true,
                  onVerticalDragUpdate: (d) => _drag(d.delta.dy),
                  onVerticalDragEnd: (d) => _letGo(d.primaryVelocity ?? 0),
                  onVerticalDragCancel: () => _letGo(0),
                  child: SpringSize(child: content),
                )
              : content,
          builder: (context, child) => _GrowBox(
            key: _box,
            t: _open.value,
            leaves: _open.status == AnimationStatus.reverse && !(from?.same?.call() ?? false),
            from: from?.where(),
            hasOrigin: from != null,
            fromRadius: from?.radius ?? 34,
            fromColor: from?.color ?? _route.color ?? (_route.tray ? c.sheet : c.page),
            color: _route.color ?? (_route.tray ? c.sheet : c.page),
            tray: _route.tray,
            pull: _pull.value,
            back: _back.value,
            edge: _edge,
            top: media.padding.top,
            // A little lower than the bar, so that nothing of the bar looks out from under it.
            bottom: max(keys + 10, safe + 6),
            scrim: c.scrim,
            shade: c.shade,
            child: child!,
          ),
        ),
        if (_route.bar != null) _route.bar!(context, _open),
        if (from?.flier != null)
          IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _moves,
                builder: (context, _) {
                  final r = _flying ? _flight(_open.value) : null;
                  if (r == null) return const SizedBox.shrink();
                  final turns = max(1, (r.center.distance / (2 * pi * max(20, r.width / 2)) * .5).round());
                  return Stack(
                    children: [Positioned.fromRect(rect: r, child: from!.flier!.build(turns * (_open.value - 1)))],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _PullController extends ScrollController {
  _PullController(this.view) : super(keepScrollOffset: false);
  final _GrowViewState view;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _PullPosition(view, physics: physics, context: context, oldPosition: oldPosition, keepScrollOffset: false);
}

/// A list that, once it is at its top, hands the finger over to the page around it.
class _PullPosition extends ScrollPositionWithSingleContext {
  _PullPosition(this.view, {required super.physics, required super.context, super.oldPosition, super.keepScrollOffset});
  final _GrowViewState view;

  /// True for a list that starts at the bottom, such as a chat.
  bool get _upwards => axisDirection == AxisDirection.up;

  @override
  void applyUserOffset(double delta) {
    final finger = _upwards ? -delta : delta;
    final atTop = _upwards ? pixels >= maxScrollExtent : pixels <= minScrollExtent;
    if (view._pull.value > 0 || (finger > 0 && atTop)) {
      final rest = view._drag(finger);
      if (rest != 0) super.applyUserOffset(_upwards ? -rest : rest);
    } else {
      super.applyUserOffset(delta);
    }
  }

  @override
  void goBallistic(double velocity) {
    if (view._pull.value > 0 && !view._closing) {
      view._letGo(_upwards ? velocity : -velocity);
      super.goBallistic(0);
    } else {
      super.goBallistic(velocity);
    }
  }
}

class _GrowBox extends SingleChildRenderObjectWidget {
  const _GrowBox({
    super.key,
    required this.t,
    required this.leaves,
    required this.from,
    required this.hasOrigin,
    required this.fromRadius,
    required this.fromColor,
    required this.color,
    required this.tray,
    required this.pull,
    required this.back,
    required this.edge,
    required this.top,
    required this.bottom,
    required this.scrim,
    required this.shade,
    required super.child,
  });

  final double t, fromRadius, pull, back, edge, top, bottom;
  final Rect? from;
  final bool tray, hasOrigin, leaves;
  final Color fromColor, color, scrim, shade;

  @override
  RenderGrow createRenderObject(BuildContext context) => RenderGrow()..update(this);
  @override
  void updateRenderObject(BuildContext context, RenderGrow renderObject) => renderObject.update(this);
}

/// Lays the page out once, at its final size, and shows the part of it that has opened so far.
class RenderGrow extends RenderShiftedBox {
  RenderGrow() : super(null);
  late _GrowBox _w;
  bool _set = false, _layers = false;

  // ignore: library_private_types_in_public_api
  void update(_GrowBox w) {
    final layout = !_set || w.bottom != _w.bottom || w.top != _w.top || w.tray != _w.tray;
    _w = w;
    _set = true;
    layout ? markNeedsLayout() : markNeedsPaint();
    if (_soft != _layers) {
      _layers = _soft;
      markNeedsCompositingBitsUpdate();
    }
  }

  bool get _soft => _w.hasOrigin && _w.t < .6;

  @override
  bool get alwaysNeedsCompositing => _layers;

  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(
      _w.tray
          ? BoxConstraints(
              minWidth: min(size.width - 20, 520),
              maxWidth: min(size.width - 20, 520),
              maxHeight: max(120, size.height - _w.top - _w.bottom - 20),
            )
          : BoxConstraints.tight(size),
      parentUsesSize: true,
    );
  }

  /// How far a finger has moved it away from its place, from 0 to 1.
  double get _off => max(part(_w.pull, 0, size.height * .8), _w.back);

  /// Its place when it is open, with whatever a finger does to it.
  Rect get _held {
    final w = size.width, h = size.height;
    if (_w.tray) {
      final s = child!.size, y = h - _w.bottom - s.height + _w.pull;
      return Rect.fromLTWH((w - s.width) / 2, y, s.width, s.height);
    }
    final s = (1 - .3 * part(_w.pull, 0, h)) * (1 - .1 * _w.back), gap = w * (1 - s) / 2;
    return Rect.fromLTWH(
      gap + _w.edge * max(0, gap - 8) * _w.back,
      h * (1 - s) / 2 * _w.back + _w.pull * .62,
      w * s,
      h * s,
    );
  }

  Rect get _rect {
    final held = _held, from = _w.from;
    if (from == null) return held.shift(Offset(0, (size.height - held.top + 30) * (1 - _w.t)));
    return _w.t == 1 ? held : Rect.lerp(from, held, _w.t)!;
  }

  double get _corner {
    final t = _w.t.clamp(0.0, 1.0), rest = _w.tray ? 34.0 : 38 * min<double>(1, _off * 9);
    return max(0.0, mix(_w.fromRadius, rest, t) + (_w.tray ? 0.0 : 34 * 4 * t * (1 - t)));
  }

  /// Where a part of the page is on the screen while a finger holds the page.
  Rect lands(Rect inside) {
    final held = _held, s = held.width / child!.size.width;
    return Rect.fromLTWH(held.left + inside.left * s, held.top + inside.top * s, inside.width * s, inside.height * s);
  }

  Matrix4 get _matrix {
    final r = _rect, s = r.width / child!.size.width;
    return Matrix4.identity()
      ..translateByDouble(r.left, r.top, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_matrix);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_rect.contains(position)) return false;
    hitTestChildren(result, position: position);
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(
    transform: _matrix,
    position: position,
    hitTest: (result, p) => child!.hitTest(result, position: p),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    final t = _w.t.clamp(0.0, 1.0), off = _off, canvas = context.canvas;
    if (!_w.tray && _w.t == 1 && off == 0) {
      canvas.drawRect(offset & size, Paint()..color = _w.color);
      return context.paintChild(child!, offset);
    }
    canvas.drawRect(
      offset & size,
      Paint()..color = _w.scrim.withValues(alpha: _w.scrim.a * t * (1 - .75 * off) * (_w.tray ? 1 : .8)),
    );
    final rect = _rect.shift(offset), shape = RSuperellipse.fromRectAndRadius(rect, Radius.circular(_corner));
    // On the way out it fades into whatever is in its place by now.
    final color = Color.lerp(_w.fromColor, _w.color, part(t, 0, .4))!,
        there = _w.leaves && _w.hasOrigin ? part(t, .01, .2) : 1.0;
    canvas
      ..drawRSuperellipse(
        shape.shift(const Offset(0, 8)),
        Paint()
          ..color = _w.shade.withValues(alpha: _w.shade.a * t)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      )
      ..drawRSuperellipse(shape, Paint()..color = color.withValues(alpha: color.a * there));
    final see = _w.hasOrigin ? part(t, .1, .58) : 1.0;
    if (see <= 0) return;
    void content(PaintingContext inner, Offset o) =>
        inner.pushTransform(true, o, _matrix, (deep, p) => deep.paintChild(child!, p));
    context.pushClipRSuperellipse(needsCompositing, offset, shape.outerRect.shift(-offset), shape.shift(-offset), (
      inner,
      o,
    ) {
      see < 1 ? inner.pushOpacity(o, (see * 255).round(), content) : content(inner, o);
    });
  }
}

/// The inside of a tray: a title, a way to close it, and content.
class Tray extends StatelessWidget {
  const Tray({super.key, required this.title, required this.children, this.lead, this.after, this.pad = 20});
  final String title;
  final Widget? lead, after;
  final List<Widget> children;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final body = Padding(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
          child: Row(
            spacing: 12,
            children: [
              ?lead,
              Expanded(
                child: Semantics(header: true, child: Text(title, style: c.title(24))),
              ),
              ?after,
              IconBtn(Glyph.close, label: 'Close', icon: 21, onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        body,
      ],
    );
  }
}
