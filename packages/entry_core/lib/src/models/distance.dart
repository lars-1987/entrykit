/// A distance, stored in metres.
///
/// A value type rather than a bare `double` so that a metres/kilometres mixup
/// is a compile error instead of a leaderboard that is wrong by 1000x.
final class Distance implements Comparable<Distance> {
  const Distance.metres(this.metres);

  const Distance.kilometres(double km) : metres = km * 1000;

  static const Distance zero = Distance.metres(0);

  final double metres;

  double get kilometres => metres / 1000;

  /// Just the number, one decimal place — e.g. "42.2".
  ///
  /// One decimal throughout, per the design. A leaderboard settled on the
  /// second decimal of a GPS trace would be claiming a precision the trace
  /// does not have.
  String get numeral => kilometres.toStringAsFixed(1);

  /// e.g. "42.2 km"
  String get formatted => '$numeral km';

  @override
  int compareTo(Distance other) => metres.compareTo(other.metres);

  bool operator >(Distance other) => metres > other.metres;

  bool operator >=(Distance other) => metres >= other.metres;

  bool operator <(Distance other) => metres < other.metres;

  bool operator <=(Distance other) => metres <= other.metres;

  @override
  bool operator ==(Object other) =>
      other is Distance && other.metres == metres;

  @override
  int get hashCode => metres.hashCode;

  @override
  String toString() => 'Distance($formatted)';
}
