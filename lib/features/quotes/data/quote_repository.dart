import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/utils/format.dart';
import 'quote.dart';

/// Reads quotes from the public DummyJSON REST API (no key needed).
class QuoteRepository {
  QuoteRepository([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              responseType: ResponseType.json,
            ));

  static const baseUrl = 'https://dummyjson.com';

  /// The quotes that may be shown. DummyJSON has many about religion, so each of
  /// these was read and picked by hand: about habits, work, learning and kindness.
  static const quoteIds = [
    361, 959, 1100, 166, 790, 22, 764, 402, 413, 316, 538, 433, 258, 562, 1139, 371,
    977, 625, 956, 1363, 578, 58, 1006, 551, 991, 410, 836, 1062, 663, 1065, 96, 937,
    886, 969, 1452, 892, 619, 38, 646, 1001, 1118, 1172, 759, 511, 1385, 552, 72, 904,
    513, 1270, 384, 1131, 974, 688, 80, 378, 574, 1126, 824, 792, 1335, 535, 990, 1196,
    889, 1176, 1063, 651, 296, 774, 330, 1121, 682, 1098, 1339, 452, 527, 949, 691, 868,
    1420, 147, 849, 1048, 1240, 1451, 541, 634, 1256, 640, 498, 1342, 699, 1308, 662, 364,
    791, 117, 744, 125, 898, 719, 1191, 547, 1405, 813, 1067, 755, 215, 1267, 884, 993,
    1160, 488, 749, 1353, 702, 1422, 596, 454, 1300, 1044, 727, 81, 377, 1171, 1425, 1441,
    1242, 626, 392, 249, 1042, 350, 647, 261, 1021, 1057, 331, 139, 599, 1197, 219, 932,
    351, 1307, 286, 173, 983, 477, 823,
  ];

  final Dio _dio;

  /// Same quote all day, a different one tomorrow: it is picked by the date.
  static int idForDate(DateTime date) {
    final days = DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(1970)).inDays;
    return quoteIds[days % quoteIds.length];
  }

  /// GET https://dummyjson.com/quotes/{id}
  Future<Quote> quoteOfTheDay(DateTime date) async {
    final res = await _dio.get<Map<String, dynamic>>('/quotes/${idForDate(date)}');
    return Quote.fromJson(res.data!);
  }
}

/// Keeps the last quote, so it loads once a day and still shows without internet.
class CachedQuoteRepository extends QuoteRepository {
  CachedQuoteRepository(this._prefs, [super.dio]);

  // Not the first version's 'daybook.quote', which may hold any quote.
  static const _key = 'daybook.quote.picked';

  final SharedPreferences _prefs;

  Quote? get _last {
    try {
      final raw = _prefs.getString(_key);
      return raw == null ? null : Quote.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Quote> quoteOfTheDay(DateTime date) async {
    final last = _last;
    if (last?.id == QuoteRepository.idForDate(date)) return last!;
    try {
      final quote = await super.quoteOfTheDay(date);
      _prefs
          .setString(_key, jsonEncode(quote))
          .ignore();
      return quote;
    } catch (_) {
      if (last != null) return last;
      rethrow;
    }
  }
}

final quoteRepositoryProvider = Provider<QuoteRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return prefs == null ? QuoteRepository() : CachedQuoteRepository(prefs);
});

/// Today's quote. Invalidate it to retry after an error.
final quoteOfTheDayProvider = FutureProvider<Quote>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(quoteRepositoryProvider).quoteOfTheDay(today);
});
