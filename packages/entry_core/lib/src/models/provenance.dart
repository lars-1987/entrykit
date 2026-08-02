/// The metadata a platform Health store carries alongside a workout, and the
/// entire reason this project exists.
///
/// A screenshot carries none of this. See ADR-005.
///
/// | Field                 | HealthKit                        | Health Connect   |
/// |-----------------------|----------------------------------|------------------|
/// | [sourceName]          | `HKSource.name`                  | `DataOrigin`     |
/// | [sourceBundleId]      | `HKSource.bundleIdentifier`      | package name     |
/// | [deviceName]          | `HKDevice.name`                  | device metadata  |
/// | [deviceId]            | `HKDevice.udiDeviceIdentifier`   | device metadata  |
/// | [wasManuallyEntered]  | `HKMetadataKeyWasUserEntered`    | recording method |
/// | [hasRoute]            | `HKWorkoutRouteQuery`            | route records    |
final class Provenance {
  const Provenance({
    required this.sourceName,
    required this.wasManuallyEntered,
    required this.hasRoute,
    this.sourceBundleId,
    this.deviceName,
    this.deviceId,
    this.routePointCount,
  });

  /// The app that wrote the sample, e.g. "Strava", "Apple Watch", "Health".
  final String sourceName;

  /// Bundle identifier / package name of the writing app.
  ///
  /// Carried separately from [sourceName] because the display name is
  /// user-visible and spoofable in a screenshot; the bundle id is not.
  final String? sourceBundleId;

  /// The hardware that recorded it, when the source reported one. Null for
  /// hand-typed samples, which is itself a signal.
  final String? deviceName;

  /// Stable device identity. ADR-005 signal 5 (account farming) and signal 4
  /// (activity replay) both key off device reuse across accounts.
  final String? deviceId;

  /// `true` when a human typed the numbers in rather than recording them.
  /// ADR-005 calls this "the floor" — the cheapest fraud, caught outright.
  final bool wasManuallyEntered;

  /// Whether a GPS route accompanies the workout.
  final bool hasRoute;

  /// Number of route samples, when a route is present. A route with a handful
  /// of points is not a recorded run.
  final int? routePointCount;

  /// Whether the source reported recording hardware at all.
  bool get hasDevice => deviceName != null && deviceName!.isNotEmpty;

  @override
  String toString() => 'Provenance($sourceName, manual: $wasManuallyEntered, '
      'route: $hasRoute, device: $deviceName)';
}
