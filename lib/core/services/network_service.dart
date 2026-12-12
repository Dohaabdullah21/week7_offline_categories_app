import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../constants/api_constants.dart';

class NetworkService extends GetxService {
  NetworkService({Dio? transport, bool monitor = true})
    : _monitor = monitor,
      _transport =
          transport ??
          Dio(
            BaseOptions(
              baseUrl: ApiConstants.baseUrl,
              connectTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
              sendTimeout: const Duration(seconds: 4),
              followRedirects: false,
              validateStatus: (_) => true,
            ),
          );

  final Dio _transport;
  final bool _monitor;
  final isOnline = false.obs;
  final checking = false.obs;
  final hasChecked = false.obs;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  AppLifecycleListener? _lifecycle;
  Timer? _debounce;
  Timer? _poll;
  Future<bool>? _checking;

  @override
  void onInit() {
    super.onInit();
    if (!_monitor) return;
    _subscription = Connectivity().onConnectivityChanged.listen(
      (_) => _schedule(),
      onError: (Object _, StackTrace _) => _schedule(),
    );
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _startPolling();
        _schedule();
      },
      onPause: () => _poll?.cancel(),
    );
    _startPolling();
    unawaited(check());
  }

  void _startPolling() {
    _poll?.cancel();
    // An access point can regain internet with no interface event.
    _poll = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(check()),
    );
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(check()),
    );
  }

  Future<bool> check() async {
    if (isClosed) return false;
    final existing = _checking;
    if (existing != null) return existing;
    checking.value = true;
    final operation = _probe();
    _checking = operation;
    try {
      final reachable = await operation;
      if (!isClosed) {
        isOnline.value = reachable;
        hasChecked.value = true;
      }
      return reachable;
    } finally {
      _checking = null;
      if (!isClosed) checking.value = false;
    }
  }

  Future<bool> _probe() async {
    final options = Options(responseType: ResponseType.plain);
    try {
      final head = await _transport.head<String>(
        ApiConstants.categories,
        options: options,
      );
      if (!const {404, 405, 501}.contains(head.statusCode)) {
        return _reachable(head.statusCode);
      }
      // The API returns an empty 401 challenge to this unauthenticated GET.
      final get = await _transport.get<String>(
        ApiConstants.categories,
        options: options,
      );
      final bearer =
          get.headers[Headers.wwwAuthenticateHeader]?.any(
            (value) => value.toLowerCase().startsWith('bearer'),
          ) ??
          false;
      return get.statusCode == 401 ? bearer : _reachable(get.statusCode);
    } on DioException {
      return false;
    }
  }

  bool _reachable(int? status) =>
      (status != null && status >= 200 && status < 300) ||
      const {401, 403, 429}.contains(status);

  @override
  void onClose() {
    _debounce?.cancel();
    _poll?.cancel();
    unawaited(_subscription?.cancel());
    _lifecycle?.dispose();
    _transport.close(force: true);
    super.onClose();
  }
}
