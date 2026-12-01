import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:material_ui/material_ui.dart';

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget app(Widget home, {GameServices? services}) {
  final s = services ?? GameServices.inMemory();
  return GameServicesScope(
    services: s,
    child: MaterialApp(
      theme: CalmTheme.build(),
      builder: (context, child) =>
          CalmTextScale(settings: s.settings, child: child!),
      home: home,
    ),
  );
}

const pages = [
  TutorialPage(
    title: 'One',
    body: 'First card',
    illustration: Icon(Icons.looks_one_rounded),
  ),
  TutorialPage(
    title: 'Two',
    body: 'Second card',
    illustration: Icon(Icons.looks_two_rounded),
  ),
  TutorialPage(
    title: 'Three',
    body: 'Third card',
    illustration: Icon(Icons.looks_3_rounded),
  ),
];

void main() {
  test('date formatting', () {
    final date = DateTime(2026, 11, 24);
    expect(monthName(11), 'November');
    expect(weekdayName(date), 'Tuesday');
    expect(shortDate(date), 'Nov 24');
    expect(longDate(date), 'Tuesday, Nov 24');
    expect(dayCount(1), '1 day');
    expect(dayCount(0), '0 days');
    expect(dayCount(12), '12 days');
  });

  group('ResultsCard', () {
    testWidgets('shows numbers, a badge and a note', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: ResultsCard(
              badge: 'New best time',
              note: 'Your best: 3:10',
              stats: [
                ResultStat(label: 'Time', value: '4:05', highlight: true),
                ResultStat(label: 'Mistakes', value: '1'),
                ResultStat(label: 'Hints', value: '0'),
                ResultStat(label: 'Day streak', value: '12'),
              ],
            ),
          ),
        ),
      );
      for (final text in [
        'New best time',
        'Your best: 3:10',
        'Time',
        '4:05',
        'Mistakes',
        'Day streak',
        '12',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      final colors = CalmColors.calm;
      expect(
        tester.widget<Text>(find.text('4:05')).style!.color,
        colors.accent,
      );
      expect(tester.widget<Text>(find.text('12')).style!.color, colors.text);
    });

    testWidgets('badge and note are optional', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: ResultsCard(
              stats: [ResultStat(label: 'Time', value: '4:05')],
            ),
          ),
        ),
      );
      expect(find.byType(ResultBadge), findsNothing);
      expect(find.text('4:05'), findsOneWidget);
    });
  });

  group('CalmConfetti', () {
    testWidgets('plays once and then stops', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: CalmConfetti())));
      expect(tester.binding.hasScheduledFrame, isTrue, reason: 'animating');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'finished');
    });

    testWidgets('stays still when the phone asks for less motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: app(const Scaffold(body: CalmConfetti())),
        ),
      );
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('lets taps through to what is underneath', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Stack(
              children: [
                Center(
                  child: FilledButton(
                    onPressed: () => taps++,
                    child: const Text('Under'),
                  ),
                ),
                const Positioned.fill(child: CalmConfetti()),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Under'));
      expect(taps, 1);
      await tester.pumpAndSettle();
    });
  });

  group('HowToPlayScreen', () {
    testWidgets('steps through the cards and finishes', (tester) async {
      usePhoneScreen(tester);
      var done = 0;
      await tester.pumpWidget(
        app(HowToPlayScreen(pages: pages, onDone: () => done++)),
      );
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Two'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Three'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(done, 0);

      await tester.tap(find.text('Start playing'));
      expect(done, 1);
    });

    testWidgets('cards can be swiped, forwards and back', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(
        app(HowToPlayScreen(pages: pages, onDone: () {})),
      );
      await tester.fling(find.text('One'), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('One'), findsNothing);

      await tester.fling(find.text('Two'), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
    });

    testWidgets('skip finishes straight away', (tester) async {
      usePhoneScreen(tester);
      var done = 0;
      await tester.pumpWidget(
        app(
          HowToPlayScreen(
            pages: pages,
            doneLabel: 'Got it',
            onDone: () => done++,
          ),
        ),
      );
      await tester.tap(find.text('Skip'));
      expect(done, 1);
    });
  });

  group('CalmTextScale', () {
    testWidgets('makes text bigger only when the setting is on', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      late BuildContext inner;
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              inner = context;
              return const Scaffold(body: Text('Hello'));
            },
          ),
          services: services,
        ),
      );
      double scaled() => MediaQuery.textScalerOf(inner).scale(10);

      expect(scaled(), 10);
      expect(CalmTextScale.isLarger(inner), isFalse);
      final before = tester.getSize(find.text('Hello'));

      await services.settings.setLargerText(true);
      await tester.pump();
      expect(scaled(), closeTo(12, 0.001));
      expect(CalmTextScale.isLarger(inner), isTrue);
      expect(
        tester.getSize(find.text('Hello')).height,
        greaterThan(before.height),
      );

      await services.settings.setLargerText(false);
      await tester.pump();
      expect(scaled(), 10);
    });

    testWidgets('builds on the phone setting but stops at a limit', (
      tester,
    ) async {
      final services = GameServices.inMemory();
      await services.settings.setLargerText(true);
      late BuildContext inner;
      Widget withPhoneScale(double scale) => MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: CalmTextScale(
          settings: services.settings,
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.pumpWidget(withPhoneScale(1.1));
      expect(MediaQuery.textScalerOf(inner).scale(10), closeTo(13.2, 0.001));

      await tester.pumpWidget(withPhoneScale(2));
      expect(MediaQuery.textScalerOf(inner).scale(10), closeTo(15, 0.001));
    });
  });

  group('streak calendar', () {
    testWidgets('MonthCalendar lays out the right days', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(
        app(
          Scaffold(
            body: MonthCalendar(
              year: 2026,
              month: 2,
              completedDays: const {1, 14},
              today: DateTime(2026, 2, 14, 9),
            ),
          ),
        ),
      );
      // February 2026 has 28 days and starts on a Sunday.
      expect(find.byKey(const ValueKey('calendar-day-28')), findsOneWidget);
      expect(find.byKey(const ValueKey('calendar-day-29')), findsNothing);
      final first = tester.getCenter(
        find.byKey(const ValueKey('calendar-day-1')),
      );
      final second = tester.getCenter(
        find.byKey(const ValueKey('calendar-day-2')),
      );
      expect(first.dx, greaterThan(second.dx), reason: 'Sunday is last');
      expect(second.dy, greaterThan(first.dy), reason: 'Monday starts a row');

      expect(find.bySemanticsLabel('1, solved'), findsOneWidget);
      expect(find.bySemanticsLabel('14, solved, today'), findsOneWidget);
      expect(find.bySemanticsLabel('15'), findsOneWidget);
    });

    testWidgets('screen shows streaks and moves between months', (
      tester,
    ) async {
      usePhoneScreen(tester);
      final services = GameServices.inMemory();
      for (final day in [
        DateTime(2026, 10, 30),
        DateTime(2026, 10, 31),
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 22),
        DateTime(2026, 11, 23),
      ]) {
        await services.streak.recordCompletion(day);
      }
      final today = DateTime(2026, 11, 24, 10);
      await tester.pumpWidget(
        app(DailyStreakScreen(today: today), services: services),
      );

      expect(find.text('Daily streak'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);
      Text figure(String label) => tester.widget<Text>(
        find
            .descendant(
              of: find
                  .ancestor(of: find.text(label), matching: find.byType(Column))
                  .first,
              matching: find.byType(Text),
            )
            .first,
      );
      expect(figure('Current streak').data, '2');
      expect(figure('Best streak').data, '3');
      expect(figure('Days solved').data, '5');
      expect(find.bySemanticsLabel('23, solved'), findsOneWidget);
      expect(find.bySemanticsLabel('24, today'), findsOneWidget);
      expect(
        find.text("Solve today's puzzle to keep your streak going."),
        findsOneWidget,
      );

      // Can't go into the future, but can go back to the first solved month.
      IconButton button(String tooltip) => tester.widget<IconButton>(
        find.widgetWithIcon(
          IconButton,
          tooltip == 'Next month'
              ? Icons.chevron_right_rounded
              : Icons.chevron_left_rounded,
        ),
      );
      expect(button('Next month').onPressed, isNull);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      expect(find.text('October 2026'), findsOneWidget);
      expect(find.bySemanticsLabel('31, solved'), findsOneWidget);
      expect(find.bySemanticsLabel('29'), findsOneWidget);
      expect(button('Previous month').onPressed, isNull);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pump();
      expect(find.text('November 2026'), findsOneWidget);

      // Solving today updates the screen live.
      await services.streak.recordCompletion(today);
      await tester.pump();
      expect(figure('Current streak').data, '3');
      expect(find.bySemanticsLabel('24, solved, today'), findsOneWidget);
      expect(
        find.text("Today's puzzle is solved. See you tomorrow."),
        findsOneWidget,
      );
    });
  });
}
