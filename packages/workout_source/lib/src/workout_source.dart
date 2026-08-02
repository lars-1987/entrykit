import 'package:entry_core/entry_core.dart';

/// Whether a Health store can be talked to at all.
///
/// Separate from permission, because "Health Connect is not installed" and
/// "you said no" are different problems with different remedies, and showing
/// the wrong one is how a permission screen loses a user.
enum SourceAvailability {
  /// The store is present and can be queried.
  available,

  /// Android below 14 without the Health Connect APK. Remedy is a Play Store
  /// link, not a permission prompt.
  notInstalled,

  /// The platform has no Health store at all.
  unsupported,
}

/// What the athlete has actually granted.
///
/// [partiallyGranted] is its own value because both platforms permit it and
/// neither tells you directly — on iOS, read authorisation is deliberately
/// opaque, so the only honest signal is which types return data.
enum AccessStatus {
  notDetermined,
  granted,
  partiallyGranted,
  denied,
}

/// A read-only view of an athlete's workouts.
///
/// Interface first, HealthKit second. Strava, Garmin and COROS are future
/// implementations of this same contract — additive, not invasive. That is the
/// portability claim in ADR-003, and it is the reason this type has no
/// HealthKit vocabulary in it.
///
/// ## Implementing this against a platform Health store
///
/// The mapping onto [Provenance] is the load-bearing part. An implementation
/// that returns workouts without provenance is worth no more than a
/// screenshot:
///
/// | [Provenance] field   | HealthKit                       | Health Connect      |
/// |----------------------|---------------------------------|---------------------|
/// | `sourceName`         | `HKSource.name`                 | `DataOrigin`        |
/// | `sourceBundleId`     | `HKSource.bundleIdentifier`     | package name        |
/// | `deviceName`         | `HKDevice.name`                 | device metadata     |
/// | `deviceId`           | `HKDevice.udiDeviceIdentifier`  | device metadata     |
/// | `wasManuallyEntered` | `HKMetadataKeyWasUserEntered`   | recording method    |
/// | `hasRoute`           | `HKWorkoutRouteQuery`           | `ExerciseRoute`     |
///
/// Two traps worth naming, because both fail silently:
///
/// * The route is a **separate query** on both platforms. A workout read that
///   does not follow up with a route query will report `hasRoute: false` for
///   every workout, which quietly flags every honest outdoor run.
/// * On Android, the host activity must extend `FlutterFragmentActivity` and
///   the manifest must declare a `<queries>` block for
///   `com.google.android.apps.healthdata`. Without them the app never appears
///   in Health Connect's permission list at all.
abstract class WorkoutSource {
  /// Shown on the Connect screen, e.g. "Apple Health", "Health Connect".
  String get displayName;

  /// Whether this store can be queried on this device.
  Future<SourceAvailability> availability();

  /// Ask for read access to [types].
  ///
  /// Returns whether the athlete ended up with usable access. Call
  /// [accessStatus] for the nuance — a `true` here can still mean a partial
  /// grant.
  Future<bool> requestAccess(Set<ActivityType> types);

  /// What is currently granted.
  Future<AccessStatus> accessStatus();

  /// Workouts starting within `[from, to)`.
  ///
  /// Implementations return workouts with provenance already attached; the
  /// domain layer does no platform work.
  Future<List<Workout>> workoutsBetween(DateTime from, DateTime to);
}

/// Thrown when a read is attempted without access.
class WorkoutAccessDeniedException implements Exception {
  const WorkoutAccessDeniedException(this.message);

  final String message;

  @override
  String toString() => 'WorkoutAccessDeniedException: $message';
}

/// Thrown when the underlying store is not available.
class WorkoutSourceUnavailableException implements Exception {
  const WorkoutSourceUnavailableException(this.availability, this.message);

  final SourceAvailability availability;
  final String message;

  @override
  String toString() => 'WorkoutSourceUnavailableException: $message';
}
