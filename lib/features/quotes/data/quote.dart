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
        text: sentenceCase((json['quote'] as String).trim()),
        // Some authors come with double spaces ("Martin Luther King  Jr.").
        author: (json['author'] as String).trim().replaceAll(RegExp(r'\s+'), ' '),
      );

  /// Many quotes Come With Every Word Capitalised. Those become normal sentences.
  static String sentenceCase(String text) {
    final words = RegExp('[A-Za-z]+').allMatches(text).map((m) => m[0]!).where((w) => w.length > 1).toList();
    final capitalised = words.where((w) => w[0] == w[0].toUpperCase()).length;
    if (words.length < 3 || capitalised < words.length * 0.7) return text;
    return text
        .toLowerCase()
        .replaceAllMapped(RegExp(r'(^|[.!?~]\s+)([^a-z]*)([a-z])'), (m) => '${m[1]}${m[2]}${m[3]!.toUpperCase()}')
        .replaceAllMapped(RegExp(r"(^|[^a-z'’])i(?=[^a-z]|$)"), (m) => '${m[1]}I');
  }

  Map<String, dynamic> toJson() => {'id': id, 'quote': text, 'author': author};
}
