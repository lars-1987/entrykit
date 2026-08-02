/// Pure Dart domain for EntryKit.
///
/// Models, challenge rules, eligibility, provenance evaluation and scoring.
/// Zero dependencies, including Flutter — this package can be driven from a
/// CLI, a server, or a UI framework that is not Flutter. See ADR-003.
library;

export 'src/evaluation/entry_evaluation.dart';
export 'src/formatting.dart';
export 'src/ids.dart';
export 'src/models/activity_type.dart';
export 'src/models/challenge.dart';
export 'src/models/challenge_entry.dart';
export 'src/models/distance.dart';
export 'src/models/provenance.dart';
export 'src/models/workout.dart';
export 'src/rules/eligibility_rules.dart';
export 'src/rules/provenance_rules.dart';
export 'src/rules/rule.dart';
export 'src/scoring/leaderboard.dart';
