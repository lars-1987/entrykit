import '../models/challenge.dart';
import '../models/workout.dart';
import 'rule.dart';

/// The workout must have started inside the challenge window.
final class WithinWindowRule implements EligibilityRule {
  const WithinWindowRule();

  @override
  String get id => 'within_window';

  @override
  String get label => 'Challenge window';

  @override
  RuleCategory get category => RuleCategory.eligibility;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    if (c.containsStart(w.start)) {
      return const RuleResult.pass('Started inside the challenge window.');
    }
    final before = w.start.isBefore(c.windowStart);
    return RuleResult.fail(
      before
          ? 'Started before the window opened.'
          : 'Started after the window closed.',
      shortReason: 'Outside window',
    );
  }
}

/// The workout must be an activity the challenge accepts.
final class MatchingActivityRule implements EligibilityRule {
  const MatchingActivityRule();

  @override
  String get id => 'matching_activity';

  @override
  String get label => 'Activity type';

  @override
  RuleCategory get category => RuleCategory.eligibility;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    if (c.acceptedActivityTypes.contains(w.type)) {
      return RuleResult.pass(
        '${w.type.label} is eligible for this challenge.',
        value: w.type.label,
      );
    }
    return RuleResult.fail(
      '${w.type.label} is not eligible for this challenge.',
      value: w.type.label,
      shortReason: 'Wrong activity',
    );
  }
}

/// The workout must clear the challenge's minimum distance, when it sets one.
final class MinimumDistanceRule implements EligibilityRule {
  const MinimumDistanceRule();

  @override
  String get id => 'minimum_distance';

  @override
  String get label => 'Minimum distance';

  @override
  RuleCategory get category => RuleCategory.eligibility;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final minimum = c.minimumDistance;
    if (minimum == null) {
      return RuleResult.pass(
        'This challenge sets no minimum distance.',
        value: w.distance.formatted,
      );
    }
    if (w.distance >= minimum) {
      return RuleResult.pass(
        'Clears the ${minimum.formatted} minimum.',
        value: w.distance.formatted,
      );
    }
    return RuleResult.fail(
      'Below the ${minimum.formatted} minimum.',
      value: w.distance.formatted,
      shortReason: 'Too short',
    );
  }
}
