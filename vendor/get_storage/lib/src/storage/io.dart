import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../value.dart';

class StorageImpl {
  StorageImpl(this.fileName, [this.path]);

  final String? path;
  final String fileName;

  final ValueStorage<Map<String, dynamic>> subject =
      ValueStorage<Map<String, dynamic>>(<String, dynamic>{});

  void clear() async {
    subject
      ..value.clear()
      ..changeValue("", null);
  }

  Future<void> deleteBox() async {
    final box = await _fileDb(isBackup: false);
    final backup = await _fileDb(isBackup: true);
    await Future.wait([box.delete(), backup.delete()]);
  }

  Future<void> flush() async {
    final contents = json.encode(subject.value);
    final buffer = utf8.encode(contents);
    final file = await _getFile(false);
    final handle = await file.open(mode: FileMode.append);
    try {
      await handle.lock();
      await handle.setPosition(0);
      await handle.writeFrom(buffer);
      await handle.truncate(buffer.length);
      await handle.flush();
    } finally {
      // Closing the handle also releases the lock on Windows and Unix.
      await handle.close();
    }
    final backup = await _getFile(true);
    await backup.writeAsString(contents, flush: true);
  }

  T? read<T>(String key) {
    return subject.value[key] as T?;
  }

  T getKeys<T>() {
    return subject.value.keys as T;
  }

  T getValues<T>() {
    return subject.value.values as T;
  }

  Future<void> init([Map<String, dynamic>? initialData]) async {
    subject.value = initialData ?? <String, dynamic>{};

    final file = await _getFile(false);
    if (await file.length() == 0) {
      await flush();
    } else {
      await _readFile(file);
    }
  }

  void remove(String key) {
    subject
      ..value.remove(key)
      ..changeValue(key, null);
  }

  void write(String key, dynamic value) {
    subject
      ..value[key] = value
      ..changeValue(key, value);
  }

  Future<void> _readFile(File file) async {
    try {
      subject.value = json.decode(await file.readAsString());
    } on FormatException {
      await _recoverInvalidBox();
    } on TypeError {
      await _recoverInvalidBox();
    }
  }

  Future<void> _recoverInvalidBox() async {
    Get.log('Corrupted box, recovering backup file', isError: true);
    final backup = await _getFile(true);
    final content = (await backup.readAsString()).trim();
    try {
      subject.value = content.isEmpty
          ? {}
          : (json.decode(content) as Map<String, dynamic>?) ?? {};
    } on FormatException {
      Get.log('Cannot recover corrupted box', isError: true);
      subject.value = {};
    } on TypeError {
      Get.log('Cannot recover corrupted box', isError: true);
      subject.value = {};
    }
    await flush();
  }

  Future<File> _getFile(bool isBackup) async {
    final fileDb = await _fileDb(isBackup: isBackup);
    if (!fileDb.existsSync()) {
      fileDb.createSync(recursive: true);
    }
    return fileDb;
  }

  Future<File> _fileDb({required bool isBackup}) async {
    final directory = path ?? (await getApplicationDocumentsDirectory()).path;
    final extension = isBackup ? 'bak' : 'gs';
    return File('$directory${Platform.pathSeparator}$fileName.$extension');
  }
}
