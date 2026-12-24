import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/database/app_database.dart';
import 'data/repositories/system_repository.dart';
import 'data/services/backup_service.dart';
import 'data/services/haptic_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/sound_service.dart';
import 'domain/engines/consistency_engine.dart';
import 'domain/engines/progression_engine.dart';
import 'ui/features/system_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF0B1224),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final database = await AppDatabase.open();
  final repository = SystemRepository(database);
  final controller = SystemController(
    repository: repository,
    consistencyEngine: const ConsistencyEngine(),
    progressionEngine: const ProgressionEngine(),
    soundService: SoundService(),
    hapticService: HapticService(),
    notificationService: NotificationService(),
    backupService: BackupService(repository),
  );

  await controller.initialize();

  runApp(AriseApp(controller: controller));
}
