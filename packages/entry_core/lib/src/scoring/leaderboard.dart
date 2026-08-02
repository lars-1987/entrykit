import '../models/distance.dart';

/// One row of the challenge leaderboard.
final class LeaderboardRow {
  const LeaderboardRow({
    required this.athleteId,
    required this.athleteName,
    required this.distance,
    required this.recordedAt,
    this.rank = 0,
    this.isCurrentAthlete = false,
    this.awaitingReview = false,
  });

  final String athleteId;
  final String athleteName;
  final Distance distance;

  /// Server-received time, not client clock. See [rankRows].
  final DateTime recordedAt;

  /// 1-based. Assigned by [rankRows]; meaningless before that.
  final int rank;

  final bool isCurrentAthlete;

  /// Entry was flagged and is with an official. Shown, but marked.
  final bool awaitingReview;

  LeaderboardRow copyWith({int? rank, bool? isCurrentAthlete}) => LeaderboardRow(
        athleteId: athleteId,
        athleteName: athleteName,
        distance: distance,
        recordedAt: recordedAt,
        rank: rank ?? this.rank,
        isCurrentAthlete: isCurrentAthlete ?? this.isCurrentAthlete,
        awaitingReview: awaitingReview,
      );
}

/// Ranks rows for a "longest single run" challenge.
///
/// Longest distance wins. Ties break on [LeaderboardRow.recordedAt] ascending —
/// first to submit takes the higher place.
///
/// That timestamp is deliberately the server-received time. Ranking on a
/// client clock would make "change the device date" a scoring strategy, which
/// is ADR-005 signal 6 and ADR-004's reason for treating `created_at` as
/// untrusted.
List<LeaderboardRow> rankRows(List<LeaderboardRow> rows) {
  final sorted = [...rows]..sort((a, b) {
      final byDistance = b.distance.compareTo(a.distance);
      if (byDistance != 0) return byDistance;
      return a.recordedAt.compareTo(b.recordedAt);
    });

  return [
    for (var i = 0; i < sorted.length; i++) sorted[i].copyWith(rank: i + 1),
  ];
}

/// The athlete's best row, or null if they have not placed.
LeaderboardRow? personalBest(List<LeaderboardRow> ranked, String athleteId) {
  for (final row in ranked) {
    if (row.athleteId == athleteId) return row;
  }
  return null;
}
