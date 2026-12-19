import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

Future<void> showProfileEditSheet({
  required BuildContext context,
  required String initialName,
  String initialUsername = '',
  required String initialPhone,
  String initialLocation = '',
  required String initialBio,
  String initialExpertise = '',
  bool showPhotographerFields = false,
  bool isExpertRole = false,
  required Future<String?> Function(
    String name,
    String username,
    String phone,
    String location,
    String bio,
    String expertise,
  ) onSave,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ProfileEditSheetContent(
      initialName: initialName,
      initialUsername: initialUsername,
      initialPhone: initialPhone,
      initialLocation: initialLocation,
      initialBio: initialBio,
      initialExpertise: initialExpertise,
      showExtendedFields: showPhotographerFields || isExpertRole,
      isExpertRole: isExpertRole,
      onSave: onSave,
    ),
  );
}

class _ProfileEditSheetContent extends StatefulWidget {
  final String initialName;
  final String initialUsername;
  final String initialPhone;
  final String initialLocation;
  final String initialBio;
  final String initialExpertise;
  final bool showExtendedFields;
  final bool isExpertRole;
  final Future<String?> Function(
    String name,
    String username,
    String phone,
    String location,
    String bio,
    String expertise,
  ) onSave;

  const _ProfileEditSheetContent({
    required this.initialName,
    required this.initialUsername,
    required this.initialPhone,
    required this.initialLocation,
    required this.initialBio,
    required this.initialExpertise,
    required this.showExtendedFields,
    required this.isExpertRole,
    required this.onSave,
  });

  @override
  State<_ProfileEditSheetContent> createState() =>
      _ProfileEditSheetContentState();
}

class _ProfileEditSheetContentState extends State<_ProfileEditSheetContent> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _locationController;
  late final TextEditingController _bioController;
  late final TextEditingController _expertiseController;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _usernameController = TextEditingController(text: widget.initialUsername);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _locationController = TextEditingController(text: widget.initialLocation);
    _bioController = TextEditingController(text: widget.initialBio);
    _expertiseController = TextEditingController(text: widget.initialExpertise);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _bioController.dispose();
    _expertiseController.dispose();
    super.dispose();
  }

  Widget _buildInputLabel(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4.0),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: context.textColor,
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final trimmedName = _nameController.text.trim();
    final trimmedUsername = _usernameController.text.trim();

    if (trimmedName.isEmpty) {
      setState(() {
        _errorText = context.tr(
          'Họ và tên không được để trống.',
          'Full name cannot be empty.',
        );
      });
      return;
    }

    if (widget.showExtendedFields) {
      if (trimmedUsername.isEmpty ||
          trimmedUsername.length > 50 ||
          trimmedUsername.contains(RegExp(r'\s'))) {
        setState(() {
          _errorText = context.tr(
            'Tên đăng nhập không được để trống, không chứa khoảng trắng và tối đa 50 ký tự.',
            'Username is required, must not contain spaces, and must be at most 50 characters.',
          );
        });
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final err = await widget.onSave(
      trimmedName,
      trimmedUsername,
      _phoneController.text.trim(),
      _locationController.text.trim(),
      _bioController.text.trim(),
      _expertiseController.text.trim(),
    );

    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _isSaving = false;
        _errorText = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: bottomInset,
        left: 24,
        right: 24,
        top: 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.tr(
                'Chỉnh Sửa Thông Tin Cá Nhân',
                'Edit Personal Information',
              ),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 20),
            if (_errorText != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            _buildInputLabel(context, context.tr('Họ và tên', 'Full name')),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                hintText: context.tr('Nhập họ tên', 'Enter full name'),
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
            ),
            if (widget.showExtendedFields) ...[
              const SizedBox(height: 16),
              _buildInputLabel(
                context,
                context.tr('Tên đăng nhập', 'Username'),
              ),
              TextField(
                controller: _usernameController,
                decoration: InputDecoration(
                  hintText: context.tr(
                    'Nhập tên đăng nhập',
                    'Enter username',
                  ),
                  filled: true,
                  fillColor: context.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            _buildInputLabel(
              context,
              context.tr('Số điện thoại', 'Phone number'),
            ),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: context.tr(
                  'Nhập số điện thoại',
                  'Enter phone number',
                ),
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
            ),
            if (widget.showExtendedFields) ...[
              const SizedBox(height: 16),
              _buildInputLabel(
                context,
                context.tr('Khu vực / Địa chỉ', 'Location'),
              ),
              TextField(
                controller: _locationController,
                decoration: InputDecoration(
                  hintText: context.tr(
                    'VD: Hồ Chí Minh, Việt Nam',
                    'e.g. Ho Chi Minh City, Vietnam',
                  ),
                  filled: true,
                  fillColor: context.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
              ),
            ],
            if (widget.isExpertRole) ...[
              const SizedBox(height: 16),
              _buildInputLabel(
                context,
                context.tr(
                  'Lĩnh vực chuyên môn (Expertise)',
                  'Expertise',
                ),
              ),
              TextField(
                controller: _expertiseController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: context.tr(
                    'VD: Tráng rọi B&W D-76, C-41, Zone System, Medium Format 120...',
                    'e.g. B&W D-76 Developing, C-41, Zone System, Medium Format 120...',
                  ),
                  filled: true,
                  fillColor: context.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            _buildInputLabel(
              context,
              context.tr('Giới thiệu bản thân (Bio)', 'Bio'),
            ),
            TextField(
              controller: _bioController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: context.tr(
                  'Viết vài dòng giới thiệu...',
                  'Write a short bio...',
                ),
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: _isSaving ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      context.tr('Lưu Thay Đổi', 'Save Changes'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
