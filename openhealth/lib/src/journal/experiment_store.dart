import 'package:cgm_core/cgm_core.dart';

/// Optional extension of the protected journal, never the sensor or AI store.
abstract interface class ExperimentStore {
  Future<String?> readExperiments();

  /// Commit progress and the new manual entry in the same transaction.
  Future<void> writeExperiments(String state, HealthEvent? entry);
}
