import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:solitaire/engine/card.dart';
import 'package:solitaire/engine/klondike.dart';
import 'package:solitaire/game/game_controller.dart';

void main() {
  late GameServices services;

  setUp(() {
    services = GameServices.inMemory(gameId: KlondikeGame.gameId, ownSettings: true);
  });

  test('new game saves and resume restores', () async {
    final c = await GameController.newGame(services, seed: 11, drawMode: DrawMode.one);
    c.game.tapStock();
    await c.save();
    c.dispose();

    final resumed = GameController.resume(services);
    expect(resumed, isNotNull);
    expect(resumed!.game.seed, 11);
    expect(resumed.game.waste.length, 1);
    resumed.dispose();
  });

  test('undo restores prior state', () async {
    final c = await GameController.newGame(services, seed: 5);
    final stock = c.game.stock.length;
    expect(c.tapCard(const CardRef(PileKind.stock)), isTrue);
    expect(c.game.stock.length, stock - 1);
    expect(c.canUndo, isTrue);
    expect(c.undo(), isTrue);
    expect(c.game.stock.length, stock);
    c.dispose();
  });

  test('daily peeks match date key', () async {
    final today = DateTime(2026, 12, 11);
    final c = await GameController.daily(services, today);
    expect(c.game.dailyKey, '2026-12-11');
    expect(GameController.peekDailyGame(services, today)?.dailyKey, '2026-12-11');
    expect(GameController.peekDailyGame(services, DateTime(2026, 12, 12)), isNull);
    c.dispose();
  });
}
