import 'package:flutter/material.dart';

import '../../../app/main.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/theme/app_colors.dart';

Future<void> showProfileAccountSettingsSheet({
  required BuildContext context,
  required VoidCallback onOpenForgotPassword,
  VoidCallback? onOpenChangePassword,
  required VoidCallback onCheckUpdate,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) {
      return ValueListenableBuilder<Locale>(
        valueListenable: localeNotifier,
        builder: (sheetCtx, _, _) {
          final l10n = sheetCtx.l10n;
          final isEnglish = sheetCtx.isEnglish;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sheetCtx.borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.settingsTitle,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: sheetCtx.textColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeNotifier,
                    builder: (context, currentMode, child) {
                      final isDark =
                          currentMode == ThemeMode.dark ||
                          (currentMode == ThemeMode.system &&
                              MediaQuery.platformBrightnessOf(context) ==
                                  Brightness.dark);
                      return Material(
                        color: context.cardColor,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: context.borderColor),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                16,
                                14,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.language_rounded,
                                        color: sheetCtx.accentColor,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              l10n.settingsLanguage,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              l10n.settingsLanguageDescription,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: context.textSecColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: context.inputColor,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _LanguageOptionChip(
                                            key: const Key('lang_vi_button'),
                                            label: l10n.languageVietnamese,
                                            selected: !isEnglish,
                                            onTap: () => setAppLocale(
                                              const Locale('vi'),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: _LanguageOptionChip(
                                            key: const Key('lang_en_button'),
                                            label: l10n.languageEnglish,
                                            selected: isEnglish,
                                            onTap: () => setAppLocale(
                                              const Locale('en'),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            SwitchListTile(
                              title: Text(
                                l10n.settingsNotifications,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                l10n.settingsNotificationsDescription,
                                style: const TextStyle(fontSize: 12),
                              ),
                              value: true,
                              activeThumbColor: context.cardColor,
                              activeTrackColor: sheetCtx.accentColor,
                              onChanged: (val) {},
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            SwitchListTile(
                              title: Text(
                                l10n.settingsDarkMode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                l10n.settingsDarkModeDescription,
                                style: const TextStyle(fontSize: 12),
                              ),
                              value: isDark,
                              activeThumbColor: context.cardColor,
                              activeTrackColor: sheetCtx.accentColor,
                              onChanged: (val) {
                                themeNotifier.value = val
                                    ? ThemeMode.dark
                                    : ThemeMode.light;
                              },
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            ListTile(
                              title: Text(
                                l10n.settingsChangePassword,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                Navigator.pop(sheetCtx);
                                if (onOpenChangePassword != null) {
                                  onOpenChangePassword();
                                } else {
                                  onOpenForgotPassword();
                                }
                              },
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            ListTile(
                              title: Text(
                                l10n.settingsCheckUpdates,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                l10n.settingsCurrentVersion(
                                  AppUpdateService.currentAppVersion,
                                ),
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: Icon(
                                Icons.system_update_rounded,
                                color: sheetCtx.accentColor,
                              ),
                              onTap: () {
                                Navigator.pop(sheetCtx);
                                onCheckUpdate();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _LanguageOptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageOptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? context.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : context.textColor,
          ),
        ),
      ),
    );
  }
}
