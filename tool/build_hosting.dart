// Writes hosting/index.html from the privacy policy in the app:
//
//   dart run tool/build_hosting.dart

import 'dart:convert';
import 'dart:io';

import 'package:tubespab/features/profile/data/privacy_policy.dart';

String privacyHtml() {
  const escape = HtmlEscape(HtmlEscapeMode.element);
  return '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Privacy policy · Daybook</title>
<link rel="stylesheet" href="style.css">
</head>
<body><main>
<h1>Daybook privacy policy</h1>
<p class="muted">Last updated $privacyUpdated</p>
${[for (final (title, text) in privacyPolicy(firebase: true)) '<h2>${escape.convert(title)}</h2>\n<p>${escape.convert(text)}</p>'].join('\n')}
<p><a href="/delete-account">Delete your account</a></p>
</main></body>
</html>
''';
}

void main() => File('hosting/index.html').writeAsStringSync(privacyHtml());
