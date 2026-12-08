import 'dart:async';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:toastification/toastification.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';
import '../widgets/ai_chat_input_bar.dart';
import '../widgets/ai_loading_bubble.dart';
import '../widgets/ai_message_bubble.dart';
import '../widgets/ai_shoot_context_sheet.dart';
import '../widgets/ai_suggested_questions_bar.dart';

class AIAssistantScreen extends StatefulWidget {
  final AiApiService? aiApiService;

  const AIAssistantScreen({super.key, this.aiApiService});

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _ChatMessage {
  final bool isUser;
  final String fullText;
  String displayedText;
  final String time;
  final bool isWelcome;
  final bool isError;
  final String? guideTheme;
  bool isStreaming;

  _ChatMessage({
    required this.isUser,
    required this.fullText,
    String? displayedText,
    required this.time,
    this.isWelcome = false,
    this.isError = false,
    this.guideTheme,
    this.isStreaming = false,
  }) : displayedText = displayedText ?? fullText;
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late final AiApiService _aiApiService;

  bool _isLoading = false;
  Timer? _typingTimer;
  int? _editingMessageIndex;
  PhotographyChatContextDTO _chatContext = const PhotographyChatContextDTO();

  static const String _welcomeMessageVi =
      'Xin chào! Tôi là Trợ Lý Nhiếp Ảnh Film AI. Bạn có thể trò chuyện trực tiếp nhiều lượt về bố cục, ánh sáng, cuộn film, máy ảnh hoặc bấm biểu tượng thiết lập để nhập thông số buổi chụp nhé!';

  final List<_ChatMessage> _messages = [
    _ChatMessage(
      isUser: false,
      fullText: _welcomeMessageVi,
      time: '10:00 AM',
      isWelcome: true,
    ),
  ];

  bool get _isStreaming => _typingTimer != null;
  bool get _isBusy => _isLoading || _isStreaming;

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
    _typingTimer?.cancel();
    _messageController.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Trích xuất các lượt hội thoại hợp lệ (user -> assistant) trước [endExclusive].
  List<PhotographyChatMessageDTO> _buildConversationHistory({
    int? endExclusive,
  }) {
    final limit = (endExclusive ?? _messages.length).clamp(0, _messages.length);
    final turns = <PhotographyChatMessageDTO>[];
    for (int i = 0; i < limit; i++) {
      final msg = _messages[i];
      if (msg.isWelcome || msg.isError) continue;
      if (msg.isUser && i + 1 < limit) {
        final next = _messages[i + 1];
        if (!next.isUser && !next.isWelcome && !next.isError) {
          turns.add(
            PhotographyChatMessageDTO(role: 'user', content: msg.fullText),
          );
          turns.add(
            PhotographyChatMessageDTO(
              role: 'assistant',
              content: next.fullText,
            ),
          );
          i++;
        }
      }
    }
    return normalizePhotographyChatHistory(turns);
  }

  Future<void> _copyMessage(String text) async {
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    toastification.show(
      context: context,
      type: ToastificationType.success,
      style: ToastificationStyle.flatColored,
      title: Text(context.tr('Đã sao chép', 'Copied')),
      alignment: Alignment.topCenter,
      autoCloseDuration: const Duration(milliseconds: 1600),
      showProgressBar: false,
    );
  }

  void _startEditingMessage(int index) {
    if (_isBusy || index < 0 || index >= _messages.length) return;
    final msg = _messages[index];
    if (!msg.isUser) return;

    final editableText = msg.guideTheme ?? msg.fullText;
    setState(() => _editingMessageIndex = index);
    _messageController
      ..text = editableText
      ..selection = TextSelection.fromPosition(
        TextPosition(offset: editableText.length),
      );
    _inputFocusNode.requestFocus();
  }

  void _cancelEditing() {
    if (_editingMessageIndex == null) return;
    setState(() => _editingMessageIndex = null);
    _messageController.clear();
    _inputFocusNode.unfocus();
  }

  void _appendStreamingAiReply(String fullReply) {
    final msg = _ChatMessage(
      isUser: false,
      fullText: fullReply,
      displayedText: '',
      time: 'Vừa xong',
      isStreaming: true,
    );

    setState(() {
      _isLoading = false;
      _messages.add(msg);
    });

    final messageIndex = _messages.length - 1;
    _scrollToBottom();
    _startTypewriterEffect(messageIndex);
  }

  void _startTypewriterEffect(int messageIndex) {
    _typingTimer?.cancel();
    if (messageIndex < 0 || messageIndex >= _messages.length) return;

    final target = _messages[messageIndex];
    final graphemes = target.fullText.characters.toList();
    if (graphemes.isEmpty) {
      setState(() {
        target.displayedText = target.fullText;
        target.isStreaming = false;
      });
      return;
    }

    final charsPerTick = (graphemes.length / 180).ceil().clamp(2, 10);
    var cursor = 0;

    _typingTimer = Timer.periodic(const Duration(milliseconds: 20), (timer) {
      if (!mounted || messageIndex >= _messages.length) {
        timer.cancel();
        _typingTimer = null;
        return;
      }

      final shouldStickToBottom = _isNearBottom();
      cursor = (cursor + charsPerTick).clamp(0, graphemes.length);
      final done = cursor >= graphemes.length;

      setState(() {
        target.displayedText =
            done ? target.fullText : graphemes.take(cursor).join();
        if (done) {
          target.isStreaming = false;
        }
      });

      if (done) {
        timer.cancel();
        _typingTimer = null;
      }

      if (shouldStickToBottom) {
        _scrollToBottom(animated: false);
      }
    });
  }

  void _stopStreaming() {
    if (_typingTimer == null) return;
    _typingTimer?.cancel();
    _typingTimer = null;
    setState(() {
      for (final msg in _messages) {
        if (msg.isStreaming) {
          msg.displayedText = msg.fullText;
          msg.isStreaming = false;
        }
      }
    });
    _scrollToBottom();
  }

  Future<void> _requestChatReply({
    required String prompt,
    required List<PhotographyChatMessageDTO> history,
  }) async {
    final result = await _aiApiService.sendPhotographyChat(
      message: prompt,
      history: history,
      context: _chatContext.isEmpty ? null : _chatContext,
    );

    if (!mounted) return;

    if (result['success'] == true) {
      _appendStreamingAiReply(result['reply'] as String);
    } else {
      setState(() {
        _isLoading = false;
        _messages.add(
          _ChatMessage(
            isUser: false,
            fullText: context.tr(
              'Rất tiếc, đã xảy ra lỗi: ${result['message']}',
              'Sorry, an error occurred: ${result['message']}',
            ),
            time: 'Vừa xong',
            isError: true,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  Future<void> _requestGuideReply(String theme) async {
    final equipmentParts = [
      if ((_chatContext.camera ?? '').trim().isNotEmpty)
        _chatContext.camera!.trim(),
      if ((_chatContext.lens ?? '').trim().isNotEmpty)
        _chatContext.lens!.trim(),
      if ((_chatContext.filmStock ?? '').trim().isNotEmpty)
        _chatContext.filmStock!.trim(),
    ];

    final result = await _aiApiService.getPhotographyGuide(
      theme: theme,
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

    if (result['success'] == true) {
      _appendStreamingAiReply(result['guide'] as String);
    } else {
      setState(() {
        _isLoading = false;
        _messages.add(
          _ChatMessage(
            isUser: false,
            fullText: context.tr(
              'Rất tiếc, đã xảy ra lỗi: ${result['message']}',
              'Sorry, an error occurred: ${result['message']}',
            ),
            time: 'Vừa xong',
            isError: true,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  Future<void> _sendMessage(String text) async {
    final trimmed = text.trim();
    if (_isBusy || trimmed.isEmpty) return;

    final editIndex = _editingMessageIndex;
    final bool wasEditingGuide = editIndex != null &&
        editIndex >= 0 &&
        editIndex < _messages.length &&
        _messages[editIndex].guideTheme != null;

    if (editIndex != null && editIndex >= 0 && editIndex < _messages.length) {
      if (wasEditingGuide) {
        setState(() {
          _messages.removeRange(editIndex, _messages.length);
          _editingMessageIndex = null;
        });
        _messageController.clear();
        _inputFocusNode.unfocus();
        await _generateStructuredGuide(trimmed);
        return;
      }
    }

    final historyBeforeSend = _buildConversationHistory(
      endExclusive: editIndex,
    );

    setState(() {
      if (editIndex != null && editIndex >= 0 && editIndex < _messages.length) {
        _messages.removeRange(editIndex, _messages.length);
      }
      _editingMessageIndex = null;
      _messages.add(
        _ChatMessage(
          isUser: true,
          fullText: trimmed,
          time: 'Vừa xong',
        ),
      );
      _isLoading = true;
    });

    _messageController.clear();
    _inputFocusNode.unfocus();
    _scrollToBottom();

    await _requestChatReply(prompt: trimmed, history: historyBeforeSend);
  }

  Future<void> _redoAiResponse(int aiIndex) async {
    if (_isBusy || aiIndex <= 0 || aiIndex >= _messages.length) return;
    final aiMsg = _messages[aiIndex];
    if (aiMsg.isUser || aiMsg.isWelcome) return;

    // Tìm tin nhắn user gần nhất trước phản hồi AI này
    int userIndex = aiIndex - 1;
    while (userIndex >= 0 && !_messages[userIndex].isUser) {
      userIndex--;
    }
    if (userIndex < 0) return;

    final userMsg = _messages[userIndex];
    final historyBeforeUser = _buildConversationHistory(
      endExclusive: userIndex,
    );

    setState(() {
      _editingMessageIndex = null;
      _messages.removeRange(aiIndex, _messages.length);
      _isLoading = true;
    });
    _scrollToBottom();

    if (userMsg.guideTheme != null && userMsg.guideTheme!.isNotEmpty) {
      await _requestGuideReply(userMsg.guideTheme!);
    } else {
      await _requestChatReply(
        prompt: userMsg.fullText,
        history: historyBeforeUser,
      );
    }
  }

  Future<void> _generateStructuredGuide(String theme) async {
    final trimmedTheme = theme.trim();
    if (_isBusy || trimmedTheme.isEmpty) return;

    setState(() {
      _editingMessageIndex = null;
      _messages.add(
        _ChatMessage(
          isUser: true,
          fullText: context.tr(
            '[Hướng dẫn buổi chụp] $trimmedTheme',
            '[Shoot Guide] $trimmedTheme',
          ),
          time: 'Vừa xong',
          guideTheme: trimmedTheme,
        ),
      );
      _isLoading = true;
    });
    _scrollToBottom();

    await _requestGuideReply(trimmedTheme);
  }

  void _resetConversation() {
    if (_isLoading) return;
    _typingTimer?.cancel();
    _typingTimer = null;
    setState(() {
      _editingMessageIndex = null;
      _messages
        ..clear()
        ..add(
          _ChatMessage(
            isUser: false,
            fullText: _welcomeMessageVi,
            time: 'Vừa xong',
            isWelcome: true,
          ),
        );
    });
    _messageController.clear();
  }

  Future<void> _openContextSheet() async {
    final result = await showAiShootContextSheet(
      context: context,
      initialContext: _chatContext,
    );
    if (!mounted || result == null) return;

    setState(() => _chatContext = result.context);
    final theme = result.generateGuideTheme;
    if (theme != null && theme.isNotEmpty) {
      _generateStructuredGuide(theme);
    }
  }

  bool _isNearBottom() {
    if (!_scrollController.hasClients) return true;
    final position = _scrollController.position;
    return (position.maxScrollExtent - position.pixels) <= 80;
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final targetOffset = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(targetOffset);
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
          AiSuggestedQuestionsBar(
            questions: suggestedQuestions,
            enabled: !_isBusy,
            onQuestionTap: _sendMessage,
          ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              itemCount: _messages.length + (_isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isLoading) {
                  return const AiLoadingBubble();
                }

                final msg = _messages[index];
                final displayText = msg.isWelcome
                    ? context.tr(
                        _welcomeMessageVi,
                        'Hello! I am your Film Photography AI Assistant. Chat back and forth about composition, light, film stocks, or tap the tune icon to configure your shoot context!',
                      )
                    : msg.displayedText;
                final displayTime = msg.time == 'Vừa xong'
                    ? context.tr('Vừa xong', 'Just now')
                    : msg.time;

                final canEdit = msg.isUser && !_isBusy;
                final canRedo = !msg.isUser && !msg.isWelcome && !_isBusy;
                final canCopy = !msg.isWelcome && !msg.isStreaming;

                return AiMessageBubble(
                  isUser: msg.isUser,
                  text: displayText,
                  timeLabel: displayTime,
                  isStreaming: msg.isStreaming,
                  isEditing: _editingMessageIndex == index,
                  onCopy: canCopy ? () => _copyMessage(msg.fullText) : null,
                  onEdit: canEdit ? () => _startEditingMessage(index) : null,
                  onRedo: canRedo ? () => _redoAiResponse(index) : null,
                );
              },
            ),
          ),
          AiChatInputBar(
            controller: _messageController,
            focusNode: _inputFocusNode,
            isBusy: _isBusy,
            isStreaming: _isStreaming,
            isEditing: _editingMessageIndex != null,
            onSend: _sendMessage,
            onStopStreaming: _stopStreaming,
            onCancelEdit: _cancelEditing,
          ),
        ],
      ),
    );
  }
}
