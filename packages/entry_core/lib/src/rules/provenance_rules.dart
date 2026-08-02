import '../formatting.dart';
import '../models/challenge.dart';
import '../models/workout.dart';
import 'rule.dart';

/// Which app wrote the sample.
///
/// An unrecognised source is not an accusation. It flags for a human rather
/// than failing, because the alternative is rejecting an athlete for owning
/// the wrong watch.
final class RecordingAppRule implements EligibilityRule {
  const RecordingAppRule();

  @override
  String get id => 'recording_app';

  @override
  String get label => 'Recording app';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final p = w.provenance;
    final bundleId = p.sourceBundleId;

    if (c.trustedSourceBundleIds.isEmpty ||
        (bundleId != null && c.trustedSourceBundleIds.contains(bundleId))) {
      return RuleResult.pass(p.sourceName, value: p.sourceName);
    }
    return RuleResult.flag(
      '${p.sourceName} is not a recognised source. Routed for review.',
      value: p.sourceName,
    );
  }
}

/// Which hardware recorded it.
///
/// Absent device metadata usually means the sample was typed rather than
/// recorded, and pairs with [ManualEntryRule] to make that case unambiguous.
final class RecordingDeviceRule implements EligibilityRule {
  const RecordingDeviceRule();

  @override
  String get id => 'recording_device';

  @override
  String get label => 'Recording device';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final p = w.provenance;
    if (p.hasDevice) {
      return RuleResult.pass(p.deviceName!, value: p.deviceName);
    }
    return const RuleResult.flag(
      'No recording hardware reported',
      value: 'None reported',
    );
  }
}

/// The floor. ADR-005 signal 1.
///
/// A hand-typed 42 km "run" dies here, instantly, with no human involved.
final class ManualEntryRule implements EligibilityRule {
  const ManualEntryRule();

  @override
  String get id => 'manual_entry';

  @override
  String get label => 'Recording method';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    if (!w.provenance.wasManuallyEntered) {
      return const RuleResult.pass(
        'Device recorded, not hand entered',
        value: 'Device recorded',
      );
    }
    return c.manualEntryAllowed
        ? const RuleResult.flag(
            'Entered by hand. Routed for review.',
            value: 'Yes',
          )
        : const RuleResult.fail(
            'Entered by hand. This challenge requires a recorded workout.',
            value: 'Yes',
            shortReason: 'Entered by hand',
          );
  }
}

/// GPS route presence. ADR-005 signal 3, treadmill laundering.
///
/// A missing route on an indoor run is unremarkable. A missing route on an
/// outdoor run is worth a look, and on a route-required challenge it is
/// disqualifying.
final class RoutePresenceRule implements EligibilityRule {
  const RoutePresenceRule();

  @override
  String get id => 'route_presence';

  @override
  String get label => 'GPS route';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final p = w.provenance;
    if (p.hasRoute) {
      final points = p.routePointCount;
      return RuleResult.pass(
        points == null
            ? '${w.distance.formatted} traced'
            : '${w.distance.formatted} traced, ${_grouped(points)} points',
        value: 'Present',
      );
    }
    if (c.routeRequired) {
      return const RuleResult.fail(
        'No route. This challenge requires a recorded route.',
        value: 'None',
        shortReason: 'No GPS route',
      );
    }
    if (w.type.expectsRoute) {
      return RuleResult.flag(
        'No route on an outdoor ${w.type.noun}. Routed for review.',
        value: 'None',
      );
    }
    return RuleResult.pass(
      'No route expected for an ${w.type.noun}.',
      value: 'Not applicable',
    );
  }
}

/// Unedited sample bounds.
///
/// Catches nonsense rather than fraud — zero-length workouts, end before
/// start, and workouts dated in the future, which is the visible symptom of
/// ADR-005 signal 6 (clock skew).
final class SampleBoundsRule implements EligibilityRule {
  const SampleBoundsRule({required this.now});

  /// Injected rather than read from the system clock so the rule is
  /// deterministic under test.
  final DateTime now;

  @override
  String get id => 'sample_bounds';

  @override
  String get label => 'Timestamps';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    if (!w.end.isAfter(w.start)) {
      return const RuleResult.fail(
        'Workout ends before it starts.',
        value: 'Invalid',
        shortReason: 'Invalid timestamps',
      );
    }
    if (w.start.isAfter(now.toUtc())) {
      return const RuleResult.fail(
        'Dated in the future. Check the device clock.',
        value: 'Future-dated',
        shortReason: 'Future-dated',
      );
    }
    if (w.duration < const Duration(minutes: 1)) {
      return const RuleResult.flag(
        'Under a minute long. Routed for review.',
        value: 'Very short',
      );
    }
    // Clock times only, never a formatted date — the workout's own date is
    // already on screen above this table, and calendar formatting is locale
    // work that has no business in a rule.
    return RuleResult.pass(
      '${formatClock(w.start)} to ${formatClock(w.end)}, unedited',
      value: 'Unedited',
    );
  }
}

/// Same source, overlapping window. ADR-005 signal 4, activity replay.
///
/// Constructed with the corpus it checks against rather than taking it as an
/// argument, which keeps [EligibilityRule.evaluate] to the two-parameter shape
/// the architecture documents while still letting the rule see its context.
final class NoDuplicateRule implements EligibilityRule {
  const NoDuplicateRule(this.corpus);

  /// Every other workout the athlete could submit, plus anything already
  /// submitted.
  final List<Workout> corpus;

  @override
  String get id => 'no_duplicate';

  @override
  String get label => 'Duplicate check';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final duplicates = corpus.where((other) {
      if (other.id == w.id) return false;
      if (other.provenance.sourceName != w.provenance.sourceName) return false;
      return other.overlaps(w);
    }).toList();

    if (duplicates.isEmpty) {
      return const RuleResult.pass('No overlapping entry found', value: 'Unique');
    }
    return RuleResult.fail(
      'Overlaps another ${w.provenance.sourceName} workout in the same window.',
      value: '${duplicates.length} overlapping',
      shortReason: 'Duplicate',
    );
  }
}

/// ADR-005 signal 7, vehicle-assisted "runs".
///
/// Not in the Verify table in the spec, but it is in the fraud appendix and it
/// costs one division. The bounds are generous on purpose — this exists to
/// catch a car, not to argue with a fast athlete.
final class PlausibleSpeedRule implements EligibilityRule {
  const PlausibleSpeedRule();

  /// Comfortably above the marathon world record pace (~20.9 km/h).
  static const double _implausibleKmh = 28;

  /// Below this, a "run" is a walk at best and probably a bad recording.
  static const double _suspiciouslySlowKmh = 3;

  @override
  String get id => 'plausible_speed';

  @override
  String get label => 'Pace plausibility';

  @override
  RuleCategory get category => RuleCategory.provenance;

  @override
  RuleResult evaluate(Workout w, Challenge c) {
    final kmh = w.averageSpeedKmh;
    final pace = formatPace(w.pace);

    if (kmh >= _implausibleKmh) {
      return RuleResult.fail(
        '$pace, outside human range for a run',
        value: pace,
        shortReason: 'Implausible pace',
      );
    }
    if (kmh > 0 && kmh < _suspiciouslySlowKmh) {
      return RuleResult.flag(
        '$pace, unusually slow for a run. Routed for review.',
        value: pace,
      );
    }
    return RuleResult.pass('$pace, within human range', value: pace);
  }
}

/// Thousands separator: 1204 -> "1,204".
String _grouped(int n) {
  final digits = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
