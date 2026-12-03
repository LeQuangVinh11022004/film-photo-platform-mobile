import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:toastification/toastification.dart';
import '../core/localization/app_locale.dart';
import '../core/network/api_client.dart';
import '../core/theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../features/ai_tools/presentation/ai_assistant_screen.dart';
import '../features/auth/presentation/auth_startup_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/reset_password_screen.dart';
import '../features/auth/services/auth_service.dart';
import '../features/booking/presentation/booking_checkin_screen.dart';
import '../features/booking/presentation/equipment_detail_screen.dart';
import '../features/booking/presentation/space_detail_screen.dart';
import '../features/booking/presentation/item_list_screen.dart';
import '../features/booking/presentation/payment_screen.dart';
import '../features/booking/presentation/photographer_workshops_screen.dart';
import '../features/booking/presentation/service_packages_screen.dart';
import '../features/booking/presentation/studio_comparison_screen.dart';
import '../features/home/presentation/main_navigation_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/profile/presentation/digital_collections_screen.dart';

import '../features/expert/presentation/expert_navigation_screen.dart';
import '../features/expert/presentation/expert_application_screen.dart';

// Global notifier for Theme Mode
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

// Global navigator key for session-expiry redirects
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

bool _isHandlingUnauthorized = false;

/// Custom HttpOverrides chỉ chấp nhận chứng chỉ tự ký trên localhost ở chế độ Debug.
class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) =>
              kDebugMode &&
              (host == 'localhost' ||
                  host == '127.0.0.1' ||
                  host == '10.0.2.2' ||
                  host == '::1');
  }
}

Future<void> main() async {
  if (kDebugMode) {
    HttpOverrides.global = MyHttpOverrides();
  }
  WidgetsFlutterBinding.ensureInitialized();
  ApiClient().onUnauthorized = () async {
    if (_isHandlingUnauthorized) return;
    _isHandlingUnauthorized = true;
    try {
      await AuthService().logout();
      appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (route) => false,
      );
    } finally {
      _isHandlingUnauthorized = false;
    }
  };
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  await loadSavedAppLocale();
  final initialRoute = await AuthService().resolveStartupRoute();
  runApp(FilmPhotographyApp(initialRoute: initialRoute));
}

class FilmPhotographyApp extends StatelessWidget {
  final String? initialRoute;

  const FilmPhotographyApp({super.key, this.initialRoute});

  static final Map<String, WidgetBuilder> _routes = {
    '/': (context) => const AuthStartupScreen(),
    '/login': (context) => const LoginScreen(),
    '/register': (context) => const RegisterScreen(),
    '/forgot-password': (context) => const ForgotPasswordScreen(),
    '/reset-password': (context) => const ResetPasswordScreen(),
    '/home': (context) => const MainNavigationScreen(),
    '/detail': (context) => const SpaceDetailScreen(),
    '/equipment-detail': (context) => const EquipmentDetailScreen(),
    '/item-list': (context) => const ItemListScreen(),
    '/service-packages': (context) => const ServicePackagesScreen(),
    '/workshops': (context) => const PhotographerWorkshopsScreen(),
    '/studio-comparison': (context) => const StudioComparisonScreen(),
    '/booking-checkin': (context) => const BookingCheckinScreen(),
    '/payment': (context) => const PaymentScreen(),
    '/ai-assistant': (context) => const AIAssistantScreen(),
    '/digital-collections': (context) => const DigitalCollectionsScreen(),
    '/notifications': (context) => const NotificationsScreen(),
    '/expert-workspace': (context) => const ExpertNavigationScreen(),
    '/expert-application': (context) => const ExpertApplicationScreen(),
  };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, ThemeMode currentMode, child) {
        return ValueListenableBuilder<Locale>(
          valueListenable: localeNotifier,
          builder: (context, Locale currentLocale, _) {
            return ToastificationWrapper(
              child: MaterialApp(
                navigatorKey: appNavigatorKey,
                title: 'Film Photography Platform',
                locale: currentLocale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                debugShowCheckedModeBanner: false,
                themeMode: currentMode,
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                initialRoute: initialRoute ?? '/',
                onGenerateInitialRoutes: (String routeName) {
                  final builder = _routes[routeName] ?? _routes['/login']!;
                  return [
                    MaterialPageRoute<void>(
                      settings: RouteSettings(name: routeName),
                      builder: builder,
                    ),
                  ];
                },
                routes: _routes,
              ),
            );
          },
        );
      },
    );
  }
}
