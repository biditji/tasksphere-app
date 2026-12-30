import 'package:flutter/widgets.dart';

import '../theme.dart';

/// Here the page fades out towards the lower edge, behind whatever floats there.
class EdgeFade extends StatelessWidget {
  const EdgeFade({super.key, this.color});

  /// The colour of the page behind it, when it is not the usual one.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final page = color ?? context.c.page;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [page.withValues(alpha: 0), page.withValues(alpha: .86), page.withValues(alpha: .97)],
            stops: const [0, .62, 1],
          ),
        ),
      ),
    );
  }
}
