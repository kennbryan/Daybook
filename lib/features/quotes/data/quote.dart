/// A quote from the public DummyJSON API (https://dummyjson.com/docs/quotes).
///
/// ```json
/// { "id": 300, "quote": "…", "author": "Martin Luther King Jr." }
/// ```
class Quote {
  const Quote({required this.id, required this.text, required this.author});

  final int id;
  final String text;
  final String author;

  factory Quote.fromJson(Map<String, dynamic> json) => Quote(
        id: (json['id'] as num).toInt(),
        text: (json['quote'] as String).trim(),
        // Some authors come with double spaces ("Martin Luther King  Jr.").
        author: (json['author'] as String).trim().replaceAll(RegExp(r'\s+'), ' '),
      );

  Map<String, dynamic> toJson() => {'id': id, 'quote': text, 'author': author};
}
