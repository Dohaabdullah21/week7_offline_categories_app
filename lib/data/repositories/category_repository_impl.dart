import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';

import '../../core/network/api_error_handler.dart';
import '../../core/network/api_exception.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/category_snapshot.dart';
import '../../domain/entities/sync_status.dart';
import '../../domain/repositories/category_repository.dart';
import '../datasources/category_local_source.dart';
import '../datasources/category_remote_data_source.dart';

typedef CategorySession = ({String scope, int generation});

class CategoryRepositoryImpl implements CategoryRepository {
  CategoryRepositoryImpl(this._local, this._remote, this._session);

  final CategoryLocalSource _local;
  final CategoryRemoteDataSource _remote;
  final CategorySession? Function() _session;
  final _random = Random.secure();
  (String, String)? _sending;
  Future<List<String>>? _running;
  CategorySession? _syncSession;
  final _retryAfter = <String, DateTime>{};

  CategorySession _requireSession() =>
      _session() ?? (throw const ApiException('Sign in to access categories.'));

  void _checkSession(CategorySession session) {
    if (_session() != session) throw const ApiException('The session changed.');
  }

  @override
  Future<CategorySnapshot> read() async {
    final session = _requireSession();
    final records = (await _local.readAll(session.scope)).values;
    _checkSession(session);
    final active =
        [
          for (final row in records)
            if (!row.hidden && row.category.status != SyncStatus.pendingDelete)
              row.category,
        ]..sort((a, b) {
          final byName = (a.name ?? '').compareTo(b.name ?? '');
          return byName != 0 ? byName : a.localId.compareTo(b.localId);
        });
    return CategorySnapshot(
      active,
      pendingDeletes: records
          .where((row) => row.category.status == SyncStatus.pendingDelete)
          .length,
    );
  }

