import 'package:material_ui/material_ui.dart';

import '../services/game_services.dart';
import 'calm_theme.dart';

/// A row of color themes to choose from. Unlocked themes can be picked;
/// locked ones are dimmed and say which streak day unlocks them.
///
/// Reads and saves the choice through [GameServices] (`settings.themeId`),
/// and asks the streak rewards which themes are unlocked.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, this.themes});

  /// The themes on offer. Without a list, the game's own
  /// (`GameServices.themes`).
  final List<CalmThemeOption>? themes;

  @override
  Widget build(BuildContext context) {
    final services = GameServices.of(context);
    final themes = this.themes ?? services.themes;
    return ListenableBuilder(
      listenable: Listenable.merge([services.settings, services.rewards]),
      builder: (context, _) {
        final selected = services.theme.id;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < themes.length; i++) ...[
              // Five in a row leave less room between them than four.
              if (i > 0) SizedBox(width: themes.length > 4 ? 6 : 10),
              Expanded(
                child: _ThemeTile(
                  key: ValueKey('theme-${themes[i].id}'),
                  theme: themes[i],
                  selected: themes[i].id == selected,
                  unlockDay: services.rewards.isThemeUnlocked(themes[i].id)
                      ? null
                      : services.rewards.plan.unlockDayForTheme(themes[i].id),
                  onTap: () => _onTap(context, services, themes[i]),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  void _onTap(
    BuildContext context,
    GameServices services,
    CalmThemeOption theme,
  ) {
    if (services.rewards.isThemeUnlocked(theme.id)) {
      services.settings.setThemeId(theme.id);
      return;
    }
    final day = services.rewards.plan.unlockDayForTheme(theme.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${theme.name} unlocks with a $day-day daily streak.'),
        ),
      );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    super.key,
    required this.theme,
    required this.selected,
    required this.unlockDay,
    required this.onTap,
  });

  final CalmThemeOption theme;
  final bool selected;

  /// The streak day that unlocks it, or null if it can be used now.
  final int? unlockDay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CalmColors.of(context);
    final locked = unlockDay != null;
    final String state;
    if (locked) {
      state = 'locked, unlocks with a $unlockDay-day streak';
    } else {
      state = selected ? 'selected' : 'unlocked';
    }
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${theme.name} theme, $state',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? colors.accent : Colors.transparent,
                  width: 2,
                ),
              ),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Dimmed, but the colors still show what is coming.
                    Opacity(
                      opacity: locked ? 0.6 : 1,
                      child: _Swatch(theme.colors),
                    ),
                    if (locked)
                      Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surfaceHigh,
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 12,
                            color: colors.text,
                          ),
                        ),
                      ),
                    if (selected)
                      Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colors.accent,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: theme.colors.background,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                theme.name,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: locked ? colors.textMuted : colors.text,
                ),
              ),
            ),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                locked ? 'Day $unlockDay streak' : (selected ? 'In use' : ' '),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  color: selected ? colors.accent : colors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tiny preview of a theme: its background with a 3x3 board on it.
class _Swatch extends StatelessWidget {
  const _Swatch(this.colors);

  final CalmColors colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.boxLine),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (var r = 0; r < 3; r++)
              Expanded(
                child: Row(
                  children: [
                    for (var c = 0; c < 3; c++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            color: r == 1 && c == 1
                                ? colors.accent
                                : colors.surfaceHigh,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
