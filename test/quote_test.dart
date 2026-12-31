import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubespab/features/quotes/data/quote.dart';
import 'package:tubespab/features/quotes/data/quote_repository.dart';

/// Answers every request with a canned DummyJSON response.
class _FakeAdapter implements HttpClientAdapter {
  final requested = <Uri>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? body, Future<void>? cancel) async {
    requested.add(options.uri);
    return ResponseBody.fromString(
      '{"id":300,"quote":"What are you doing for others?","author":"Martin Luther King  Jr."}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('Quote.fromJson parses DummyJSON and tidies the author', () {
    final q = Quote.fromJson({'id': 1, 'quote': ' Stay hungry. ', 'author': 'Steve  Jobs'});
    expect((q.id, q.text, q.author), (1, 'Stay hungry.', 'Steve Jobs'));
  });

  test('quotes with every word capitalised become normal sentences', () {
    expect(Quote.sentenceCase("If You Don'T Like Something, Change It. If You Can'T, I'Ll Help."),
        "If you don't like something, change it. If you can't, I'll help.");
    expect(Quote.sentenceCase('Dream is not that which Abdul saw.'), 'Dream is not that which Abdul saw.');
    expect(Quote.sentenceCase('Whether You Think That I Can, You Are Right.'), 'Whether you think that I can, you are right.');
  });

  test('same quote all day, a different one tomorrow', () {
    final a = QuoteRepository.idForDate(DateTime(2026, 10, 28, 7));
    final b = QuoteRepository.idForDate(DateTime(2026, 10, 28, 23));
    final c = QuoteRepository.idForDate(DateTime(2026, 10, 29));
    expect(a, b);
    expect(c, isNot(a));
    expect(QuoteRepository.quoteIds, contains(a));
    expect(QuoteRepository.quoteIds.toSet(), hasLength(QuoteRepository.quoteIds.length));
  });

  test('quoteOfTheDay calls GET /quotes/{id} and parses the JSON', () async {
    final adapter = _FakeAdapter();
    final dio = Dio(BaseOptions(baseUrl: QuoteRepository.baseUrl))..httpClientAdapter = adapter;
    final date = DateTime(2026, 10, 28);
    final q = await QuoteRepository(dio).quoteOfTheDay(date);

    expect(adapter.requested.single.toString(), 'https://dummyjson.com/quotes/${QuoteRepository.idForDate(date)}');
    expect(q.author, 'Martin Luther King Jr.');
  });
}
