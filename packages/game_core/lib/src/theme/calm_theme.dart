import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'rain_backdrop.dart';

/// The "calm dark mode" palette shared by every game.
///
/// Change a color here and every game picks it up. Widgets read it with
/// `CalmColors.of(context)`.
@immutable
class CalmColors extends ThemeExtension<CalmColors> {
  const CalmColors({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.gridLine,
    required this.boxLine,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.error,
  });

  /// Deep navy page background.
  final Color background;

  /// Cards, the board and other raised areas.
  final Color surface;

  /// Buttons and pressed / highlighted areas.
  final Color surfaceHigh;

  /// Thin lines (e.g. between Sudoku cells).
  final Color gridLine;

  /// Thicker lines (e.g. around Sudoku 3x3 boxes).
  final Color boxLine;

  /// Main soft off-white text.
  final Color text;

  /// Secondary text.
  final Color textMuted;

  /// The one gentle highlight color (selection, player digits, buttons).
  final Color accent;

  /// Muted coral used for mistakes.
  final Color error;

  static const calm = CalmColors(
    background: Color(0xFF0D1626),
    surface: Color(0xFF142034),
    surfaceHigh: Color(0xFF1C2B45),
    gridLine: Color(0xFF26375A),
    boxLine: Color(0xFF4B6290),
    text: Color(0xFFECE8E1),
    textMuted: Color(0xFF8D9AB4),
    accent: Color(0xFF7FCFC4),
    error: Color(0xFFE8918C),
  );

  /// Deep green with a soft leaf accent.
  static const forest = CalmColors(
    background: Color(0xFF0F1A16),
    surface: Color(0xFF15251F),
    surfaceHigh: Color(0xFF1E362D),
    gridLine: Color(0xFF2A4539),
    boxLine: Color(0xFF547D69),
    text: Color(0xFFEAE9E0),
    textMuted: Color(0xFF93A99C),
    accent: Color(0xFFB5D99C),
    error: Color(0xFFE8958C),
  );

  /// Evening plum with a lavender accent.
  static const dusk = CalmColors(
    background: Color(0xFF191325),
    surface: Color(0xFF221A33),
    surfaceHigh: Color(0xFF2F2545),
    gridLine: Color(0xFF3D3158),
    boxLine: Color(0xFF705E99),
    text: Color(0xFFEDE8F0),
    textMuted: Color(0xFFA79CB8),
    accent: Color(0xFFC8B0F0),
    error: Color(0xFFF0958F),
  );

  /// Warm charcoal with an amber glow.
  static const ember = CalmColors(
    background: Color(0xFF1B1513),
    surface: Color(0xFF261D1A),
    surfaceHigh: Color(0xFF362A25),
    gridLine: Color(0xFF483831),
    boxLine: Color(0xFF846656),
    text: Color(0xFFF1E9E0),
    textMuted: Color(0xFFB3A295),
    accent: Color(0xFFEBBE78),
    error: Color(0xFFF28B9B),
  );

  /// Tropical lagoon: teal water and a warm sun accent. Dark enough for
  /// the shared chrome, brighter than [calm]'s navy.
  static const lagoon = CalmColors(
    background: Color(0xFF063844),
    surface: Color(0xFF0A4C58),
    surfaceHigh: Color(0xFF12656F),
    gridLine: Color(0xFF1B8088),
    boxLine: Color(0xFF46C4C8),
    text: Color(0xFFF4FFFD),
    textMuted: Color(0xFFA9D6D8),
    accent: Color(0xFFFFD36A),
    error: Color(0xFFF08A7A),
  );

  /// A rainy day seen from indoors: soft blue-grey, with the board and
  /// the cards a shade darker than the window behind them, so that digits
  /// stand out at least as well as in [calm].
  static const rain = CalmColors(
    background: Color(0xFF26313C),
    surface: Color(0xFF19212A),
    surfaceHigh: Color(0xFF34424F),
    gridLine: Color(0xFF2F3B48),
    boxLine: Color(0xFF63778C),
    text: Color(0xFFF1F5F8),
    textMuted: Color(0xFFA9B6C3),
    accent: Color(0xFF8CCBF2),
    error: Color(0xFFF29A93),
  );

  static CalmColors of(BuildContext context) =>
      Theme.of(context).extension<CalmColors>() ?? calm;

