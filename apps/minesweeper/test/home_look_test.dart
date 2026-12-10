import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minesweeper/app.dart';
import 'package:minesweeper/branding.dart';
import 'package:minesweeper/engine/board_generator.dart';
import 'package:minesweeper/widgets/hero_sea.dart';

void main() {
  Future<GameServices> player() async {
    final services = GameServices.inMemory(
      gameId: MineBoardGenerator.gameId,
      ownSettings: true,
      themes: CalmThemes.caribbean,
    );
    await services.settings.setTutorialSeen(true);
    return services;
  }

  test('the default look is tropical lagoon, not navy', () {
    expect(CalmThemes.caribbean.first, CalmThemes.lagoon);
    expect(
      CalmColors.lagoon.background.b,
      greaterThan(CalmColors.lagoon.background.r),
    );
    expect(
      CalmColors.lagoon.background.computeLuminance(),
      greaterThan(CalmColors.calm.background.computeLuminance()),
    );
  });

  testWidgets('the home sea fills the screen behind the title and New game', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      MinefieldApp(
        services: await player(),
        clock: () => DateTime(2026, 12, 10),
      ),
    );
    await tester.pumpAndSettle();

    final sea = tester.getRect(find.byType(HeroSea));
    expect(sea.width, 440);
    expect(sea.height, 956);
    expect(sea.top, 0);
    expect(sea.left, 0);
    expect(tester.widget<HeroSea>(find.byType(HeroSea)).framed, isFalse);
    expect(tester.widget<HeroSea>(find.byType(HeroSea)).fill, isTrue);

    expect(find.text(gameTitle.toUpperCase()), findsOneWidget);
    expect(find.text(gameSubtitle.toUpperCase()), findsOneWidget);
    expect(find.text('New game'), findsOneWidget);

    final title = tester.getRect(find.text(gameTitle.toUpperCase()));
    expect(title.overlaps(sea), isTrue);
    expect(title.center.dy, lessThan(sea.height * 0.35));
  });
}
