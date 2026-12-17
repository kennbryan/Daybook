import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/draft_database.dart';
import 'journal.dart';

/// Where daily check-ins are stored.
abstract interface class JournalRepository {
  /// Creates the entry, or updates it when [exists]. Returns a nudge, if any.
  Future<Nudge?> save(Journal journal, {required bool exists});
}

/// REST API implementation with SQLite draft cleanup on success.
class ApiJournalRepository implements JournalRepository {
  ApiJournalRepository(this._dio, this._baseUrl, this._draftDb);

  final Dio _dio;
  final String _baseUrl;
  final DraftDatabase _draftDb;

  @override
  Future<Nudge?> save(Journal journal, {required bool exists}) async {
    try {
      await _dio.post(
        '$_baseUrl/journals',
        data: {
          ...journal.toJson(),
          'exists': exists,
        },
      );

      // Hapus draf lokal setelah berhasil tersimpan ke server
      await _draftDb.deleteDraft(journal.date);
      return null;
    } on DioException catch (e) {
      throw ApiException.fromDio(e, baseUrl: _baseUrl);
    }
  }
}

/// Local fallback implementation: keeps working even without backend/login.
class DemoJournalRepository implements JournalRepository {
  DemoJournalRepository(this._draftDb);

  final DraftDatabase _draftDb;

  @override
  Future<Nudge?> save(Journal journal, {required bool exists}) async {
    await _draftDb.deleteDraft(journal.date);
    return null;
  }
}

final journalRepositoryProvider = Provider<JournalRepository>((ref) {
  final draftDb = ref.watch(draftDatabaseProvider);
  final dio = ref.watch(apiClientProvider);
  final baseUrl = ref.watch(apiBaseUrlProvider);

  // Gunakan REST API jika siap, atau ganti ke DemoJournalRepository(draftDb) saat offline
  return ApiJournalRepository(dio, baseUrl, draftDb);
});