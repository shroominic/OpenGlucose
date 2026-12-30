import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai/ai_settings_store.dart';
import 'sensor_archive_share_file_io.dart';

const _channel = MethodChannel('com.openglucose.app/privacy_storage');

/// Android stops the process and clears the whole sandbox itself. On Apple
/// platforms an open SQLite handle, an export or a queued history write can
/// recreate an erased file. Commit intent now and erase only on cold start.
Future<void> requestLocalErase() async {
  if (Platform.isAndroid) {
    if (await _channel.invokeMethod<bool>('eraseApplicationData') != true) {
      throw StateError('Erase request declined');
    }
    return;
  }
  if (!Platform.isIOS && !Platform.isMacOS) {
    throw UnsupportedError('Unsupported platform');
  }
  final erase = LocalErase(await getApplicationSupportDirectory());
  await erase.request();
  if (Platform.isIOS) {
    // The intent is already durable. A transient failure to stop a display
    // cannot cancel it. The next launch repeats the native cleanup.
    try {
      await _channel.invokeMethod<void>('suspendForErase');
    } catch (_) {
      // Show restart instructions even if native teardown is interrupted.
    }
  }
}

/// Run before preferences migration, BLE or database initialization. An
/// interrupted erase must never open a partially cleared store.
Future<bool> finishPendingLocalErase() async {
  if (!Platform.isIOS && !Platform.isMacOS) return false;
  final erase = LocalErase(await getApplicationSupportDirectory());
  return erase.finish(
    clearSettings: () async {
      final preferences = await SharedPreferences.getInstance();
      if (Platform.isIOS) {
        final store = AiSettingsStore(preferences: preferences);
        try {
          await store.deleteApiKey();
          if (await store.hasStoredCredential()) {
            throw StateError('Credential remains');
          }
        } finally {
          store.dispose();
        }
      }
      if (!await preferences.clear() ||
          await _channel.invokeMethod<bool>('verifyErasedSettings') != true) {
        throw StateError('Settings removal failed');
      }
      await preferences.reload();
      if (preferences.getKeys().isNotEmpty) {
        throw StateError('Preferences remain');
      }
    },
    clearExports: () => clearStaleArchivedSensorShareFiles(strict: true),
  );
}

/// Never accept a deletion path from preferences, a backup or a marker.
/// The dedicated directories include DB sidecars and interrupted transactions.
class LocalErase {
  LocalErase(Directory support)
    : _root = Directory(path.join(support.path, 'OpenGlucose'));

  final Directory _root;
  static const _intent = 'openglucose-erase-v1';
  File get _marker => File(path.join(_root.path, 'erase-v1.pending'));

  FileSystemEntityType _type(FileSystemEntity entity) =>
      FileSystemEntity.typeSync(entity.path, followLinks: false);

  bool _hasRoot() {
    final type = _type(_root);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.directory) {
      throw StateError('Invalid storage root');
    }
    return true;
  }

  Future<void> request() async {
    if (!_hasRoot() || _type(_marker) != FileSystemEntityType.notFound) {
      throw StateError('Cannot schedule erase');
    }
    final next = File('${_marker.path}.next');
    if (_type(next) == FileSystemEntityType.file) await next.delete();
    await next.create(exclusive: true);
    await next.writeAsString(_intent, flush: true);
    await next.rename(_marker.path);
  }

  Future<bool> finish({
    required Future<void> Function() clearSettings,
    required Future<void> Function() clearExports,
  }) async {
    if (!_hasRoot()) return false;
    final type = _type(_marker);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file ||
        await _marker.readAsString() != _intent) {
      throw StateError('Invalid erase request');
    }
    final stores = [
      for (final name in [
        'HealthDatabase',
        'RestrictedHealthState',
        'RestrictedNativeState',
      ])
        Directory(path.join(_root.path, name)),
    ];
    for (final store in stores) {
      final type = _type(store);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        throw StateError('Unexpected storage type');
      }
    }
    await clearSettings();
    await clearExports();
    for (final store in stores) {
      if (store.existsSync()) await store.delete(recursive: true);
      if (_type(store) != FileSystemEntityType.notFound) {
        throw StateError('Storage cleanup incomplete');
      }
    }
    await _marker.delete();
    return true;
  }
}