  String _name(String name) {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > Category.maxNameLength) {
      throw const ApiException('Enter a category name of 1 to 100 characters.');
    }
    return clean;
  }

  @override
  Future<void> addCategory(String name) {
    final session = _requireSession();
    final category = Category(
      localId:
          'local:${base64UrlEncode(List.generate(16, (_) => _random.nextInt(256)))}',
      name: _name(name),
      createAt: DateTime.now().toUtc(),
      status: SyncStatus.pendingCreate,
    );
    return _local.change(session.scope, (rows) {
      _checkSession(session);
      rows[category.localId] = LocalCategory(category);
    });
  }

  Future<void> _edit(
    Category category,
    void Function(Map<String, LocalCategory>, LocalCategory) edit,
  ) {
    final session = _requireSession();
    return _local.change(session.scope, (rows) {
      _checkSession(session);
      if (_sending == (session.scope, category.localId)) {
        throw const ApiException(
          'This category is being sent. Please try again shortly.',
        );
      }
      final record = rows[category.localId];
      if (record == null ||
          record.hidden ||
          record.category.status == SyncStatus.pendingDelete) {
        throw const ApiException('This category is no longer active.');
      }
      edit(rows, record);
    });
  }

  void _checkDraft(Category category) {
    if (category.createNeedsReview) {
      throw const ApiException('Review this creation before changing it.');
    }
  }

  @override
  Future<void> updateCategory(Category category, String name) =>
      _edit(category, (rows, row) {
        final current = row.category;
        _checkDraft(current);
        final clean = _name(name);
        if (current.name == clean) return;
        final status = current.status == SyncStatus.pendingCreate
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate;
        rows[current.localId] = LocalCategory(
          current.copyWith(name: clean, status: status),
          confirmed:
              row.confirmed ??
              (current.status == SyncStatus.synced ? current : null),
        );
      });

  @override
  Future<void> deleteCategory(Category category) =>
      _edit(category, (rows, row) {
        final current = row.category;
        _checkDraft(current);
        if (current.status == SyncStatus.pendingCreate) {
          rows.remove(current.localId);
        } else {
          rows[current.localId] = LocalCategory(
            current.copyWith(status: SyncStatus.pendingDelete),
            confirmed: row.confirmed,
            beforeDelete: current,
          );
        }
      });

  @override
  Future<void> removeFromDevice(Category category) => _edit(category, (
    rows,
    row,
  ) {
    if (row.pending) {
      throw const ApiException(
        'Resolve pending changes before removing this category from the device.',
      );
    }
    rows[category.localId] = LocalCategory(row.category, hidden: true);
  });

  @override
  Future<void> resolveUncertainCreate(
    Category category, {
    required bool retry,
  }) => _edit(category, (rows, row) {
    if (!row.category.createNeedsReview) {
      throw const ApiException('This creation no longer requires review.');
    }
    if (retry) {
      rows[category.localId] = LocalCategory(
        row.category.copyWith(createNeedsReview: false),
      );
    } else {
      rows.remove(category.localId);
    }
  });

  @override
  Future<List<String>> sync() async {
    final session = _requireSession();
    final existing = _running;
    if (existing != null) {
      if (_syncSession == session) return existing;
      await existing;
      _checkSession(session);
      return sync();
    }
    final operation = _synchronize(session);
    _running = operation;
    _syncSession = session;
    try {
      return await operation;
    } finally {
      _running = null;
      _syncSession = null;
    }
  }

  Future<List<String>> _synchronize(CategorySession session) async {
    final scope = session.scope;
    if (_retryAfter[scope]?.isAfter(DateTime.now()) == true) {
      return ['The server requested a pause. Try synchronization again later.'];
    }

    final messages = <String>[];
    // Phase 1. Resolve only operations still pending when claimed.
    final pending = await _local.pending(scope);
    pending.sort((a, b) => a.category.localId.compareTo(b.category.localId));
    for (final row in pending) {
      if (_session() != session) return messages;
      final outcome = await _push(session, row.category.localId);
      if (outcome.message case final message?) messages.add(message);
      if (outcome.stop) return messages;
    }

    // Phase 2. Apply a complete, validated GET against the latest local state.
    if (_session() != session) return messages;
    try {
      final remote = await _remote.fetchCategories(
        generation: session.generation,
      );
      if (_session() == session) {
        await _local.change(scope, (rows) => _merge(rows, remote));
      }
    } on DioException catch (error) {
      _rememberRateLimit(scope, error);
      messages.add(ApiErrorHandler.map(error).message);
    } on ApiException catch (error) {
      messages.add(error.message);
    }
    return messages;
  }

  Future<({String? message, bool stop})> _push(
    CategorySession session,
    String localId,
  ) async {
    final scope = session.scope;
    LocalCategory? claimed;
    try {
      await _local.change(scope, (rows) {
        final row = rows[localId];
        if (_session() != session ||
            row == null ||
            !row.pending ||
            row.category.createNeedsReview) {
          return;
        }
        claimed = row;
        _sending = (scope, localId);
        if (row.category.status == SyncStatus.pendingCreate) {
          // Persist the ambiguous state before dispatch. A crash must not replay POST.
          rows[localId] = LocalCategory(
            row.category.copyWith(createNeedsReview: true),
          );
        }
      });
      final row = claimed;
      if (row == null) return (message: null, stop: false);
      final category = row.category;
      if (_session() != session) {
        await _local.save(scope, row);
        return (message: null, stop: true);
      }

      try {
        switch (category.status) {
          case SyncStatus.pendingCreate:
            final created = await _remote.addCategory(
              category.name!,
              draft: category,
              generation: session.generation,
            );
            if (created?.id == null) throw ApiException.invalidResponse;
            final confirmed = created!.copyWith(localId: localId);
            await _local.change(scope, (rows) {
              final duplicate = rows.entries
                  .where(
                    (entry) =>
                        entry.key != localId &&
                        entry.value.category.id == confirmed.id,
                  )
                  .firstOrNull;
              if (duplicate != null) {
                if (duplicate.value.pending || duplicate.value.hidden) {
                  throw ApiException.invalidResponse;
                }
                rows.remove(duplicate.key);
              }
              rows[localId] = LocalCategory(confirmed);
            });
          case SyncStatus.pendingUpdate:
            await _remote.updateCategory(
              category,
              category.name!,
              generation: session.generation,
            );
            await _local.save(
              scope,
              LocalCategory(category.copyWith(status: SyncStatus.synced)),
            );
          case SyncStatus.pendingDelete:
            await _remote.deleteCategory(
              category.id!,
              generation: session.generation,
            );
            await _local.remove(scope, localId);
          case SyncStatus.synced:
            break;
        }
        return (message: null, stop: false);
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (status == 404 && category.status == SyncStatus.pendingDelete) {
          await _local.remove(scope, localId);
          return (message: null, stop: false);
        }
        if (const {
          400,
          403,
          404,
          405,
          409,
          410,
          413,
          415,
          422,
        }.contains(status)) {
          await _rollback(scope, row);
          return (message: ApiErrorHandler.map(error).message, stop: false);
        }
        _rememberRateLimit(scope, error);
        if (category.status == SyncStatus.pendingCreate) {
          // An explicit refusal or a failure to establish a connection is safe to retry.
          if (status == 401 ||
              status == 429 ||
              error.type == DioExceptionType.connectionTimeout) {
            await _local.save(scope, row);
          } else {
            return (
              message:
                  'Creation result unknown. Review the draft before retrying.',
              stop: true,
            );
          }
        }
        return (message: ApiErrorHandler.map(error).message, stop: true);
      } on ApiException catch (error) {
        return (
          message: category.status == SyncStatus.pendingCreate
              ? 'Creation result unknown. Review the draft before retrying.'
              : error.message,
          stop: true,
        );
      }
    } finally {
      if (_sending == (scope, localId)) _sending = null;
    }
  }

  Future<void> _rollback(String scope, LocalCategory row) {
    final category = row.category;
    return switch (category.status) {
      SyncStatus.pendingCreate => _local.remove(scope, category.localId),
      SyncStatus.pendingUpdate => _local.save(
        scope,
        LocalCategory(row.confirmed!),
      ),
      SyncStatus.pendingDelete => _local.save(
        scope,
        LocalCategory(row.beforeDelete!, confirmed: row.confirmed),
      ),
      SyncStatus.synced => Future<void>.value(),
    };
  }

  void _merge(Map<String, LocalCategory> rows, List<Category> remote) {
    final byId = {for (final row in remote) row.id!: row};
    for (final row in rows.values.toList()) {
      final current = row.category;
      final latest = byId.remove(current.id);
      if (row.pending || row.hidden) continue;
      if (latest == null) {
        rows.remove(current.localId);
      } else {
        rows[current.localId] = LocalCategory(
          latest.copyWith(localId: current.localId),
        );
      }
    }
    for (final category in byId.values) {
      rows[category.localId] = LocalCategory(category);
    }
  }

  void _rememberRateLimit(String scope, DioException error) {
    if (error.response?.statusCode != 429) return;
    final header = error.response?.headers['retry-after']?.firstOrNull;
    final now = DateTime.now();
    final seconds = int.tryParse(header ?? '');
    if (seconds != null && seconds >= 0) {
      _retryAfter[scope] = now.add(Duration(seconds: seconds));
      return;
    }
    try {
      _retryAfter[scope] = header == null
          ? now.add(const Duration(seconds: 30))
          : HttpDate.parse(header);
    } on HttpException {
      _retryAfter[scope] = now.add(const Duration(seconds: 30));
    }
  }
}
