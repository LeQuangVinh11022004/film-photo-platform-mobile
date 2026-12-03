import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';

class AIAssistantScreen extends StatefulWidget {
  const AIAssistantScreen({super.key});

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AiApiService _aiApiService = AiApiService();
  
  bool _isLoading = false;

  static const String _welcomeMessageVi =
      'Xin chào! Tôi là Trợ Lý Nhiếp Ảnh Film AI. Hãy chia sẻ thông số buổi chụp (chủ đề, địa điểm, ánh sáng...) để tôi gợi ý cách set up phù hợp nhất nhé!';

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': _welcomeMessageVi,
      'time': '10:00 AM',
      'isWelcome': true,
    },
  ];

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

  Future<void> _sendMessage(String text) async {
    if (_isLoading || text.trim().isEmpty) return;

    setState(() {
      _messages.add({
        'isUser': true,
        'text': text.trim(),
        'time': 'Vừa xong',
      });
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    // Call Real API
    final result = await _aiApiService.getPhotographyGuide(
      theme: text.trim(),
      location: context.tr('Chưa xác định', 'Unspecified'),
      availableLight: context.tr('Ánh sáng tự nhiên', 'Natural light'),
      equipment: context.tr('Máy 35mm', '35mm camera'),
      experienceLevel: 'Beginner',
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      if (result['success']) {
        _messages.add({
          'isUser': false,
          'text': result['guide'],
          'time': 'Vừa xong',
        });
      } else {
        _messages.add({
          'isUser': false,
          'text': context.tr(
            'Rất tiếc, đã xảy ra lỗi: ${result['message']}',
            'Sorry, an error occurred: ${result['message']}',
          ),
          'time': 'Vừa xong',
        });
      }
    });
    
    _scrollToBottom();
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
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(context.tr('Trợ Lý AI Film', 'Film AI Assistant')),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      labelStyle: const TextStyle(fontSize: 12, color: AppColors.primaryDark, fontWeight: FontWeight.bold),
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
                // Khối Loading
                if (index == _messages.length && _isLoading) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                          const SizedBox(width: 12),
                          Text(
                            context.tr('AI đang phân tích...', 'AI is analyzing...'),
                            style: const TextStyle(fontSize: 13, color: AppColors.primary, fontStyle: FontStyle.italic),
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
                        'Hello! I am your Film Photography AI Assistant. Share your shoot details (theme, location, lighting...) and I will suggest the best setup for you!',
                      )
                    : rawText;
                final rawTime = msg['time'] as String;
                final displayTime = rawTime == 'Vừa xong'
                    ? context.tr('Vừa xong', 'Just now')
                    : rawTime;

                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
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
                      border: isUser ? null : Border.all(color: context.borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: isUser ? AppColors.primary.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.03),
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
                              const Icon(Icons.auto_awesome, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                context.tr('Trợ Lý AI Film', 'Film AI Assistant'),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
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
                              color: isUser ? Colors.white70 : AppColors.textHint,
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
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, -4)),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: context.tr(
                          'Hỏi AI về kỹ thuật, tráng film...',
                          'Ask AI about film techniques, developing...',
                        ),
                        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
                        filled: true,
                        fillColor: context.inputColor,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => _sendMessage(_messageController.text),
                    child: Container(
                      padding: EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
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


