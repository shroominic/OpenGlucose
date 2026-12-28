part of 'healthkit_export.dart';

/// Write-only bridge. A chart refresh must never prompt for glucose access.
final class HealthConnectExportService implements GlucoseExporter {
  const HealthConnectExportService();

  static const _channel = MethodChannel('openglucose/health_connect_glucose');
  static const _limit = 500;

  @override
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> requestAuthorization() async =>
      isSupported && await _channel.invokeMethod<bool>('authorize') == true;

  @override
  Future<HealthExportResult> export(
    List<CgmReading> readings, {
    DateTime? since,
  }) async {
    if (!isSupported) {
      return const HealthExportResult(status: HealthExportStatus.notSupported);
    }
    final pending = _prepareExport(
      readings,
      now: DateTime.now(),
      since: since,
      healthConnect: true,
    ).pending..sort((a, b) => a.recordedAt!.compareTo(b.recordedAt!));
    var written = 0;
    HealthExportResult stopped(HealthExportStatus reason) => written == 0
        ? HealthExportResult(status: reason)
        : HealthExportResult(
            status: HealthExportStatus.partial,
            permissionRevoked: reason == HealthExportStatus.notAuthorized,
            written: written,
            latestReadingAt: pending[written - 1].recordedAt,
          );
    try {
      if (await _channel.invokeMethod<bool>('hasAuthorization') != true) {
        return stopped(HealthExportStatus.notAuthorized);
      }
      if (pending.isEmpty) return stopped(HealthExportStatus.noData);
      while (written < pending.length) {
        final end = (written + _limit).clamp(0, pending.length);
        final count = await _channel.invokeMethod<int>('write', {
          'samples': [
            for (final reading in pending.getRange(written, end))
              {
                'timeMs': reading.recordedAt!.millisecondsSinceEpoch,
                'mgdl': reading.valueMgdl,
              },
          ],
        });
        // insertRecords is atomic. Only advance after a full acknowledgement.
        if (count != end - written) return stopped(HealthExportStatus.failed);
        written = end;
      }
      return HealthExportResult(
        status: HealthExportStatus.ok,
        written: written,
        latestReadingAt: pending.last.recordedAt,
      );
    } on PlatformException catch (error) {
      return stopped(switch (error.code) {
        'denied' => HealthExportStatus.notAuthorized,
        'unavailable' => HealthExportStatus.notSupported,
        _ => HealthExportStatus.failed,
      });
    } catch (_) {
      return stopped(HealthExportStatus.failed);
    }
  }
}
