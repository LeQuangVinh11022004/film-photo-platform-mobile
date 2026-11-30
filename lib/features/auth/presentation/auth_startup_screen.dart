import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/auth_service.dart';

/// Màn hình kiểm tra phiên đăng nhập khi khởi chạy ứng dụng.
/// Nếu token còn hạn sẽ chuyển thẳng tới Home theo vai trò,
/// ngược lại sẽ xoá token cũ và điều hướng về LoginScreen.
class AuthStartupScreen extends StatefulWidget {
  const AuthStartupScreen({super.key});

  @override
  State<AuthStartupScreen> createState() => _AuthStartupScreenState();
}

class _AuthStartupScreenState extends State<AuthStartupScreen> {
  @override
  void initState() {
    super.initState();
    _resolveAndNavigate();
  }

  Future<void> _resolveAndNavigate() async {
    final targetRoute = await AuthService().resolveStartupRoute();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}
