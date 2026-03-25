// lib/services/background_service.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'bin_service.dart';

class BackgroundService {
  static Timer? _timer;

  static void startBinMonitoring() {
    // Check bins every 5 minutes
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      await BinMonitorService.checkBinLevels();
    });
  }

  static void stopBinMonitoring() {
    _timer?.cancel();
    _timer = null;
  }
}
