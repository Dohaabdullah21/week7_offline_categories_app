import 'dart:async';

import 'package:dio/dio.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week7_offline_categories_app/core/constants/api_constants.dart';
import 'package:week7_offline_categories_app/core/services/network_service.dart';
import 'package:week7_offline_categories_app/core/services/sync_service.dart';
import 'package:week7_offline_categories_app/presentation/widgets/global_connection_banner.dart';

void main() {
  test(
    'HEAD fallback reaches the API through its public Bearer challenge',
    () async {
      final head = Completer<void>();
      final calls = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://example.com'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) async {
            calls.add(request);
            if (request.method == 'HEAD') await head.future;
            handler.resolve(
              Response<String>(
                requestOptions: request,
                statusCode: request.method == 'HEAD' ? 405 : 401,
                headers: Headers.fromMap({
                  Headers.wwwAuthenticateHeader: ['Bearer'],
                }),
              ),
            );
          },
        ),
      );
      final network = NetworkService(transport: dio, monitor: false);
      addTearDown(network.onClose);
      final first = network.check();
      final second = network.check();
      expect(network.checking.value, isTrue);
      head.complete();
      expect(await Future.wait([first, second]), [true, true]);
      expect(calls.map((request) => request.method), ['HEAD', 'GET']);
      expect(calls.every((r) => r.path == ApiConstants.categories), isTrue);
      expect(calls.every((r) => r.headers['authorization'] == null), isTrue);
      expect(network.isOnline.value, isTrue);
      expect(network.checking.value, isFalse);
    },
  );

  test(
    'Server errors and transport failures do not mark the app online',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://example.com'));
      var next = 503;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            if (next == 0) {
              handler.reject(
                DioException(
                  requestOptions: request,
                  type: DioExceptionType.connectionError,
                ),
              );
            } else {
              handler.resolve(
                Response<String>(requestOptions: request, statusCode: next),
              );
            }
          },
        ),
      );
      final network = NetworkService(transport: dio, monitor: false);
      addTearDown(network.onClose);
      expect(await network.check(), isFalse);
      expect(network.hasChecked.value, isTrue);
      next = 0;
      expect(await network.check(), isFalse);
      expect(network.isOnline.value, isFalse);
    },
  );

  testWidgets('Global banner changes state without clearing a form', (
    tester,
  ) async {
    final network = NetworkService(monitor: false);
    addTearDown(network.onClose);
    final sync = SyncService();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            GlobalConnectionBanner(network: network, sync: sync, child: child!),
        home: const Scaffold(body: TextField()),
      ),
    );
    final field = find.byType(TextField);
    await tester.enterText(field, 'Draft text');
    network.hasChecked.value = true;
    await tester.pump();
    expect(
      find.text('You are offline. Changes will sync when connected.'),
      findsOneWidget,
    );
    expect(find.text('Draft text'), findsOneWidget);
    network.isOnline.value = true;
    final release = Completer<void>();
    final syncing = sync.track(() => release.future);
    await tester.pump();
    expect(find.text('Synchronizing categories…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    release.complete();
    await syncing;
    await tester.pump();
    expect(find.text('Synchronizing categories…'), findsNothing);
    expect(find.text('Draft text'), findsOneWidget);
  });
}
