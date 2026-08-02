/// The kinds of workout EntryKit understands.
///
/// Deliberately small. The prototype ships one challenge archetype, but the
/// enum exists so [ActivityType] is a domain concept rather than a string
/// compared at four call sites.
enum ActivityType {
  /// Outdoor running with a GPS route expected.
  running('Running', 'run'),

  /// Treadmill or indoor track. No route is expected, which is why this is a
  /// distinct value rather than `running` with a flag.
  indoorRunning('Indoor Running', 'indoor run'),

  walking('Walking', 'walk'),

  cycling('Cycling', 'ride'),

  /// Anything the source reported that we do not model.
  other('Other', 'workout');

  const ActivityType(this.label, this.noun);

  /// Title-case name for headings and table values, e.g. "Indoor Running".
  final String label;

  /// Lowercase noun for use mid-sentence, e.g. "No route on an outdoor run".
  /// [label] does not read as English there — "an outdoor running" is wrong.
  final String noun;

  /// Whether a workout of this type is expected to carry a GPS route.
  ///
  /// Used by the route provenance check. An indoor run with no route is
  /// unremarkable; an outdoor run with no route is worth a human look.
  bool get expectsRoute => switch (this) {
        ActivityType.running || ActivityType.cycling || ActivityType.walking => true,
        ActivityType.indoorRunning || ActivityType.other => false,
      };
}
