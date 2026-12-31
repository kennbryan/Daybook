import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/account_sync.dart';
import '../../../core/data/cloud_account.dart';
import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/providers/auth_providers.dart';
import 'journal.dart';

/// Where daily check-ins are stored.
abstract interface class JournalRepository {
  /// The check-in saved for [date] ("YYYY-MM-DD"), if any.
  Journal? find(String date);

  /// Number of days with a check-in.
  int get count;

  /// Creates the day's check-in, or replaces it.
  Future<void> save(Journal journal);
}

/// Check-ins saved on the device.
class LocalJournalRepository implements JournalRepository {
  LocalJournalRepository(this._store);

  final DaybookStore _store;

  @override
  Journal? find(String date) => _store.journals[date];

  @override
  int get count => _store.journals.length;

  @override
  Future<void> save(Journal journal) => _store.putJournal(journal);
}

/// Saves on the device first, then in Firebase.
class CloudJournalRepository extends LocalJournalRepository {
  CloudJournalRepository(super._store, this._cloud, this._uid);

  final CloudAccount _cloud;
  final String _uid;

  @override
  Future<void> save(Journal journal) async {
    await super.save(journal);
    _cloud.saveJournal(_uid, journal);
  }
}

/// Sends check-ins to the REST API and keeps a copy on the device for insights.
class ApiJournalRepository extends LocalJournalRepository {
  ApiJournalRepository(this._dio, this._baseUrl, super._store, {this.onSaved});

  /// Called with every check-in the server accepted.
  final void Function(Journal journal)? onSaved;

  final Dio _dio;
  final String _baseUrl;

  @override
  Future<void> save(Journal journal) async {
    try {
      await _dio.post<Object?>(
        '/api/journals',
        data: {...journal.toJson(), 'exists': find(journal.date) != null},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: _baseUrl);
    }
    await super.save(journal);
    onSaved?.call(journal);
  }
}

/// In-memory check-ins for demo mode and design tests.
class DemoJournalRepository implements JournalRepository {
  final _entries = <String, Journal>{};

  @override
  Journal? find(String date) => _entries[date];

  @override
  int get count => _entries.length;

  @override
  Future<void> save(Journal journal) async => _entries[journal.date] = journal;
}

final journalRepositoryProvider = Provider<JournalRepository>((ref) {
  final store = ref.watch(activeStoreProvider);
  if (store == null) return DemoJournalRepository();
  final uid = ref.watch(authProvider.select((s) => s.isAuthenticated ? s.user!.uid : null));
  if (uid == null) return LocalJournalRepository(store);
  final cloud = ref.watch(cloudAccountProvider);
  if (cloud != null) return CloudJournalRepository(store, cloud, uid);
  return ApiJournalRepository(
    ref.watch(apiClientProvider),
    ref.watch(apiBaseUrlProvider),
    store,
    onSaved: (journal) => ref.read(accountSyncProvider.notifier).backUp(journal),
  );
});
