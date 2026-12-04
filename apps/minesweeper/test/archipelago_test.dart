import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:minesweeper/scenery/archipelago.dart';

/// A game screen of [size]: a strip for the ad, the counter, a board of
/// [board] in the middle of what is left, the goal line and the buttons.
List<Rect> gameLayout(Size size, Size board) {
  const top = 120.0;
  final bottom = size.height - 112;
  return [
    Rect.fromLTWH(0, 0, size.width, 72),
    Rect.fromLTWH(0, 72, size.width, 48),
    Rect.fromCenter(
      center: Offset(size.width / 2, (top + bottom) / 2),
      width: board.width,
      height: board.height,
    ),
    Rect.fromLTWH(0, bottom, size.width, 44),
    Rect.fromLTWH(0, bottom + 44, size.width, 60),
  ];
}

const phoneSpill = EdgeInsets.fromLTRB(60, 0, 60, 60);

void main() {
  group('Archipelago.freeRects', () {
    test('finds the four stretches round a block in the middle', () {
      const domain = Rect.fromLTWH(0, 0, 100, 100);
      final free = Archipelago.freeRects(domain, [
        const Rect.fromLTRB(40, 40, 60, 60),
      ]);
      expect(free.toSet(), {
        const Rect.fromLTRB(0, 0, 100, 40),
        const Rect.fromLTRB(0, 60, 100, 100),
        const Rect.fromLTRB(0, 0, 40, 100),
        const Rect.fromLTRB(60, 0, 100, 100),
      });
    });

    test('is the whole place when nothing is in the way, and nothing when '
        'everything is', () {
      const domain = Rect.fromLTWH(0, 0, 100, 100);
      expect(Archipelago.freeRects(domain, const []), [domain]);
      expect(Archipelago.freeRects(domain, [domain.inflate(5)]), isEmpty);
    });

    test('every stretch is clear of every block, and as big as it can be', () {
      final random = SeededRandom(5);
      for (var round = 0; round < 40; round++) {
        const domain = Rect.fromLTWH(-20, -10, 400, 700);
        final blocks = [
          for (var k = 0; k < 1 + random.nextInt(6); k++)
            Rect.fromLTWH(
              random.nextDouble() * 360 - 20,
              random.nextDouble() * 650 - 10,
              20 + random.nextDouble() * 300,
              10 + random.nextDouble() * 200,
            ),
        ];
        final free = Archipelago.freeRects(domain, blocks);
        for (final rect in free) {
          expect(blocks.any(rect.overlaps), isFalse);
          expect(
            rect.left >= domain.left && rect.right <= domain.right,
            isTrue,
          );
          expect(
            rect.top >= domain.top && rect.bottom <= domain.bottom,
            isTrue,
          );
          // None is inside another.
          expect(
            free.where(
              (other) =>
                  other != rect &&
                  other.left <= rect.left &&
                  other.top <= rect.top &&
                  other.right >= rect.right &&
                  other.bottom >= rect.bottom,
            ),
            isEmpty,
          );
        }
      }
    });
  });

  group('Archipelago.plan', () {
    const screens = [
      Size(390, 788),
      Size(320, 512),
      Size(360, 584),
      Size(430, 876),
      Size(390, 608),
      Size(520, 744),
      Size(844, 334),
      Size(1280, 744),
    ];

    /// Every layout the checks below run over: each screen with a small,
    /// a middling and a big board, for a few seeds.
    Iterable<(Size, List<Rect>, int)> cases() sync* {
      for (final size in screens) {
        for (final share in const [0.55, 0.8, 1.0]) {
          final room = Size(size.width - 24, size.height - 232);
          final side = math.max(
            40.0,
            math.min(room.width, room.height) * share,
          );
          for (final seed in const [1, 77, 4242]) {
            yield (
              size,
              gameLayout(size, Size(side, math.min(room.height, side * 1.3))),
              seed,
            );
          }
        }
      }
    }

    test('no island, lagoon or gull is ever over anything kept clear', () {
      var islands = 0;
      for (final (size, keep, seed) in cases()) {
        final plan = Archipelago.plan(
          size: size,
          keepClear: keep,
          seed: seed,
          spill: phoneSpill,
        );
        islands += plan.islets.length;
        for (final islet in plan.islets) {
          for (final rect in keep) {
            expect(
              islet.bounds.overlaps(rect),
              isFalse,
              reason: '$size seed $seed: ${islet.bounds} over $rect',
            );
            // And there is water between them.
            expect(
              islet.bounds.overlaps(rect.inflate(Archipelago.margin - 0.01)),
              isFalse,
            );
          }
        }
        for (final gull in plan.gulls) {
          for (var time = 0.0; time < 60; time += 0.7) {
            final at = gull.at(time).position;
            final wings = Rect.fromCircle(center: at, radius: gull.span);
            expect(keep.any(wings.overlaps), isFalse, reason: '$size $seed');
          }
        }
      }
      expect(islands, greaterThan(200), reason: 'the checks had work to do');
    });

    test('everything an island is made of stays inside its own bounds', () {
      for (final (size, keep, seed) in cases()) {
        final plan = Archipelago.plan(
          size: size,
          keepClear: keep,
          seed: seed,
          spill: phoneSpill,
        );
        for (final islet in plan.islets) {
          final room = islet.bounds.inflate(0.5);
          bool inside(Rect rect) =>
              rect.left >= room.left &&
              rect.top >= room.top &&
              rect.right <= room.right &&
              rect.bottom <= room.bottom;
          // The lagoon's outer edge, and the land with the surf at its
          // furthest and the dock at its longest.
          expect(
            inside(
              islet
                  .outline(islet.reachX, islet.reachY, wobble: 0.3)
                  .getBounds(),
            ),
            isTrue,
          );
          expect(
            inside(
              islet.outline(islet.landX * 1.24, islet.landY * 1.24).getBounds(),
            ),
            isTrue,
            reason: 'land share ${islet.landShare}',
          );
          expect(islet.landShare, inInclusiveRange(0.6, 0.8));
        }
      }
    });

    test('islands keep apart, stay in view and are not too many', () {
      for (final (size, keep, seed) in cases()) {
        final plan = Archipelago.plan(
          size: size,
          keepClear: keep,
          seed: seed,
          spill: phoneSpill,
        );
        final screen = Offset.zero & size;
        expect(plan.islets.length, lessThanOrEqualTo(Archipelago.most));
        for (final islet in plan.islets) {
          expect(screen.overlaps(islet.bounds), isTrue);
          expect(
            screen.inflate(60).contains(islet.bounds.topLeft) &&
                screen.inflate(60).contains(islet.bounds.bottomRight),
            isTrue,
          );
          expect(
            math.min(islet.reachX, islet.reachY),
            greaterThanOrEqualTo(Archipelago.smallestReach),
          );
          // Land does not run into another island's land.
          final land = Rect.fromCenter(
            center: islet.center,
            width: islet.landX * 2,
            height: islet.landY * 2,
          );
          for (final other in plan.islets) {
            if (other == islet) continue;
            final otherLand = Rect.fromCenter(
              center: other.center,
              width: other.landX * 2,
              height: other.landY * 2,
            );
            expect(land.overlaps(otherLand), isFalse, reason: '$size $seed');
          }
        }
      }
    });

    test('never runs off an edge it was not allowed to', () {
      for (final (size, keep, seed) in cases()) {
        final plan = Archipelago.plan(size: size, keepClear: keep, seed: seed);
        final screen = (Offset.zero & size).inflate(0.01);
        for (final islet in plan.islets) {
          expect(
            screen.contains(islet.bounds.topLeft) &&
                screen.contains(islet.bounds.bottomRight),
            isTrue,
            reason: '$size $seed ${islet.bounds}',
          );
        }
      }
    });

    test('a phone with room above and below the board has islands in both, '
        'and one with a lighthouse', () {
      const size = Size(390, 788);
      final keep = gameLayout(size, const Size(310, 310));
      final board = keep[2];
      for (final seed in const [1, 2, 3, 4, 5, 6, 7, 8]) {
        final plan = Archipelago.plan(
          size: size,
          keepClear: keep,
          seed: seed,
          spill: phoneSpill,
        );
        expect(
          plan.islets.where((i) => i.center.dy < board.top),
          isNotEmpty,
          reason: 'seed $seed',
        );
        expect(
          plan.islets.where((i) => i.center.dy > board.bottom),
          isNotEmpty,
          reason: 'seed $seed',
        );
        expect(
          plan.islets.where((i) => i.feature == IsletFeature.lighthouse),
          hasLength(1),
          reason: 'seed $seed',
        );
        expect(plan.gulls, isNotEmpty);
      }
    });

    test('there is nothing where there is no room', () {
      const size = Size(320, 512);
      final plan = Archipelago.plan(
        size: size,
        keepClear: [const Rect.fromLTWH(6, 0, 308, 512)],
        seed: 9,
        spill: phoneSpill,
      );
      expect(plan.islets, isEmpty);
      expect(plan.gulls, isEmpty);
      expect(
        Archipelago.plan(size: Size.zero, keepClear: const [], seed: 1).islets,
        isEmpty,
      );
    });

    String describe(Archipelago plan) => [
      for (final islet in plan.islets)
        '${islet.center} ${islet.reachX} ${islet.reachY} ${islet.seed} '
            '${islet.feature} ${islet.chance(1)} ${islet.landShare}',
      for (final gull in plan.gulls)
        '${gull.center} ${gull.start} ${gull.span}',
    ].join('\n');

    test('the same board on the same screen always has the same islands', () {
      const size = Size(390, 788);
      final keep = gameLayout(size, const Size(310, 310));
      Archipelago plan(int seed) => Archipelago.plan(
        size: size,
        keepClear: keep,
        seed: seed,
        spill: phoneSpill,
      );
      expect(describe(plan(2026)), describe(plan(2026)));
      expect(describe(plan(2026)), isNot(describe(plan(2027))));
      // Pinned, so that a change to how islands are placed (which would
      // change everybody's scenery for a board) does not go unnoticed, and
      // so that a browser and a phone are seen to agree.
      final pinned = plan(2026);
      expect(pinned.islets, hasLength(pinnedIslands));
      expect(pinned.islets.first.center.dx.toStringAsFixed(3), pinnedFirstX);
      expect(pinned.islets.first.chance(3).toStringAsFixed(6), pinnedChance);
    });
  });
}

const pinnedIslands = 4;
const pinnedFirstX = '165.459';
const pinnedChance = '0.043205';
