import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/date_utils.dart';
import '../repositories/system_repository.dart';

class BackupService {
  BackupService(this._repository);

  final SystemRepository _repository;

  Future<String> generateBackupJson() => _repository.exportBackupJson();

  Future<String> exportAndShareBackup() async {
    final jsonText = await _repository.exportBackupJson();
    final dir = await getTemporaryDirectory();
    final dateStamp = SystemDateUtils.toDateKey(DateTime.now());
    final filePath = p.join(dir.path, 'arise_backup_$dateStamp.json');
    final file = File(filePath);
    await file.writeAsString(jsonText);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'application/json')],
        text: 'ARISE System Player Backup ($dateStamp)',
        subject: 'ARISE System Backup',
      ),
    );
    return filePath;
  }

  Future<bool> pickAndImportBackupFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) {
      return false;
    }
    final picked = result.files.first;
    final String jsonString;
    if (picked.bytes != null) {
      jsonString = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      jsonString = await File(picked.path!).readAsString();
    } else {
      throw const FormatException('Could not read selected backup file.');
    }
    await _repository.importBackupJson(jsonString);
    return true;
  }

  Future<void> importBackupJsonString(String jsonText) {
    return _repository.importBackupJson(jsonText);
  }
}
