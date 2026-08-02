import '../models/challenge.dart';
import '../models/workout.dart';

/// The outcome of a single rule.
///
/// Three values, not two. The gap between [flag] and [fail] is the entire
/// product argument: officials stop reviewing everything and start reviewing
/// exceptions.
enum Verdict {
  /// Clean. No human needs to look at this.
  pass,

  /// Submittable, but routed to a human.
  flag,

  /// Not submittable. Shown dimmed in the run list with the reason.
  fail;

  /// Ordering by severity, so a set of results can be reduced to one verdict.
  int get severity => switch (this) {
        Verdict.pass => 0,
        Verdict.flag => 1,
        Verdict.fail => 2,
      };

  Verdict worseOf(Verdict other) => severity >= other.severity ? this : other;
}

/// Which part of the story a rule tells.
///
/// Both categories share one abstraction because both answer "can this be
/// submitted, and does a human need to see it". They are separated only for
/// presentation: the Verify screen groups them.
enum RuleCategory {
  /// Does this workout qualify for this challenge at all?
  eligibility,

  /// Is the recording what it claims to be?
  provenance,
}

/// A rule's finding about one workout.
final class RuleResult {
  const RuleResult({
    required this.verdict,
    required this.explanation,
    this.value,
    this.shortReason,
  });

  const RuleResult.pass(String explanation, {String? value})
      : this(verdict: Verdict.pass, explanation: explanation, value: value);

  const RuleResult.flag(
    String explanation, {
    String? value,
    String? shortReason,
  }) : this(
          verdict: Verdict.flag,
          explanation: explanation,
          value: value,
          shortReason: shortReason,
        );

  const RuleResult.fail(
    String explanation, {
    String? value,
    String? shortReason,
  }) : this(
          verdict: Verdict.fail,
          explanation: explanation,
          value: value,
          shortReason: shortReason,
        );

  final Verdict verdict;

  /// One line, a full sentence. Shown under the rule label on the Verify
  /// screen.
  final String explanation;

  /// The observed value, when there is one worth showing — "Strava",
  /// "Apple Watch Series 9", "1,284 points". This is the right-hand column of
  /// the Verify table.
  final String? value;

  /// Terse form for the dimmed row in the run list: "Outside window",
  /// "Entered by hand". Falls back to [explanation] when unset.
  final String? shortReason;

  /// What the Submit screen shows next to a dimmed run.
  String get dimReason => shortReason ?? explanation;
}

/// A single check against a workout.
///
/// A list of these rather than an if-chain, deliberately: adding "no treadmill
/// for outdoor challenges" is a new class, not an edit to a growing
/// conditional. That is the extensibility story for a platform that drops new
/// challenge types weekly.
abstract class EligibilityRule {
  /// Stable identifier, used in tests and in the submitted entry's audit trail.
  String get id;

  /// Row label on the Verify screen, e.g. "Manually entered".
  String get label;

  RuleCategory get category;

  RuleResult evaluate(Workout w, Challenge c);
}
