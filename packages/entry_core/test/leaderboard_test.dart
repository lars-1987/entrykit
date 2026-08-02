import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';

void main() {
  LeaderboardRow row(String id, double km, DateTime at, {bool me = false}) =>
      LeaderboardRow(
        athleteId: id,
        athleteName: id,
        distance: Distance.kilometres(km),
        recordedAt: at,
        isCurrentAthlete: me,
      );

  final base = DateTime.utc(2026, 8, 1, 12);

  group('rankRows', () {
    test('ranks by distance descending', () {
      final ranked = rankRows([
        row('b', 12, base),
        row('a', 42.2, base),
        row('c', 5, base),
      ]);

      expect(ranked.map((r) => r.athleteId), ['a', 'b', 'c']);
      expect(ranked.map((r) => r.rank), [1, 2, 3]);
    });

    test('breaks ties on server-received time, earliest first', () {
      final ranked = rankRows([
        row('later', 10, base.add(const Duration(minutes: 5))),
        row('earlier', 10, base),
      ]);

      expect(ranked.first.athleteId, 'earlier');
      expect(ranked.map((r) => r.rank), [1, 2]);
    });

    test('does not mutate the input list', () {
      final input = [row('b', 5, base), row('a', 10, base)];
      rankRows(input);

      expect(input.map((r) => r.athleteId), ['b', 'a']);
      expect(input.every((r) => r.rank == 0), isTrue);
    });

    test('handles an empty leaderboard', () {
      expect(rankRows(const []), isEmpty);
    });
  });

  group('personalBest', () {
    test('finds the athlete row', () {
      final ranked = rankRows([
        row('rival', 42.2, base),
        row('me', 21.1, base, me: true),
      ]);

      final mine = personalBest(ranked, 'me');
      expect(mine, isNotNull);
      expect(mine!.rank, 2);
      expect(mine.isCurrentAthlete, isTrue);
    });

    test('returns null when the athlete has not placed', () {
      final ranked = rankRows([row('rival', 42.2, base)]);
      expect(personalBest(ranked, 'me'), isNull);
    });
  });
}
