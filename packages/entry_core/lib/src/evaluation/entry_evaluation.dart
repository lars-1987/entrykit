import '../models/challenge.dart';
import '../models/workout.dart';
import '../rules/eligibility_rules.dart';
import '../rules/provenance_rules.dart';
import '../rules/rule.dart';

/// One rule paired with what it found.
final class EvaluatedRule {
  const EvaluatedRule(this.rule, this.result);

  final EligibilityRule rule;
  final RuleResult result;

  String get id => rule.id;
  String get label => rule.label;
  Verdict get verdict => result.verdict;
}

/// Everything the Verify screen needs, and everything the Submit screen needs
/// to decide whether a row is dimmed.
final class EntryEvaluation {
  const EntryEvaluation({
    required this.workout,
    required this.challenge,
    required this.checks,
  });

  final Workout workout;
  final Challenge challenge;
  final List<EvaluatedRule> checks;

  /// The worst verdict across every rule.
  Verdict get verdict =>
      checks.fold(Verdict.pass, (acc, c) => acc.worseOf(c.verdict));

  /// A `fail` blocks submission. A `flag` does not — it routes to a human.
  /// That distinction is the product argument.
  bool get canSubmit => verdict != Verdict.fail;

  /// True when the entry is submittable but an official needs to see it.
  bool get requiresReview => verdict == Verdict.flag;

  List<EvaluatedRule> get eligibilityChecks =>
      checks.where((c) => c.rule.category == RuleCategory.eligibility).toList();

  List<EvaluatedRule> get provenanceChecks =>
      checks.where((c) => c.rule.category == RuleCategory.provenance).toList();

  List<EvaluatedRule> get failures =>
      checks.where((c) => c.verdict == Verdict.fail).toList();

  List<EvaluatedRule> get flags =>
      checks.where((c) => c.verdict == Verdict.flag).toList();

  /// Terse reason for the dimmed row in the run list, or null when clean.
  ///
  /// Failures win over flags: if a run is both outside the window and hand
  /// typed, "Outside window" is the more useful thing to show.
  String? get dimReason {
    for (final check in checks) {
      if (check.verdict == Verdict.fail) return check.result.dimReason;
    }
    for (final check in checks) {
      if (check.verdict == Verdict.flag) return check.result.dimReason;
    }
    return null;
  }
}

/// Runs a list of rules over a workout.
///
/// The rule list is a constructor argument rather than a hardcoded sequence so
/// a challenge type can compose its own. [EntryEvaluator.standard] is the set
/// this prototype ships.
final class EntryEvaluator {
  const EntryEvaluator(this.rules);

  /// The rules for the one challenge archetype the prototype implements.
  ///
  /// [now] is injected rather than read from the system clock so evaluation is
  /// deterministic under test. [corpus] is every other workout available, which
  /// is what the duplicate check compares against.
  factory EntryEvaluator.standard({
    required DateTime now,
    List<Workout> corpus = const [],
  }) {
    return EntryEvaluator([
      const WithinWindowRule(),
      const MatchingActivityRule(),
      const MinimumDistanceRule(),
      const RecordingAppRule(),
      const RecordingDeviceRule(),
      const ManualEntryRule(),
      const RoutePresenceRule(),
      SampleBoundsRule(now: now),
      NoDuplicateRule(corpus),
      const PlausibleSpeedRule(),
    ]);
  }

  final List<EligibilityRule> rules;

  EntryEvaluation evaluate(Workout workout, Challenge challenge) {
    return EntryEvaluation(
      workout: workout,
      challenge: challenge,
      checks: [
        for (final rule in rules) EvaluatedRule(rule, rule.evaluate(workout, challenge)),
      ],
    );
  }
}
