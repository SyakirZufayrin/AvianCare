import 'package:flutter/foundation.dart';

import 'malay.dart';

enum AppLanguage {
  english('English', 'en'),
  malay('Bahasa Melayu', 'ms');

  const AppLanguage(this.label, this.code);
  final String label;
  final String code;
}

/// The language the app is shown in. Setting it updates every screen.
final language = ValueNotifier(AppLanguage.english);

/// English texts that were requested in Malay but have no translation.
@visibleForTesting
final untranslated = <String>{};

/// Returns [english] in the app language. All texts are written, and saved, in
/// English and translated when shown, so that older alerts change language too.
/// Values may already be filled in: `tr('Feed 20%')` finds `'Feed {n}%'`.
String tr(String english) {
  if (language.value == AppLanguage.english) return english;
  final exact = malay[english];
  if (exact != null) return exact;
  for (final (pattern, translation) in _templates) {
    final match = pattern.firstMatch(english);
    if (match == null) continue;
    var i = 0;
    return translation.replaceAllMapped(_slot, (_) => match[++i]!);
  }
  if (english.contains(RegExp('[A-Za-z]'))) untranslated.add(english);
  return english;
}

final _slot = RegExp(r'\{[ns]\}');

/// `{n}` stands for a number, `{s}` for any text.
final _templates = [
  for (final e in malay.entries)
    if (e.key.contains(_slot))
      (
        RegExp(
          '^${RegExp.escape(e.key).replaceAll(r'\{n\}', r'(-?[\d.]+)').replaceAll(r'\{s\}', '(.+)')}\$',
        ),
        e.value,
      ),
];
