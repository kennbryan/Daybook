/// Rules for a new password. Firebase enforces the same ones.
const passwordRules = 'At least 8 characters with an uppercase letter, a lowercase letter, a number and a symbol.';

/// The symbols Firebase counts; a space, "-", "+" and "=" are not among them.
final _symbol = RegExp(r'''[\^$*.\[\]{}()?"!@#%&/\\,><':;|_~]''');

/// What is missing from a new [password], or null when it is fine.
String? passwordProblem(String password) {
  final missing = [
    if (!password.contains(RegExp('[A-Z]'))) 'an uppercase letter',
    if (!password.contains(RegExp('[a-z]'))) 'a lowercase letter',
    if (!password.contains(RegExp('[0-9]'))) 'a number',
    if (!password.contains(_symbol)) 'a symbol like ! or @',
  ];
  final length = password.length < 8 ? 'Use at least 8 characters' : null;
  if (missing.isEmpty) return length == null ? null : '$length.';
  final last = missing.removeLast();
  final list = missing.isEmpty ? last : '${missing.join(', ')} and $last';
  return length == null ? 'Add $list.' : '$length, with $list.';
}
