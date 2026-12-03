import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/widgets/service_subscription_detail_sheet.dart';
import 'package:film_photography_platform/features/booking/widgets/service_subscription_empty_state.dart';
import 'package:film_photography_platform/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final language in ['vi', 'en']) {
    testWidgets('subscription details and empty state use $language',
        (tester) async {
      localeNotifier.value = Locale(language);
      addTearDown(() => localeNotifier.value = const Locale('vi'));
      await tester.binding.setSurfaceSize(const Size(340, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final subscription = PhotographerPackageSubscriptionResponseDTO.fromJson({
        'subscriptionId': 'sub-1',
        'packageName': 'Film Combo',
        'providerName': 'Film Lab',
        'status': 'ACTIVE',
        'usesPerMonth': 3,
        'remainingUsesThisPeriod': 2,
        'items': [
          {
            'componentType': 'STUDIO',
            'resourceName': 'Studio A',
            'includedDurationMinutes': 90,
            'quantity': 1,
          },
        ],
      });

      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => ServiceSubscriptionEmptyState(
              onRefresh: () async {},
              onExplorePressed: () => showServiceSubscriptionDetailSheet(
                context: context,
                detailed: subscription,
                formatDate: (_) => '01/01/2027',
                onRedeemPressed: () {},
              ),
            ),
          ),
        ),
      ));

      final emptyText = language == 'en'
          ? 'You have no subscriptions yet'
          : 'Bạn chưa có gói dịch vụ nào đã đăng ký';
      final buttonText = language == 'en'
          ? 'EXPLORE COMBO PACKAGES'
          : 'KHÁM PHÁ GÓI COMBO';
      expect(find.text(emptyText), findsOneWidget);
      await tester.ensureVisible(find.text(buttonText));
      await tester.tap(find.text(buttonText));
      await tester.pumpAndSettle();
      expect(
        find.text(language == 'en' ? 'Provider: Film Lab' : 'Nhà cung cấp: Film Lab'),
        findsOneWidget,
      );
      expect(
        find.text(language == 'en' ? 'Remaining uses this period:' : 'Số lượt còn lại kỳ này:'),
        findsOneWidget,
      );
      expect(
        find.text(language == 'en'
            ? 'Duration: 90 min • Qty: 1'
            : 'Thời lượng: 90 phút • SL: 1'),
        findsOneWidget,
      );
    });
  }
}
