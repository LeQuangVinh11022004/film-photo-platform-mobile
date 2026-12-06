import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';

class AIAssistantScreen extends StatefulWidget {
  final AiApiService? aiApiService;

  const AIAssistantScreen({super.key, this.aiApiService});

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final AiApiService _aiApiService;

  bool _isLoading = false;
  PhotographyChatContextDTO _chatContext = const PhotographyChatContextDTO();

  static const String _welcomeMessageVi =
      'Xin chào! Tôi là Trợ Lý Nhiếp Ảnh Film AI. Bạn có thể trò chuyện trực tiếp nhiều lượt về bố cục, ánh sáng, cuộn film, máy ảnh hoặc bấm biểu tượng thiết lập để nhập thông số buổi chụp nhé!';

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': _welcomeMessageVi,
      'time': '10:00 AM',
      'isWelcome': true,
      'isError': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _aiApiService = widget.aiApiService ?? AiApiService();
  }

  List<String> _buildSuggestedQuestions(BuildContext context) => [
        context.tr('Chân dung vintage ngoài trời', 'Outdoor vintage portrait'),
        context.tr('Chụp mẫu trong Studio', 'Studio model shoot'),
        context.tr(
          'Chụp phố đêm với Kodak Portra',
          'Night street photography with Kodak Portra',
        ),
        context.tr('Quy tắc Sunny 16?', 'Sunny 16 rule?'),
      ];

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Trích xuất các lượt hội thoại hợp lệ (user -> assistant) trước tin nhắn hiện tại.
  List<PhotographyChatMessageDTO> _buildConversationHistory() {
    final turns = <PhotographyChatMessageDTO>[];
    for (int i = 0; i < _messages.length; i++) {
      final msg = _messages[i];
      if (msg['isWelcome'] == true || msg['isError'] == true) continue;
      if (msg['isUser'] == true && i + 1 < _messages.length) {
        final next = _messages[i + 1];
        if (next['isUser'] == false &&
            next['isWelcome'] != true &&
            next['isError'] != true) {
          turns.add(
            PhotographyChatMessageDTO(
              role: 'user',
              content: (msg['text'] as String?) ?? '',
            ),
          );
          turns.add(
            PhotographyChatMessageDTO(
              role: 'assistant',
              content: (next['text'] as String?) ?? '',
            ),
          );
          i++;
        }
      }
    }
    return normalizePhotographyChatHistory(turns);
  }

  Future<void> _sendMessage(String text) async {
    final trimmed = text.trim();
    if (_isLoading || trimmed.isEmpty) return;

    final historyBeforeSend = _buildConversationHistory();

    setState(() {
      _messages.add({
        'isUser': true,
        'text': trimmed,
        'time': 'Vừa xong',
        'isError': false,
      });
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    final result = await _aiApiService.sendPhotographyChat(
      message: trimmed,
      history: historyBeforeSend,
      context: _chatContext.isEmpty ? null : _chatContext,
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (result['success'] == true) {
        _messages.add({
          'isUser': false,
          'text': result['reply'] as String,
          'time': 'Vừa xong',
          'isError': false,
        });
      } else {
        _messages.add({
          'isUser': false,
          'text': context.tr(
            'Rất tiếc, đã xảy ra lỗi: ${result['message']}',
            'Sorry, an error occurred: ${result['message']}',
          ),
          'time': 'Vừa xong',
          'isError': true,
        });
      }
    });

    _scrollToBottom();
  }

  Future<void> _generateStructuredGuide(String theme) async {
    final trimmedTheme = theme.trim();
    if (_isLoading || trimmedTheme.isEmpty) return;

    final equipmentParts = [
      if ((_chatContext.camera ?? '').trim().isNotEmpty)
        _chatContext.camera!.trim(),
      if ((_chatContext.lens ?? '').trim().isNotEmpty)
        _chatContext.lens!.trim(),
      if ((_chatContext.filmStock ?? '').trim().isNotEmpty)
        _chatContext.filmStock!.trim(),
    ];

    setState(() {
      _messages.add({
        'isUser': true,
        'text': context.tr(
          '[Hướng dẫn buổi chụp] $trimmedTheme',
          '[Shoot Guide] $trimmedTheme',
        ),
        'time': 'Vừa xong',
        'isError': false,
      });
      _isLoading = true;
    });
    _scrollToBottom();

    final result = await _aiApiService.getPhotographyGuide(
      theme: trimmedTheme,
      location: (_chatContext.location ?? '').trim().isNotEmpty
          ? _chatContext.location!.trim()
          : context.tr('Chưa xác định', 'Unspecified'),
      availableLight: (_chatContext.availableLight ?? '').trim().isNotEmpty
          ? _chatContext.availableLight!.trim()
          : context.tr('Ánh sáng tự nhiên', 'Natural light'),
      equipment: equipmentParts.isNotEmpty
          ? equipmentParts.join(', ')
          : context.tr('Máy 35mm', '35mm camera'),
      experienceLevel: (_chatContext.experienceLevel ?? '').trim().isNotEmpty
          ? _chatContext.experienceLevel!.trim()
          : 'Beginner',
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (result['success'] == true) {
        _messages.add({
          'isUser': false,
          'text': result['guide'] as String,
          'time': 'Vừa xong',
          'isError': false,
        });
      } else {
        _messages.add({
          'isUser': false,
          'text': context.tr(
            'Rất tiếc, đã xảy ra lỗi: ${result['message']}',
            'Sorry, an error occurred: ${result['message']}',
          ),
          'time': 'Vừa xong',
          'isError': true,
        });
      }
    });
    _scrollToBottom();
  }

  void _resetConversation() {
    if (_isLoading) return;
    setState(() {
      _messages
        ..clear()
        ..add({
          'isUser': false,
          'text': _welcomeMessageVi,
          'time': 'Vừa xong',
          'isWelcome': true,
          'isError': false,
        });
    });
  }

  Future<void> _openContextSheet() async {
    final subjectCtrl =
        TextEditingController(text: _chatContext.subject ?? '');
    final locationCtrl =
        TextEditingController(text: _chatContext.location ?? '');
    final lightCtrl =
        TextEditingController(text: _chatContext.availableLight ?? '');
    final filmCtrl =
        TextEditingController(text: _chatContext.filmStock ?? '');
    final cameraCtrl =
        TextEditingController(text: _chatContext.camera ?? '');
    final lensCtrl = TextEditingController(text: _chatContext.lens ?? '');
    String experience = (_chatContext.experienceLevel ?? '').trim().isNotEmpty
        ? _chatContext.experienceLevel!.trim()
        : 'Beginner';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            Widget buildField({
              required TextEditingController controller,
              required String label,
              required String hint,
              required int maxLength,
            }) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: controller,
                  maxLength: maxLength,
                  decoration: InputDecoration(
                    labelText: label,
                    hintText: hint,
                    counterText: '',
                    filled: true,
                    fillColor: sheetCtx.inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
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
                          color: sheetCtx.borderColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            sheetCtx.tr(
                              'Thông Số Buổi Chụp (Tùy Chọn)',
                              'Shoot Context (Optional)',
                            ),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: sheetCtx.textColor,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            subjectCtrl.clear();
                            locationCtrl.clear();
                            lightCtrl.clear();
                            filmCtrl.clear();
                            cameraCtrl.clear();
                            lensCtrl.clear();
                            setSheetState(() => experience = 'Beginner');
                          },
                          child: Text(sheetCtx.tr('Xóa trắng', 'Clear')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    buildField(
                      controller: subjectCtrl,
                      label: sheetCtx.tr('Chủ đề / Chủ thể', 'Subject / Theme'),
                      hint: sheetCtx.tr(
                        'VD: Chân dung áo dài cổ điển',
                        'e.g., Vintage portrait',
                      ),
                      maxLength: 200,
                    ),
                    buildField(
                      controller: locationCtrl,
                      label: sheetCtx.tr('Địa điểm', 'Location'),
                      hint: sheetCtx.tr(
                        'VD: Quán cà phê tối / Studio',
                        'e.g., Cozy cafe / Studio',
                      ),
                      maxLength: 150,
                    ),
                    buildField(
                      controller: lightCtrl,
                      label: sheetCtx.tr('Ánh sáng', 'Available light'),
                      hint: sheetCtx.tr(
                        'VD: Nắng chiều qua cửa sổ',
                        'e.g., Afternoon window light',
                      ),
                      maxLength: 200,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: buildField(
                            controller: filmCtrl,
                            label: sheetCtx.tr('Cuộn film', 'Film stock'),
                            hint: 'Kodak Portra 400',
                            maxLength: 100,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: buildField(
                            controller: cameraCtrl,
                            label: sheetCtx.tr('Máy ảnh', 'Camera'),
                            hint: 'Canon AE-1',
                            maxLength: 150,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: buildField(
                            controller: lensCtrl,
                            label: sheetCtx.tr('Ống kính', 'Lens'),
                            hint: '50mm f/1.8',
                            maxLength: 150,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: DropdownButtonFormField<String>(
                              initialValue: experience,
                              decoration: InputDecoration(
                                labelText: sheetCtx.tr(
                                  'Kinh nghiệm',
                                  'Experience',
                                ),
                                filled: true,
                                fillColor: sheetCtx.inputColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'Beginner',
                                  child: Text(
                                    sheetCtx.tr('Mới bắt đầu', 'Beginner'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Intermediate',
                                  child: Text(
                                    sheetCtx.tr('Trung bình', 'Intermediate'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'Advanced',
                                  child: Text(
                                    sheetCtx.tr('Nâng cao', 'Advanced'),
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setSheetState(() => experience = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final nextCtx = PhotographyChatContextDTO(
                                subject: subjectCtrl.text,
                                location: locationCtrl.text,
                                availableLight: lightCtrl.text,
                                filmStock: filmCtrl.text,
                                camera: cameraCtrl.text,
                                lens: lensCtrl.text,
                                experienceLevel: experience,
                              );
                              setState(() => _chatContext = nextCtx);
                              final theme = subjectCtrl.text.trim();
                              Navigator.pop(sheetCtx);
                              if (theme.isNotEmpty) {
                                _generateStructuredGuide(theme);
                              }
                            },
                            icon: const Icon(
                              Icons.menu_book_rounded,
                              size: 18,
                            ),
                            label: Text(
                              sheetCtx.tr(
                                'Tạo Shot Guide',
                                'Generate Guide',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              setState(() {
                                _chatContext = PhotographyChatContextDTO(
                                  subject: subjectCtrl.text,
                                  location: locationCtrl.text,
                                  availableLight: lightCtrl.text,
                                  filmStock: filmCtrl.text,
                                  camera: cameraCtrl.text,
                                  lens: lensCtrl.text,
                                  experienceLevel: experience,
                                );
                              });
                              Navigator.pop(sheetCtx);
                            },
                            child: Text(
                              sheetCtx.tr('Lưu ngữ cảnh', 'Save context'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final suggestedQuestions = _buildSuggestedQuestions(context);
    final hasActiveContext = !_chatContext.isEmpty;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(context.tr('Trợ Lý AI Film', 'Film AI Assistant')),
        actions: [
          IconButton(
            tooltip: context.tr('Thông số buổi chụp', 'Shoot context'),
            onPressed: _openContextSheet,
            icon: Badge(
              isLabelVisible: hasActiveContext,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          if (_messages.length > 1)
            IconButton(
              tooltip: context.tr('Làm mới hội thoại', 'Clear chat'),
              onPressed: _isLoading ? null : _resetConversation,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          // Suggested Questions Chips Row
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: context.cardColor,
              border: Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: SizedBox(
              height: 36,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                physics: const BouncingScrollPhysics(),
                itemCount: suggestedQuestions.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ActionChip(
                      label: Text(suggestedQuestions[index]),
                      backgroundColor: AppColors.primarySoft,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.bold,
                      ),
                      onPressed: () => _sendMessage(suggestedQuestions[index]),
                    ),
                  );
                },
              ),
            ),
          ),

          // Messages Feed
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              itemCount: _messages.length + (_isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isLoading) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: context.inputColor,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            context.tr(
                              'AI đang phân tích...',
                              'AI is analyzing...',
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.primary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                final isUser = msg['isUser'] as bool;
                final rawText = msg['text'] as String;
                final displayText = msg['isWelcome'] == true
                    ? context.tr(
                        _welcomeMessageVi,
                        'Hello! I am your Film Photography AI Assistant. Chat back and forth about composition, light, film stocks, or tap the tune icon to configure your shoot context!',
                      )
                    : rawText;
                final rawTime = msg['time'] as String;
                final displayTime = rawTime == 'Vừa xong'
                    ? context.tr('Vừa xong', 'Just now')
                    : rawTime;

                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.78,
                    ),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: isUser ? AppColors.primaryGradient : null,
                      color: isUser ? null : context.cardColor,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(isUser ? 20 : 4),
                        bottomRight: Radius.circular(isUser ? 4 : 20),
                      ),
                      border: isUser
                          ? null
                          : Border.all(color: context.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: isUser
                              ? AppColors.primary.withValues(alpha: 0.2)
                              : Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isUser)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                context.tr(
                                  'Trợ Lý AI Film',
                                  'Film AI Assistant',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        if (!isUser) const SizedBox(height: 8),
                        Text(
                          displayText,
                          style: TextStyle(
                            color: isUser ? Colors.white : context.textColor,
                            fontSize: 15,
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Text(
                            displayTime,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color:
                                  isUser ? Colors.white70 : AppColors.textHint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Input Bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      maxLength: 1200,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: context.tr(
                          'Hỏi AI về kỹ thuật, tráng film...',
                          'Ask AI about film techniques, developing...',
                        ),
                        hintStyle: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textHint,
                        ),
                        filled: true,
                        fillColor: context.inputColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => _sendMessage(_messageController.text),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
