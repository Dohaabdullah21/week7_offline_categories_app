import 'package:get/get.dart';

class SyncService extends GetxService {
  final _active = 0.obs;
  bool get isSyncing => _active.value > 0;

  Future<T> track<T>(Future<T> Function() run) async {
    _active.value++;
    try {
      return await run();
    } finally {
      _active.value--;
    }
  }
}
