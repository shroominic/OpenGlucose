import 'package:cgm_core/cgm_core.dart';

// The web demo never writes health events to browser storage.
Future<HealthRepository> openHealthRepository({
  required String fileName,
}) async => InMemoryHealthRepository();
