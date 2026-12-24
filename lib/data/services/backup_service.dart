import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/date_utils.dart';
import '../repositories/system_repository.dart';

class BackupService {
  BackupService(this._repository);

  static const int _maxBackupBytes = 20 * 1024 * 1024; // 20 MB

  final SystemRepository _repository;

  Future<String> generateBackupJson() => _repository.exportBackupJson();

  Future<String> exportAndShareBackup({Rect? sharePositionOrigin}) async {
    final jsonText = await _repository.exportBackupJson();
    final dir = await getTemporaryDirectory();

    // Prune older temporary export files so cache does not grow unbounded.
    try {
      await for (final entity in dir.list()) {
        if (entity is File &&
            p.basename(entity.path).startsWith('arise_backup_') &&
            entity.path.endsWith('.json')) {
          await entity.delete();
        }
      }
    } catch (_) {}

    final now = DateTime.now();
    final dateStamp = SystemDateUtils.toDateKey(now);
    final suffix = now.millisecondsSinceEpoch;
    final filePath = p.join(dir.path, 'arise_backup_${dateStamp}_$suffix.json');
    final file = File(filePath);
    await file.writeAsString(jsonText, encoding: utf8);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'application/json')],
        text: 'ARISE System Player Backup ($dateStamp)',
        subject: 'ARISE System Backup',
        sharePositionOrigin:
            sharePositionOrigin ?? const Rect.fromLTWH(0, 0, 1, 1),
      ),
    );
    return filePath;
  }

  Future<bool> pickAndImportBackupFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.any,
      withData: kIsWeb,
    );
    if (result == null || result.files.isEmpty) {
      return false;
    }
    final picked = result.files.first;
    if (picked.size > _maxBackupBytes) {
      throw const FormatException('Backup file exceeds 20 MB limit.');
    }

    final String jsonString;
    try {
      if (picked.bytes != null) {
        jsonString = utf8.decode(picked.bytes!);
      } else if (picked.path != null) {
        final file = File(picked.path!);
        final len = await file.length();
        if (len > _maxBackupBytes) {
          throw const FormatException('Backup file exceeds 20 MB limit.');
        }
        jsonString = await file.readAsString(encoding: utf8);
      } else {
        throw const FormatException('Could not read selected backup file.');
      }
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('File is not valid UTF-8 JSON: $e');
    }

    await _repository.importBackupJson(jsonString);
    return true;
  }

  Future<void> importBackupJsonString(String jsonText) {
    return _repository.importBackupJson(jsonText);
  }
}
