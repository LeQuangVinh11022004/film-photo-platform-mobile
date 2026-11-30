import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:toastification/toastification.dart';
import '../core/theme/app_theme.dart';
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

/// Custom HttpOverrides để vượt qua lỗi chứng chỉ SSL tự ký của localhost ASP.NET Core trên Image / Network
class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}

Future<void> main() async {
  HttpOverrides.global = MyHttpOverrides();
  WidgetsFlutterBinding.ensureInitialized();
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
  final initialRoute = await AuthService().resolveStartupRoute();
  runApp(FilmPhotographyApp(initialRoute: initialRoute));
}

class FilmPhotographyApp extends StatelessWidget {
  final String? initialRoute;

  const FilmPhotographyApp({super.key, this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, ThemeMode currentMode, child) {
        return ToastificationWrapper(
          child: MaterialApp(
            title: 'Film Photography Platform',
            debugShowCheckedModeBanner: false,
            themeMode: currentMode,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            initialRoute: initialRoute ?? '/',
            routes: {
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
            },
          ),
        );
      },
    );
  }
}
