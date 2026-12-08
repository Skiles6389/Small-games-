import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

/// The pieces every game shares: the app shell and its screens, and the
/// rule that keeps two games in one browser from sharing settings.
void main() {
  void usePhoneScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  group('two games in the same browser storage', () {
    // Games on the same web site share one storage. A phone gives each
    // app its own, so this only matters on the web.
    GameServices first(MemoryStore store) =>
        GameServices.inMemory(gameId: 'sudoku', store: store);
    GameServices second(MemoryStore store) => GameServices.inMemory(
      gameId: 'minesweeper',
      store: store,
      ownSettings: true,
    );

    test('the second game does not inherit "tutorial seen"', () async {
      final store = MemoryStore();
      await first(store).settings.setTutorialSeen(true);
      expect(second(store).settings.tutorialSeen, isFalse);
      // And the other way round.
      await second(store).settings.setLargerText(true);
      expect(first(store).settings.largerText, isFalse);
      expect(first(store).settings.tutorialSeen, isTrue);
    });

    test('sound, theme and Remove Ads are kept apart too', () async {
      final store = MemoryStore();
      final a = first(store);
      final b = second(store);
      await a.settings.setSoundEnabled(true);
      await a.settings.setThemeId('forest');
      await a.purchases.buyRemoveAds();

      final reloaded = second(store);
      await reloaded.purchases.initialize();
      expect(reloaded.settings.soundEnabled, isFalse);
      expect(reloaded.settings.themeId, isNull);
      expect(reloaded.theme, CalmThemes.midnight);
      expect(reloaded.purchases.adsRemoved, isFalse);

      await b.purchases.buyRemoveAds();
      final again = second(store);
      await again.purchases.initialize();
      expect(again.purchases.adsRemoved, isTrue, reason: 'its own is kept');
    });

    test('the first game keeps the names its players already have', () async {
      final store = MemoryStore();
      await first(store).settings.setSoundEnabled(true);
      await first(store).purchases.buyRemoveAds();
      expect(store.getString('settings'), contains('"sound":true'));
      expect(store.getString('purchases.removeAds'), 'true');

      await second(store).settings.setSoundEnabled(true);
      await second(store).purchases.buyRemoveAds();
      expect(store.getString('minesweeper.settings'), contains('"sound":true'));
      expect(store.getString('minesweeper.purchases.removeAds'), 'true');
    });

    test('saves, stats, streaks and rewards were always per game', () async {
      final store = MemoryStore();
      final a = first(store);
      final b = second(store);
      final day = DateTime(2026, 12, 3);
      await a.completeDaily(day);
      await a.stats.recordStart('easy');
      await a.saveSlot('current').save({'version': 1});
      expect(second(store).streak.isCompleted(day), isFalse);
      expect(second(store).stats.statsFor('easy').played, 0);
      expect(b.saveSlot('current').load(), isNull);
    });
  });

  group('explosion feedback', () {
    test('a heavy thump and the boom, each behind its setting', () async {
      final services = GameServices.inMemory();
      final haptics = services.feedback.haptics as RecordingHaptics;
      final sounds = services.feedback.sounds as RecordingSoundPlayer;
      services.feedback.play(FeedbackEvent.explode);
      expect(haptics.played, [FeedbackEvent.explode]);
      expect(sounds.played, isEmpty, reason: 'sound starts off');

      await services.settings.setSoundEnabled(true);
      await services.settings.setHapticsEnabled(false);
      services.feedback.play(FeedbackEvent.explode);
      expect(haptics.played, hasLength(1));
      expect(sounds.played, [GameSounds.boom]);
      expect(GameSounds.all, contains(GameSounds.boom));
    });
  });

  group('a game\'s own sounds', () {
    test('replace the shared sound for a moment, and only that one', () async {
      final services = GameServices.inMemory(
        feedbackSounds: const {
          FeedbackEvent.place: GameSounds.place,
          FeedbackEvent.complete: GameSounds.horn,
        },
      );
      await services.settings.setSoundEnabled(true);
      final sounds = services.feedback.sounds as RecordingSoundPlayer;
      services.feedback.play(FeedbackEvent.complete);
      services.feedback.play(FeedbackEvent.place);
      services.feedback.play(FeedbackEvent.error);
      expect(sounds.played, [GameSounds.horn, GameSounds.place]);
      expect(GameSounds.all, contains(GameSounds.horn));

      // Without a say, a game gets the shared set.
      final plain = GameServices.inMemory();
      await plain.settings.setSoundEnabled(true);
      plain.feedback.play(FeedbackEvent.complete);
      expect((plain.feedback.sounds as RecordingSoundPlayer).played, [
        GameSounds.complete,
      ]);
    });
  });

  group('CalmGameApp', () {
    const pages = [
      TutorialPage(
        title: 'Card one',
        body: 'First.',
        illustration: SizedBox(width: 40, height: 40),
      ),
      TutorialPage(
        title: 'Card two',
        body: 'Second.',
        illustration: SizedBox(width: 40, height: 40),
      ),
    ];

    Widget app(GameServices services, {WidgetBuilder? surround}) => CalmGameApp(
      services: services,
      title: 'Test game',
      tutorialPages: pages,
      clock: () => DateTime(2026, 12, 3),
      surroundBuilder: surround,
      homeBuilder: (context, clock) => Scaffold(
        body: Center(child: Text('Home on ${DailyPuzzle.dateKey(clock())}')),
      ),
    );

    testWidgets('shows the tutorial once, then the home screen', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      expect(find.text('Card one'), findsOneWidget);
      expect(find.textContaining('Home on'), findsNothing);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start playing'));
      await tester.pumpAndSettle();
      expect(find.text('Home on 2026-12-03'), findsOneWidget);
      expect(services.settings.tutorialSeen, isTrue);

      // The next launch goes straight home.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      expect(find.text('Card one'), findsNothing);
      expect(find.text('Home on 2026-12-03'), findsOneWidget);
    });

    testWidgets('Reduce motion reaches every widget, like the phone setting', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await services.settings.setTutorialSeen(true);
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      bool reduced() => MediaQuery.disableAnimationsOf(
        tester.element(find.textContaining('Home on')),
      );
      expect(services.settings.reduceMotion, isFalse, reason: 'off to start');
      expect(reduced(), isFalse);
      await services.settings.setReduceMotion(true);
      await tester.pumpAndSettle();
      expect(reduced(), isTrue);
      await services.settings.setReduceMotion(false);
      await tester.pumpAndSettle();
      expect(reduced(), isFalse);

      // The phone's own setting is respected whatever ours says.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpAndSettle();
      expect(reduced(), isTrue);
    });

    testWidgets('follows the color theme the player picked', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await services.settings.setTutorialSeen(true);
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      Color background() =>
          CalmColors.of(tester.element(find.textContaining('Home on')))
              .background;
      expect(background(), CalmColors.calm.background);
      // A locked theme is ignored.
      await services.settings.setThemeId('forest');
      await tester.pumpAndSettle();
      expect(background(), CalmColors.calm.background);
    });

    testWidgets('a surround fills the window behind the column, and is told '
        'about Reduce motion', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final services = GameServices.inMemory();
      await services.settings.setTutorialSeen(true);
      await services.settings.setReduceMotion(true);
      bool? still;
      await tester.pumpWidget(
        app(
          services,
          surround: (context) {
            still = MediaQuery.disableAnimationsOf(context);
            return const ColoredBox(
              key: Key('surround'),
              color: Color(0xFF123456),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const Key('surround'))),
        const Rect.fromLTWH(0, 0, 1280, 800),
      );
      expect(still, isTrue);
      // The column sits in the middle, on top of it, and still takes taps.
      final column = tester.getRect(find.byType(Scaffold));
      expect(column.width, CalmGameApp.columnWidth);
      expect(column.center.dx, 640);
      expect(find.textContaining('Home on').hitTestable(), findsOneWidget);

      // Without one the column is all there is.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(services));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('surround')), findsNothing);
      expect(tester.getRect(find.byType(Scaffold)).width, 520);
    });
  });

  group('GameHomeScreen', () {
    testWidgets('shows what the game gives it and runs its actions', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      final today = DateTime(2026, 12, 3, 10);
      final calls = <String>[];
      String? saved;
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(CalmColors.calm),
            home: GameHomeScreen(
              clock: () => today,
              title: 'Test game',
              tagline: 'A test of a game',
              logo: const SizedBox(width: 40, height: 40),
              statsBuilder: (_) => const Scaffold(body: Text('stats here')),
              settingsBuilder: (_) => const Scaffold(body: Text('settings')),
              dailyTitle: 'Daily test',
              dailyDoneText: 'Done for today',
              dailyInProgressSeconds: (_, _) => null,
              onOpenDaily: (_, day) async =>
                  calls.add('daily ${DailyPuzzle.dateKey(day)}'),
              savedGameSummary: (_) => saved,
              onContinue: (_) async => calls.add('continue'),
              onNewGame: (_) async {
                calls.add('new');
                saved = 'Easy  1:05';
              },
            ),
          ),
        ),
      );
      expect(find.text('Test game'), findsOneWidget);
      expect(find.text('A test of a game'), findsOneWidget);
      expect(find.text('Daily test'), findsOneWidget);
      expect(find.text('Thursday, Dec 3'), findsOneWidget);
      expect(find.textContaining('Continue'), findsNothing);

      await tester.tap(find.text('New game'));
      await tester.pumpAndSettle();
      // Coming back from a game refreshes "Continue".
      expect(find.text('Continue  ·  Easy  1:05'), findsOneWidget);
      await tester.tap(find.textContaining('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daily test'));
      await tester.pumpAndSettle();
      expect(calls, ['new', 'continue', 'daily 2026-12-03']);

      // Once today's game is won the card says so and opens the calendar.
      await services.completeDaily(today);
      await tester.pumpAndSettle();
      expect(find.text('Done for today'), findsOneWidget);
      await tester.tap(find.text('Daily test'));
      await tester.pumpAndSettle();
      expect(calls, hasLength(3), reason: 'a finished daily is not replayed');
      expect(find.byType(DailyStreakScreen), findsOneWidget);
    });

    testWidgets('a game can show its name in its own lettering', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(CalmColors.calm),
            home: GameHomeScreen(
              clock: () => DateTime(2026, 12, 3),
              title: 'Plain title',
              tagline: 'Plain tagline',
              heading: const Text('OWN LETTERING'),
              logo: const SizedBox(width: 40, height: 40),
              statsBuilder: (_) => const SizedBox(),
              settingsBuilder: (_) => const SizedBox(),
              dailyInProgressSeconds: (_, _) => null,
              onOpenDaily: (_, _) async {},
              savedGameSummary: (_) => null,
              onContinue: (_) async {},
              onNewGame: (_) async {},
            ),
          ),
        ),
      );
      expect(find.text('OWN LETTERING'), findsOneWidget);
      expect(find.text('Plain title'), findsNothing);
      expect(find.text('Plain tagline'), findsNothing);
    });

    testWidgets('the difficulty sheet has one dot per level', (tester) async {
      usePhoneScreen(tester);
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(CalmColors.calm),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  picked = await showDifficultySheet(
                    context,
                    choices: const [
                      DifficultyChoice(value: 'a', label: 'Low', blurb: 'One'),
                      DifficultyChoice(value: 'b', label: 'Mid', blurb: 'Two'),
                      DifficultyChoice(value: 'c', label: 'Top', blurb: 'Six'),
                    ],
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Choose difficulty'), findsOneWidget);
      expect(find.byType(CircleAvatar), findsNWidgets(9));
      final accent = CalmColors.calm.accent;
      final lit = tester
          .widgetList<CircleAvatar>(find.byType(CircleAvatar))
          .where((dot) => dot.backgroundColor == accent);
      expect(lit, hasLength(1 + 2 + 3));
      await tester.tap(find.text('Mid'));
      await tester.pumpAndSettle();
      expect(picked, 'b');
    });
  });

  group('GameSettingsScreen', () {
    Future<void> open(
      WidgetTester tester,
      GameServices services, {
      List<Widget> Function(BuildContext)? gameplay,
    }) async {
      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(CalmColors.calm),
            home: GameSettingsScreen(
              onHowToPlay: (_) {},
              howToPlaySubtitle: 'Three cards',
              adsRemovedMessage: 'Thanks from the test game.',
              gameplay: gameplay,
            ),
          ),
        ),
      );
    }

    testWidgets('has the shared sections and no "Gameplay" by default', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await open(tester, services);
      for (final heading in ['APPEARANCE', 'FEEDBACK', 'ACCESSIBILITY']) {
        expect(find.text(heading), findsOneWidget);
      }
      expect(find.text('GAMEPLAY'), findsNothing);
      await tester.tap(find.text('Larger text'));
      await tester.pump();
      expect(services.settings.largerText, isTrue);

      await tester.scrollUntilVisible(find.text('Remove ads'), 200);
      expect(find.text('Three cards'), findsOneWidget);
      await tester.tap(find.text('Remove ads'));
      await tester.pumpAndSettle();
      expect(find.text('Thanks from the test game.'), findsOneWidget);
    });

    testWidgets('"Reduce motion" is offered only by games that ask for it', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await open(tester, services);
      await tester.scrollUntilVisible(find.text('How to play'), 200);
      expect(find.text('Reduce motion'), findsNothing);

      await tester.pumpWidget(
        GameServicesScope(
          services: services,
          child: MaterialApp(
            theme: CalmTheme.build(CalmColors.calm),
            home: GameSettingsScreen(
              onHowToPlay: (_) {},
              howToPlaySubtitle: 'Three cards',
              adsRemovedMessage: 'Thanks.',
              reduceMotionToggle: true,
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('Reduce motion'), 200);
      await tester.tap(find.text('Reduce motion'));
      await tester.pump();
      expect(services.settings.reduceMotion, isTrue);
    });

    testWidgets('a game can add its own switches', (tester) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      await open(
        tester,
        services,
        gameplay: (context) {
          final settings = GameServices.of(context).settings;
          return [
            SettingsToggle(
              title: 'Extra rule',
              subtitle: 'Only in this game',
              value: settings.getBool('test.extra', defaultValue: false),
              onChanged: (on) => settings.setBool('test.extra', on),
            ),
          ];
        },
      );
      expect(find.text('GAMEPLAY'), findsOneWidget);
      await tester.tap(find.text('Extra rule'));
      await tester.pump();
      expect(
        services.settings.getBool('test.extra', defaultValue: false),
        isTrue,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).value,
        isTrue,
      );
    });
  });

  group('GameOverPanel', () {
    const texts = GameOverTexts(
      title: 'Game over',
      offerWithVideo: 'Watch to carry on.',
      offerWithoutVideo: 'Carry on for free.',
      limit: 'One per game',
      used: 'Used. Restart or start a new one.',
      usedNoNewGame: 'Used. Restart.',
      restart: 'Restart',
    );

    Future<List<String>> show(
      WidgetTester tester, {
      required bool canUseExtraLife,
      bool needsVideo = true,
      bool withNewGame = true,
      String? note,
      Widget? illustration,
      double height = 340,
    }) async {
      final taps = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(CalmColors.calm),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                height: height,
                child: BoardCover(
                  visible: true,
                  child: GameOverPanel(
                    texts: texts,
                    illustration: illustration,
                    canUseExtraLife: canUseExtraLife,
                    needsVideo: needsVideo,
                    note: note,
                    onExtraLife: () => taps.add('life'),
                    onRestart: () => taps.add('restart'),
                    onNewGame: withNewGame ? () => taps.add('new') : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return taps;
    }

    testWidgets('shows a picture only where it does not crowd the buttons', (
      tester,
    ) async {
      const picture = SizedBox(key: ValueKey('wreck'), width: 90, height: 48);
      bool buttonsInView() {
        final panel = tester.getRect(find.byType(GameOverPanel));
        return ['extra-life', 'restart-puzzle', 'new-game'].every((key) {
          final button = tester.getRect(find.byKey(ValueKey(key)));
          return button.top >= panel.top && button.bottom <= panel.bottom;
        });
      }

      double pictureHeight() =>
          tester.getSize(find.byKey(OverlayPanel.pictureKey)).height;
      Future<void> showAt(double height, {String? note}) => show(
        tester,
        canUseExtraLife: true,
        note: note,
        illustration: picture,
        height: height,
      );

      // Room to spare: the picture sits above the title, and the whole
      // card is still centered.
      await showAt(480);
      expect(pictureHeight(), 48 + 10);
      final panel = tester.getRect(find.byType(GameOverPanel));
      final wreck = tester.getRect(find.byKey(const ValueKey('wreck')));
      final title = tester.getRect(find.text('Game over'));
      expect(wreck.bottom, lessThan(title.top));
      expect(
        wreck.top - panel.top,
        closeTo(
          panel.bottom -
              tester.getRect(find.byKey(const ValueKey('new-game'))).bottom,
          1,
        ),
      );
      expect(buttonsInView(), isTrue);

      // The text and buttons alone, measured without a picture.
      await show(tester, canUseExtraLife: true, height: 480);
      final needed =
          tester.getRect(find.byKey(const ValueKey('new-game'))).bottom -
          tester.getRect(find.text('Game over')).top +
          2 * 16 +
          2 * 2;

      // Exactly enough for both, and one point short of it.
      await showAt(needed + 58);
      expect(pictureHeight(), 58);
      expect(buttonsInView(), isTrue);
      await showAt(needed + 57);
      expect(pictureHeight(), 0);
      expect(buttonsInView(), isTrue);
      await showAt(needed);
      expect(pictureHeight(), 0);
      expect(buttonsInView(), isTrue);

      // A longer message needs the room the picture had.
      await showAt(needed + 58, note: 'No video is ready yet. Try again.');
      expect(pictureHeight(), 0);
      expect(buttonsInView(), isTrue);

      // Too low even for the buttons: they scroll, as they do without one.
      await showAt(140);
      expect(pictureHeight(), 0);
      expect(tester.takeException(), isNull);
      expect(buttonsInView(), isFalse);
      await tester.drag(find.byType(GameOverPanel), const Offset(0, -300));
      await tester.pump();
      expect(
        tester.getRect(find.byKey(const ValueKey('new-game'))).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(GameOverPanel)).bottom),
      );
    });

    testWidgets('a hidden picture cannot be tapped or read out', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      final picture = Semantics(
        label: 'The wreck',
        child: GestureDetector(
          onTap: () => taps++,
          child: const ColoredBox(
            color: Color(0xFFAA0000),
            child: SizedBox(key: ValueKey('wreck'), width: 90, height: 48),
          ),
        ),
      );
      await show(
        tester,
        canUseExtraLife: true,
        illustration: picture,
        height: 480,
      );
      expect(find.semantics.byLabel('The wreck'), findsOne);
      await tester.tap(find.byKey(const ValueKey('wreck')));
      expect(taps, 1);

      await show(
        tester,
        canUseExtraLife: true,
        illustration: picture,
        height: 300,
      );
      expect(find.semantics.byLabel('The wreck'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('wreck')),
        warnIfMissed: false,
      );
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets('offers the video first, with restart and new game', (
      tester,
    ) async {
      final taps = await show(tester, canUseExtraLife: true, note: 'Not yet.');
      expect(find.text('Game over'), findsOneWidget);
      expect(find.text('Watch to carry on.'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsOneWidget);
      expect(find.text('One per game'), findsOneWidget);
      expect(find.text('Not yet.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('extra-life')));
      await tester.tap(find.byKey(const ValueKey('restart-puzzle')));
      await tester.tap(find.byKey(const ValueKey('new-game')));
      expect(taps, ['life', 'restart', 'new']);
    });

    testWidgets('needs no video once ads are removed', (tester) async {
      await show(tester, canUseExtraLife: true, needsVideo: false);
      expect(find.text('Carry on for free.'), findsOneWidget);
      expect(find.text('Use your extra life'), findsOneWidget);
      expect(find.text('Watch a video for an extra life'), findsNothing);
    });

    testWidgets('once the life is used only restart and new game remain', (
      tester,
    ) async {
      await show(tester, canUseExtraLife: false);
      expect(find.text('Used. Restart or start a new one.'), findsOneWidget);
      expect(find.byKey(const ValueKey('extra-life')), findsNothing);
      expect(find.byKey(const ValueKey('new-game')), findsOneWidget);

      await show(tester, canUseExtraLife: false, withNewGame: false);
      expect(find.text('Used. Restart.'), findsOneWidget);
      expect(find.byKey(const ValueKey('new-game')), findsNothing);
    });

    test('the refusal says why no life was given', () {
      expect(
        extraLifeRefusal(RewardedAdResult.unavailable),
        contains('No video is available'),
      );
      expect(
        extraLifeRefusal(RewardedAdResult.dismissed),
        contains('has to play to the end'),
      );
    });
  });

  group('WinCelebrationScreen', () {
    Future<void> showWin(WidgetTester tester, {Widget? picture}) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(
        GameServicesScope(
          services: GameServices.inMemory(),
          child: MaterialApp(
            theme: CalmTheme.build(CalmColors.calm),
            home: WinCelebrationScreen(
              title: 'Done',
              subtitle: 'Well played',
              stats: const [ResultStat(label: 'Time', value: '1:00')],
              primaryLabel: 'Again',
              onPrimary: (_) {},
              isDaily: false,
              today: DateTime(2026, 12, 3),
              icon: Icons.anchor_rounded,
              picture: picture,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the badge unless the game brings a picture', (
      tester,
    ) async {
      await showWin(tester);
      expect(find.byIcon(Icons.anchor_rounded), findsOneWidget);

      await showWin(
        tester,
        picture: const SizedBox(key: ValueKey('own'), width: 300, height: 150),
      );
      expect(find.byKey(const ValueKey('own')), findsOneWidget);
      expect(find.byIcon(Icons.anchor_rounded), findsNothing);
      expect(find.text('Done'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('RoundActionButton', () {
    testWidgets('can be given one clear name for screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: CalmTheme.build(CalmColors.calm),
          home: Scaffold(
            body: Row(
              children: [
                RoundActionButton(
                  icon: Icons.flag_rounded,
                  label: 'Mark',
                  tooltip: 'Taps mark a tile',
                  badge: const ActionBadge(text: 'ON', filled: true),
                  semanticLabel: 'Mark mode, on',
                  active: true,
                  onTap: () => taps++,
                ),
                RoundActionButton(
                  icon: Icons.undo_rounded,
                  label: 'Undo',
                  enabled: false,
                  onTap: () => taps++,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.semantics.byLabel('Mark mode, on'), findsOne);
      await tester.tap(find.text('Mark'));
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      expect(taps, 1, reason: 'a disabled button does nothing');
      expect(ActionBadge.forHint(needsAd: false, freeHints: 3), isNull);
      semantics.dispose();
    });
  });
}
