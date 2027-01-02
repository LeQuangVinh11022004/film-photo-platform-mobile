import 'package:film_photography_platform/features/profile/widgets/profile_account_settings_sheet.dart';
import 'package:film_photography_platform/features/profile/widgets/profile_settings_menu.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('profile menu and settings sheet use the selected locale', (
    tester,
  ) async {
    void noop() {}
    Widget app(Locale locale) => MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => SingleChildScrollView(
            child: ProfileSettingsMenu(
              isExpertRole: false,
              onEditProfile: noop,
              onBookingHistory: noop,
              onServicePackages: noop,
              onSavedList: noop,
              onMyPosts: noop,
              onAccountSettings: () => showProfileAccountSettingsSheet(
                context: context,
                onOpenForgotPassword: noop,
                onCheckUpdate: noop,
              ),
              onLogout: noop,
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(app(const Locale('en')));
    await tester.ensureVisible(find.text('App settings'));
    await tester.tap(find.text('App settings'));
    await tester.pumpAndSettle();
    expect(find.text('Account settings'), findsOneWidget);
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('App notifications'), findsNothing);
    await tester.ensureVisible(find.textContaining('Current version: v'));
    expect(find.textContaining('Current version: v'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(const Locale('vi')));
    expect(find.text('Cài đặt ứng dụng'), findsOneWidget);
    await tester.tap(find.text('Cài đặt ứng dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Thông báo ứng dụng'), findsNothing);
  });
}
