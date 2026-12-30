import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Every colour in the app, by day and by night.
///
/// The app itself is black and white. Colour comes from the things in it: the
/// balls, the people. Two colours have a meaning everywhere: [red] asks for
/// attention, [cloth] is where finished work goes.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.night,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.page,
    required this.wash,
    required this.wash2,
    required this.line,
    required this.sheet,
    required this.bar,
    required this.barInk,
    required this.barInk2,
    required this.barLine,
    required this.red,
    required this.cloth,
    required this.good,
    required this.scrim,
    required this.shade,
  });

  final bool night;

  /// Text, from strongest to quietest.
  final Color ink, ink2, ink3;

  /// The page, a quiet surface on it, a stronger one, a hairline.
  final Color page, wash, wash2, line;

  /// Cards that float above the page.
  final Color sheet;

  /// The bar at the bottom and everything that grows out of it.
  final Color bar, barInk, barInk2, barLine;

  final Color red, cloth, good, scrim;

  /// The shadow under something that floats.
  final Color shade;

  static const day = Palette(
    night: false,
    ink: Color(0xFF131313),
    ink2: Color(0xFF5B5B5B),
    ink3: Color(0xFF737373),
    page: Color(0xFFFFFFFF),
    wash: Color(0xFFF3F3F3),
    wash2: Color(0xFFE6E6E6),
    line: Color(0xFFE8E8E8),
    sheet: Color(0xFFFFFFFF),
    bar: Color(0xFF131313),
    barInk: Color(0xFFFFFFFF),
    barInk2: Color(0xFFB4B4B4),
    barLine: Color(0x00FFFFFF),
    red: Color(0xFFD6241A),
    cloth: Color(0xFF0B7046),
    good: Color(0xFF0B7046),
    scrim: Color(0x73000000),
    shade: Color(0x2E000000),
  );

  static const dark = Palette(
    night: true,
    ink: Color(0xFFF5F5F5),
    ink2: Color(0xFFADADAD),
    ink3: Color(0xFF8F8F8F),
    page: Color(0xFF0C0C0C),
    wash: Color(0xFF1A1A1A),
    wash2: Color(0xFF2A2A2A),
    line: Color(0xFF242424),
    sheet: Color(0xFF191919),
    bar: Color(0xFF262626),
    barInk: Color(0xFFFFFFFF),
    barInk2: Color(0xFFB0B0B0),
    barLine: Color(0x1FFFFFFF),
    red: Color(0xFFFF6B5E),
    cloth: Color(0xFF0C7A4D),
    good: Color(0xFF4FCB93),
    scrim: Color(0x99000000),
    shade: Color(0x80000000),
  );

  /// Text of a size and weight. [wide] stretches the letters: 75 narrow, 100 normal, 125 wide.
  TextStyle text(double size, int weight, {Color? color, double? height, double wide = 100, double track = 0}) =>
      TextStyle(
        fontFamily: 'Mona',
        fontSize: size,
        fontWeight: FontWeight(weight),
        fontVariations: [FontVariation('wght', weight.toDouble()), FontVariation('wdth', wide)],
        color: color ?? ink,
        height: height,
        letterSpacing: track * size,
        leadingDistribution: TextLeadingDistribution.even,
        decoration: TextDecoration.none,
      );

  /// Headings are wide and heavy.
  TextStyle title(double size, {int weight = 760, Color? color, double wide = 118, double height = 1.12}) =>
      text(size, weight, color: color, height: height, wide: wide, track: -.018);

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Black or white, whichever reads better on [back].
Color inkOn(Color back) => back.computeLuminance() > .3 ? const Color(0xFF131313) : const Color(0xFFFFFFFF);

extension PaletteOf on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;

  /// The width of the screen for text of normal size: large text makes a phone narrower.
  double get room => MediaQuery.sizeOf(this).width / big;

  /// How much larger than normal the phone's text is, never below 1.
  double get big => (MediaQuery.textScalerOf(this).scale(16) / 16).clamp(1, 2);
}

ThemeData themeFor(Palette c) {
  final scheme = ColorScheme(
    brightness: c.night ? Brightness.dark : Brightness.light,
    primary: c.ink,
    onPrimary: c.page,
    secondary: c.ink,
    onSecondary: c.page,
    error: c.red,
    onError: c.page,
    surface: c.sheet,
    onSurface: c.ink,
    onSurfaceVariant: c.ink2,
    outline: c.line,
    outlineVariant: c.line,
  );
  return ThemeData(
    colorScheme: scheme,
    brightness: scheme.brightness,
    fontFamily: 'Mona',
    scaffoldBackgroundColor: c.page,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [c],
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.red,
      selectionColor: c.ink.withValues(alpha: .18),
      selectionHandleColor: c.red,
    ),
  );
}

/// The phone's own bars: light signs on something [dark], dark ones on something light.
SystemUiOverlayStyle barsOn({required bool dark}) {
  final signs = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: signs,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: signs,
    systemNavigationBarContrastEnforced: false,
  );
}