  @override
  CalmColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceHigh,
    Color? gridLine,
    Color? boxLine,
    Color? text,
    Color? textMuted,
    Color? accent,
    Color? error,
  }) => CalmColors(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    gridLine: gridLine ?? this.gridLine,
    boxLine: boxLine ?? this.boxLine,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    accent: accent ?? this.accent,
    error: error ?? this.error,
  );

  List<Color> get _all => [
    background,
    surface,
    surfaceHigh,
    gridLine,
    boxLine,
    text,
    textMuted,
    accent,
    error,
  ];

  @override
  bool operator ==(Object other) =>
      other is CalmColors && listEquals(other._all, _all);

  @override
  int get hashCode => Object.hashAll(_all);

  @override
  CalmColors lerp(CalmColors? other, double t) {
    if (other == null) return this;
    return CalmColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      gridLine: Color.lerp(gridLine, other.gridLine, t)!,
      boxLine: Color.lerp(boxLine, other.boxLine, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

/// What a theme draws behind every page, if anything: rain on a window,
/// say. Pages built with `CalmScaffold` show it; the page's own cards,
/// boards and buttons are drawn over it.
///
/// Every theme carries one of these, most of them empty, so that changing
/// from a theme with a picture to one without leaves nothing behind.
@immutable
class CalmBackdrop extends ThemeExtension<CalmBackdrop> {
  const CalmBackdrop(this.builder);

  /// Builds the picture, or null for a plain page.
  final WidgetBuilder? builder;

  static const none = CalmBackdrop(null);

  static CalmBackdrop of(BuildContext context) =>
      Theme.of(context).extension<CalmBackdrop>() ?? none;

  @override
  CalmBackdrop copyWith({WidgetBuilder? builder}) =>
      CalmBackdrop(builder ?? this.builder);

  @override
  CalmBackdrop lerp(CalmBackdrop? other, double t) =>
      t < 0.5 ? this : other ?? none;
}

/// One look a player can pick: a name plus its colors.
@immutable
class CalmThemeOption {
  const CalmThemeOption({
    required this.id,
    required this.name,
    required this.colors,
    this.backdrop,
  });

  /// Saved in settings and named by rewards, so it must never change.
  final String id;
  final String name;
  final CalmColors colors;

  /// A picture behind every page (see [CalmBackdrop]). Most themes have
  /// none.
  final WidgetBuilder? backdrop;
}

/// Every look the games offer. All of them are calm and dark.
///
/// Which ones a player may use is decided elsewhere (the streak rewards
/// unlock them); this is only the list.
class CalmThemes {
  const CalmThemes._();

  /// Rain running down a window, behind the game.
  static const rain = CalmThemeOption(
    id: 'rain',
    name: 'Rainy',
    colors: CalmColors.rain,
    backdrop: RainBackdrop.build,
  );

  static const midnight = CalmThemeOption(
    id: 'midnight',
    name: 'Midnight',
    colors: CalmColors.calm,
  );
  static const forest = CalmThemeOption(
    id: 'forest',
    name: 'Forest',
    colors: CalmColors.forest,
  );
  static const dusk = CalmThemeOption(
    id: 'dusk',
    name: 'Dusk',
    colors: CalmColors.dusk,
  );
  static const ember = CalmThemeOption(
    id: 'ember',
    name: 'Ember',
    colors: CalmColors.ember,
  );

  /// Bright Caribbean water: Minefield's own look.
  static const lagoon = CalmThemeOption(
    id: 'lagoon',
    name: 'Lagoon',
    colors: CalmColors.lagoon,
  );

  /// The look a game starts with unless it says otherwise.
  static const standard = midnight;

  /// The looks the family shares. A game offers these unless it hands
  /// `GameServices` a list of its own; the first of a game's list is the
  /// look its players start with.
  static const all = [midnight, forest, dusk, ember];

  /// The list for a game whose own look is the rainy one: it comes first,
  /// and the shared ones stay on offer.
  static const rainy = [rain, midnight, forest, dusk, ember];

  /// Minefield: tropical water first, dusk kept as an evening accent.
  static const caribbean = [lagoon, midnight, forest, dusk, ember];

  static const _catalog = [rain, lagoon, midnight, forest, dusk, ember];

  /// The theme with [id], or the standard one if the id is unknown.
  static CalmThemeOption byId(String? id) =>
      _catalog.firstWhere((t) => t.id == id, orElse: () => standard);
}

/// Builds the app-wide [ThemeData] from [CalmColors].
class CalmTheme {
  const CalmTheme._();

  /// The [ThemeData] for one of the looks, with its backdrop if it has
  /// one.
  static ThemeData of(CalmThemeOption theme) =>
      build(theme.colors, theme.backdrop);

  static ThemeData build([
    CalmColors c = CalmColors.calm,
    WidgetBuilder? backdrop,
  ]) {
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: c.accent,
      onPrimary: c.background,
      primaryContainer: c.surfaceHigh,
      onPrimaryContainer: c.text,
      secondary: c.accent,
      onSecondary: c.background,
      secondaryContainer: c.surfaceHigh,
      onSecondaryContainer: c.text,
      error: c.error,
      onError: c.background,
      surface: c.surface,
      onSurface: c.text,
      surfaceContainerHighest: c.surfaceHigh,
      onSurfaceVariant: c.textMuted,
      outline: c.gridLine,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: Brightness.dark,
    );

    final text = base.textTheme.apply(bodyColor: c.text, displayColor: c.text);

    return base.copyWith(
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      extensions: [c, CalmBackdrop(backdrop)],
      textTheme: text.copyWith(
        headlineLarge: text.headlineLarge?.copyWith(
          fontWeight: FontWeight.w300,
          letterSpacing: 0.5,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.background,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: c.gridLine),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.background : c.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.surfaceHigh,
        ),
      ),
      dividerTheme: DividerThemeData(color: c.gridLine, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.surfaceHigh,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.surfaceHigh,
        contentTextStyle: TextStyle(color: c.text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
