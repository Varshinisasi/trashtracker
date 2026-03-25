// lib/services/background_service.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'bin_service.dart';

class BackgroundService {
  static Timer? _timer;
  static StreamSubscription<QuerySnapshot>? _binSubscription;

  static void startBinMonitoring() {
    // React immediately to bin updates, then keep a periodic fallback.
    _timer?.cancel();
    _binSubscription?.cancel();

    _binSubscription = FirebaseFirestore.instance
        .collection("bins")
        .snapshots()
        .listen((_) async {
      await BinMonitorService.checkBinLevels();
    });

    // Fallback in case the listener misses a transient update.
    _timer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      await BinMonitorService.checkBinLevels();
    });

    unawaited(BinMonitorService.checkBinLevels());
  }

  static void stopBinMonitoring() {
    _timer?.cancel();
    _binSubscription?.cancel();
    _timer = null;
    _binSubscription = null;
  }
}
