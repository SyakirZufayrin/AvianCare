import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../theme/app_theme.dart';
import 'common.dart';

void showLanguageSheet(BuildContext context) => showAppSheet<void>(
  context,
  'Language',
  (ctx) => Column(
    children: [
      for (final l in AppLanguage.values)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 21,
            backgroundColor: AppColors.primaryLight,
            child: Text(
              _short(l),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          title: Text(l.label),
          trailing: l == language.value
              ? const Icon(Icons.check_circle, color: AppColors.primary)
              : null,
          onTap: () {
            Navigator.pop(ctx);
            language.value = l;
          },
        ),
    ],
  ),
);

String _short(AppLanguage l) => switch (l) {
  AppLanguage.english => 'EN',
  AppLanguage.malay => 'BM',
};

/// Switches the language with one tap, on the dark sign-in scene.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.primaryDeep.withValues(alpha: .55),
    shape: const StadiumBorder(),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in AppLanguage.values)
            Semantics(
              selected: l == language.value,
              child: Tooltip(
                message: l.label,
                child: Material(
                  color: l == language.value
                      ? Colors.white
                      : Colors.transparent,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => language.value = l,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Text(
                        _short(l),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: l == language.value
                              ? AppColors.primaryDeep
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
