import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  /// Number of quotes DummyJSON serves (ids 1…1454).
  static const totalQuotes = 1454;

  final Dio _dio;

  /// Same quote all day, a different one tomorrow: the id is derived from the date.
  static int idForDate(DateTime date) {
    final days = DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(1970)).inDays;
    return days % totalQuotes + 1;
  }

  /// GET https://dummyjson.com/quotes/{id}
  Future<Quote> quoteOfTheDay(DateTime date) async {
    final res = await _dio.get<Map<String, dynamic>>('/quotes/${idForDate(date)}');
    return Quote.fromJson(res.data!);
  }

  /// GET https://dummyjson.com/quotes/random
  Future<Quote> randomQuote() async {
    final res = await _dio.get<Map<String, dynamic>>('/quotes/random');
    return Quote.fromJson(res.data!);
  }
}

final quoteRepositoryProvider = Provider<QuoteRepository>((ref) => QuoteRepository());

/// Today's quote. Invalidate it to retry after an error.
final quoteOfTheDayProvider = FutureProvider<Quote>((ref) {
  final today = ref.watch(clockProvider)();
  return ref.watch(quoteRepositoryProvider).quoteOfTheDay(today);
});
