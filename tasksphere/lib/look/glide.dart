import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import 'spring.dart';

class GlideData extends ContainerBoxParentData<RenderBox> {
  /// Where the child belongs. [offset] is where it is right now.
  double? target;
  SpringSimulation? _run;
  Duration? _since, _born;
}

/// A column whose children spring to their new places when the order changes,
/// and appear softly when they are new. Give every child a key.
class GlideColumn extends MultiChildRenderObjectWidget {
  const GlideColumn({super.key, this.gap = 0, super.children});
  final double gap;

  @override
  RenderGlide createRenderObject(BuildContext context) => RenderGlide(gap);

  @override
  void updateRenderObject(BuildContext context, RenderGlide renderObject) => renderObject.gap = gap;
}

class RenderGlide extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, GlideData>, RenderBoxContainerDefaultsMixin<RenderBox, GlideData> {
  RenderGlide(this._gap);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  int? _waiting;
  bool _settled = false, _fading = false;

  Duration get _now => SchedulerBinding.instance.currentSystemFrameTimeStamp;
  double _since(Duration from) => (_now - from).inMicroseconds / 1e6;

  void _loop() {
    if (_waiting != null || !attached) return;
    _waiting = SchedulerBinding.instance.scheduleFrameCallback((_) {
      _waiting = null;
      if (!attached) return;
      final more = _step();
      markNeedsPaint();
      if (more) _loop();
    });
  }

  @override
  void detach() {
    final id = _waiting;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _waiting = null;
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => _fading;

  void _setFading(bool v) {
    if (v == _fading) return;
    _fading = v;
    markNeedsCompositingBitsUpdate();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! GlideData) child.parentData = GlideData();
  }

  Iterable<(RenderBox, GlideData)> get _children sync* {
    var child = firstChild;
    while (child != null) {
      final d = child.parentData! as GlideData;
      yield (child, d);
      child = d.nextSibling;
    }
  }

  @override
  void performLayout() {
    var y = 0.0, moving = false, fading = false;
    for (final (child, d) in _children) {
      child.layout(BoxConstraints.tightFor(width: constraints.maxWidth), parentUsesSize: true);
      if (d.target == null) {
        d.offset = Offset(0, y);
        if (_settled && !Springs.still) {
          d._born = _now;
          moving = fading = true;
        }
      } else if (Springs.still) {
        d.offset = Offset(0, y);
      } else if ((d.target! - y).abs() > .5) {
        final run = d._run, speed = run == null ? 0.0 : run.dx(_since(d._since!));
        d
          .._run = SpringSimulation(
            Springs.glide,
            d.offset.dy,
            y,
            speed,
            tolerance: const Tolerance(distance: .3, velocity: 4),
          )
          .._since = _now;
        moving = true;
      }
      d.target = y;
      y += child.size.height + _gap;
    }
    size = constraints.constrain(Size(constraints.maxWidth, max(0, y - _gap)));
    _settled = true;
    if (fading) _setFading(true);
    if (moving) _loop();
  }

  @override
  double computeMinIntrinsicHeight(double width) => computeMaxIntrinsicHeight(width);
  @override
  double computeMaxIntrinsicHeight(double width) {
    var y = 0.0;
    for (final (child, _) in _children) {
      y += child.getMaxIntrinsicHeight(width) + _gap;
    }
    return max(0, y - _gap);
  }

  static const _birth = .26;

  bool _step() {
    var more = false, fading = false;
    for (final (_, d) in _children) {
      if (d._run case final run?) {
        final t = _since(d._since!);
        if (run.isDone(t)) {
          d
            ..offset = Offset(0, d.target!)
            .._run = null;
        } else {
          d.offset = Offset(0, run.x(t));
          more = true;
        }
      }
      if (d._born case final born?) {
        if (_since(born) >= _birth) {
          d._born = null;
        } else {
          more = fading = true;
        }
      }
    }
    _setFading(fading);
    return more;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (child, d) in _children) {
      final at = offset + d.offset, born = d._born;
      if (born == null) {
        context.paintChild(child, at);
        continue;
      }
      final k = Curves.easeOutCubic.transform((_since(born) / _birth).clamp(0, 1));
      context.pushOpacity(at + Offset(0, 14 * (1 - k)), (k * 255).round(), (inner, o) => inner.paintChild(child, o));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Takes the height of its content, and springs to it when that changes.
/// The top edge moves, the bottom stays, unless [down] is set.
class SpringSize extends StatefulWidget {
  const SpringSize({super.key, required this.child, this.down = false, this.rises = false});
  final Widget child;
  final bool down;

  /// It stands on its lower edge and changes at the top.
  final bool rises;

  @override
  State<SpringSize> createState() => _SpringSizeState();
}

class _SpringSizeState extends State<SpringSize> with SingleTickerProviderStateMixin {
  late final _height = SpringValue(this, -1, exact: .4);

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SpringBox(height: _height, down: widget.down, rises: widget.rises, child: widget.child);
}

class _SpringBox extends SingleChildRenderObjectWidget {
  const _SpringBox({required this.height, required this.down, required this.rises, super.child});
  final SpringValue height;
  final bool down, rises;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSpringBox(height, down, rises);
  @override
  void updateRenderObject(BuildContext context, _RenderSpringBox renderObject) {}
}

class _RenderSpringBox extends RenderShiftedBox {
  _RenderSpringBox(this.height, this.down, this.rises) : super(null);
  final SpringValue height;
  final bool down, rises;
  bool _layingOut = false;

  void _moved() {
    if (!_layingOut) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    height.addListener(_moved);
  }

  @override
  void detach() {
    height.removeListener(_moved);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => child!.getDryLayout(constraints);

  @override
  void performLayout() {
    _layingOut = true;
    final child = this.child!..layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    final wanted = child.size.height;
    if (height.value < 0) {
      height.jump(wanted);
    } else if (height.target != wanted) {
      height.to(wanted);
    }
    size = constraints.constrain(Size(child.size.width, max(0, height.value)));
    (child.parentData! as BoxParentData).offset = Offset(0, rises ? size.height - wanted : 0);
    _layingOut = false;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child!.size.height <= size.height + .5) return super.paint(context, offset);
    context.pushClipRect(needsCompositing, offset, Offset.zero & size, super.paint);
  }
}

/// Cuts off only what has not come up yet; shadows at the other sides stay whole.
class _Behind extends CustomClipper<Rect> {
  const _Behind(this.open);
  final bool open;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-40, open ? -40 : 0, size.width + 40, size.height + 40);
  @override
  bool shouldReclip(_Behind old) => old.open != open;
}

/// Opens and closes a part of a page: its height and its content together.
class Fold extends StatelessWidget {
  const Fold({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) => Sprung(
    value: open ? 1 : 0,
    spring: Springs.snap,
    child: child,
    builder: (_, v, child) => v <= .002
        ? const SizedBox(width: double.infinity)
        : ClipRect(
            clipper: _Behind(v >= 1),
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: max(0, v),
              child: Opacity(opacity: part(v, .2, .9), child: child),
            ),
          ),
  );
}
