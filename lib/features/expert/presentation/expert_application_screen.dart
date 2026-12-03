import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ExpertApplicationScreen extends StatefulWidget {
  const ExpertApplicationScreen({super.key});

  @override
  State<ExpertApplicationScreen> createState() =>
      _ExpertApplicationScreenState();
}

class _ExpertApplicationScreenState extends State<ExpertApplicationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _experienceController = TextEditingController();
  final _introductionController = TextEditingController();
  final _portfolioController = TextEditingController();

  String? _selectedSpecialty;

  final List<String> _specialties = const [
    'Film Photography',
    'Film Developing & Darkroom',
    'Film Scanning & Restoration',
    'Camera & Equipment',
    'Other',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _experienceController.dispose();
    _introductionController.dispose();
    _portfolioController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.tr(
        'Vui lòng điền thông tin này',
        'Please fill out this field',
      );
    }
    return null;
  }

  void _submitApplication() {
    if (!_formKey.currentState!.validate()) return;

    final portfolio = _portfolioController.text.trim();

    if (portfolio.isNotEmpty) {
      final uri = Uri.tryParse(portfolio);
      if (uri == null ||
          !uri.hasScheme ||
          (uri.scheme != 'https' && uri.scheme != 'http') ||
          uri.host.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Portfolio phải là một đường dẫn URL hợp lệ.',
                'Portfolio must be a valid URL.',
              ),
            ),
          ),
        );
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Hiện tại tài khoản Chuyên gia (Expert) được đăng ký riêng tại màn Tạo Tài Khoản với vai trò Expert.',
            'Expert accounts are currently registered directly on the Create Account screen with the Expert role.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(context.tr('Become an Expert', 'Become an Expert')),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr(
                        'Chia sẻ kiến thức của bạn',
                        'Share Your Expertise',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Trở thành một phần của cộng đồng chuyên gia '
                        'nhiếp ảnh film và giúp nhiều người nâng cao '
                        'kỹ năng của họ.',
                        'Join our community of film photography experts and help others elevate their craft.',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              _buildSectionTitle(
                context.tr('Thông tin cơ bản', 'Basic Information'),
              ),
              const SizedBox(height: 14),

              _buildLabel(context.tr('Họ và tên', 'Full name')),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                validator: _requiredValidator,
                decoration: _inputDecoration(
                  hint: context.tr(
                    'Nhập họ tên của bạn',
                    'Enter your full name',
                  ),
                  icon: Icons.person_outline_rounded,
                ),
              ),
              const SizedBox(height: 18),

              _buildLabel(context.tr('Lĩnh vực chuyên môn', 'Specialty')),
              DropdownButtonFormField<String>(
                initialValue: _selectedSpecialty,
                isExpanded: true,
                decoration: _inputDecoration(
                  hint: context.tr(
                    'Chọn lĩnh vực của bạn',
                    'Select your specialty',
                  ),
                  icon: Icons.camera_alt_outlined,
                ),
                items: _specialties.map((specialty) {
                  return DropdownMenuItem(
                    value: specialty,
                    child: Text(specialty, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                validator: (value) {
                  if (value == null) {
                    return context.tr(
                      'Vui lòng chọn lĩnh vực chuyên môn',
                      'Please select a specialty',
                    );
                  }
                  return null;
                },
                onChanged: (value) {
                  setState(() {
                    _selectedSpecialty = value;
                  });
                },
              ),
              const SizedBox(height: 18),

              _buildLabel(context.tr('Kinh nghiệm', 'Experience')),
              TextFormField(
                controller: _experienceController,
                validator: _requiredValidator,
                maxLines: 2,
                decoration: _inputDecoration(
                  hint: context.tr(
                    'Ví dụ: 5 năm chụp film, 2 năm tráng film...',
                    'E.g. 5 years shooting film, 2 years darkroom developing...',
                  ),
                  icon: Icons.workspace_premium_outlined,
                ),
              ),
              const SizedBox(height: 24),

              _buildSectionTitle(
                context.tr('Giới thiệu chuyên môn', 'Professional Bio'),
              ),
              const SizedBox(height: 14),

              _buildLabel(context.tr('Giới thiệu bản thân', 'About yourself')),
              TextFormField(
                controller: _introductionController,
                validator: _requiredValidator,
                minLines: 4,
                maxLines: 6,
                maxLength: 1000,
                decoration: _inputDecoration(
                  hint: context.tr(
                    'Chia sẻ kinh nghiệm, thế mạnh và điều bạn '
                    'có thể đóng góp cho cộng đồng...',
                    'Share your experience, strengths, and how you can contribute to the community...',
                  ),
                  icon: Icons.edit_note_rounded,
                ),
              ),
              const SizedBox(height: 18),

              _buildLabel(
                context.tr(
                  'Portfolio (không bắt buộc)',
                  'Portfolio (optional)',
                ),
              ),
              TextFormField(
                controller: _portfolioController,
                keyboardType: TextInputType.url,
                decoration: _inputDecoration(
                  hint: 'https://your-portfolio.com',
                  icon: Icons.link_rounded,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Có thể thêm website cá nhân hoặc đường dẫn '
                  'portfolio để giới thiệu các tác phẩm của bạn.',
                  'You can add your personal website or portfolio link to showcase your work.',
                ),
                style: TextStyle(
                  color: context.textSecColor,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),

              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _submitApplication,
                  icon: const Icon(Icons.verified_user_outlined),
                  label: Text(
                    context.tr('Submit application', 'Submit application'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  context.tr('Để sau', 'Maybe later'),
                  style: TextStyle(color: context.textSecColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: context.textColor,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          color: context.textColor,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: context.inputColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: context.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorMaxLines: 2,
    );
  }
}
