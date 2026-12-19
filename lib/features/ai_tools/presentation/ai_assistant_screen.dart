import 'dart:async';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:toastification/toastification.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';
import '../services/ai_chat_session_storage.dart';
import '../services/ai_tts_service.dart';
import '../widgets/ai_chat_input_bar.dart';
import '../widgets/ai_chat_sessions_sheet.dart';
import '../widgets/ai_loading_bubble.dart';
import '../widgets/ai_message_bubble.dart';
import '../widgets/ai_shoot_context_sheet.dart';
import '../widgets/ai_suggested_questions_bar.dart';

class AIAssistantScreen extends StatefulWidget {
  final AiApiService? aiApiService;
  final AiChatSessionStorage? sessionStorage;

  const AIAssistantScreen({
    super.key,
    this.aiApiService,
    this.sessionStorage,
  });

  @override
  State<AIAssistantScreen> createState() => _AIAssistantScreenState();
}

class _AIAssistantScreenState extends State<AIAssistantScreen> {
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  late final AiApiService _aiApiService;
  late final AiChatSessionStorage _sessionStorage;
  final AiTtsService _ttsService = AiTtsService();

  bool _isLoading = false;
  Timer? _typingTimer;
  int? _editingMessageIndex;
  int? _redoingMessageIndex;
  PhotographyChatContextDTO _chatContext = const PhotographyChatContextDTO();

  List<AiChatSession> _savedSessions = [];
  late String _activeSessionId;
  String? _activeSessionCustomTitle;

  static const String _welcomeMessageVi =
      'Xin chào! Tôi là Trợ Lý Nhiếp Ảnh Film AI. Bạn có thể trò chuyện trực tiếp nhiều lượt về bố cục, ánh sáng, cuộn film, máy ảnh hoặc bấm biểu tượng thiết lập để nhập thông số buổi chụp nhé!';

  final List<AiChatMessageModel> _messages = [];

  bool get _isStreaming => _typingTimer != null;
  bool get _isBusy => _isLoading || _isStreaming;
  bool get _hasUserMessages => _messages.any((m) => m.isUser);

  static String _generateSessionId() =>
      DateTime.now().microsecondsSinceEpoch.toString();

  AiChatMessageModel _createWelcomeMessage({String time = '10:00 AM'}) {
    return AiChatMessageModel(
      isUser: false,
      fullText: _welcomeMessageVi,
      time: time,
      isWelcome: true,
    );
  }

  @override
  void initState() {
    super.initState();
    _aiApiService = widget.aiApiService ?? AiApiService();
    _sessionStorage = widget.sessionStorage ?? AiChatSessionStorage();
    _activeSessionId = _generateSessionId();
    _messages.add(_createWelcomeMessage());
    _loadSavedSessions();
  }

  Future<void> _loadSavedSessions() async {
    final sessions = await _sessionStorage.loadSessions();
    if (!mounted) return;
    setState(() {
      _savedSessions = sessions;
      if (sessions.isNotEmpty && !_hasUserMessages) {
        final latest = sessions.first;
        _activeSessionId = latest.id;
        _activeSessionCustomTitle =
            latest.isCustomTitle ? latest.title : null;
        _chatContext = latest.chatContext;
        _messages
          ..clear()
          ..addAll(latest.messages);
      }
    });
    if (sessions.isNotEmpty) {
      _scrollToBottom(animated: false);
    }
  }

  Future<void> _persistCurrentSession() async {
    if (!_hasUserMessages) return;
    final hasCustomTitle = _activeSessionCustomTitle != null &&
        _activeSessionCustomTitle!.trim().isNotEmpty;
    final session = AiChatSession(
      id: _activeSessionId,
      title: hasCustomTitle
          ? _activeSessionCustomTitle!.trim()
          : AiChatSessionStorage.buildTitleFromMessages(_messages),
      isCustomTitle: hasCustomTitle,
      updatedAt: DateTime.now(),
      messages: List<AiChatMessageModel>.from(_messages),
      chatContext: _chatContext,
    );
    final updated = await _sessionStorage.saveSession(session);
    if (!mounted) return;
    setState(() => _savedSessions = updated);
  }

  void _startNewSession() {
    if (_isLoading) return;
    _ttsService.stop();
    _typingTimer?.cancel();
    _typingTimer = null;
    setState(() {
      _editingMessageIndex = null;
      _activeSessionId = _generateSessionId();
      _activeSessionCustomTitle = null;
      _chatContext = const PhotographyChatContextDTO();
      _messages
        ..clear()
        ..add(_createWelcomeMessage(time: 'Vừa xong'));
    });
    _messageController.clear();
  }

  void _selectSession(AiChatSession session) {
    if (_isLoading) return;
    _ttsService.stop();
    _typingTimer?.cancel();
    _typingTimer = null;
    setState(() {
      _editingMessageIndex = null;
      _activeSessionId = session.id;
      _activeSessionCustomTitle =
          session.isCustomTitle ? session.title : null;
      _chatContext = session.chatContext;
      _messages
        ..clear()
        ..addAll(
          session.messages.map(
            (m) => AiChatMessageModel(
              isUser: m.isUser,
              fullText: m.fullText,
              variants: m.variants,
              activeVariantIndex: m.activeVariantIndex,
              displayedText: m.fullText,
              time: m.time,
              isWelcome: m.isWelcome,
              isError: m.isError,
              guideTheme: m.guideTheme,
              isStreaming: false,
            ),
          ),
        );
    });
    _messageController.clear();
    _scrollToBottom(animated: false);
  }

  Future<List<AiChatSession>> _renameSession(
    String sessionId,
    String newTitle,
  ) async {
    final updated = await _sessionStorage.renameSession(sessionId, newTitle);
    if (!mounted) return updated;
    setState(() {
      _savedSessions = updated;
      if (_activeSessionId == sessionId) {
        final trimmed = newTitle.trim();
        _activeSessionCustomTitle = trimmed.isNotEmpty ? trimmed : null;
      }
    });
    return updated;
  }

  Future<List<AiChatSession>> _deleteSession(String sessionId) async {
    final remaining = await _sessionStorage.deleteSession(sessionId);
    if (!mounted) return remaining;

    setState(() {
      _savedSessions = remaining;
      if (_activeSessionId == sessionId) {
        _typingTimer?.cancel();
        _typingTimer = null;
        _editingMessageIndex = null;
        if (remaining.isNotEmpty) {
          final next = remaining.first;
          _activeSessionId = next.id;
          _activeSessionCustomTitle =
              next.isCustomTitle ? next.title : null;
          _chatContext = next.chatContext;
          _messages
            ..clear()
            ..addAll(next.messages);
        } else {
          _activeSessionId = _generateSessionId();
          _activeSessionCustomTitle = null;
          _chatContext = const PhotographyChatContextDTO();
          _messages
            ..clear()
            ..add(_createWelcomeMessage(time: 'Vừa xong'));
        }
      }
    });
    return remaining;
  }

  void _openSessionsSheet() {
    if (_isLoading) return;
    showAiChatSessionsSheet(
      context: context,
      initialSessions: _savedSessions,
      activeSessionId: _hasUserMessages ? _activeSessionId : null,
      onSelectSession: _selectSession,
      onNewSession: _startNewSession,
      onRenameSession: _renameSession,
      onDeleteSession: _deleteSession,
    );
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
    _ttsService.stop();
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
    final redoIdx = _redoingMessageIndex;
    late final int messageIndex;

    setState(() {
      _isLoading = false;
      _redoingMessageIndex = null;
      if (redoIdx != null &&
          redoIdx >= 0 &&
          redoIdx < _messages.length &&
          !_messages[redoIdx].isUser) {
        _messages[redoIdx].appendVariant(fullReply, startStreaming: true);
        messageIndex = redoIdx;
      } else {
        final msg = AiChatMessageModel(
          isUser: false,
          fullText: fullReply,
          displayedText: '',
          time: 'Vừa xong',
          isStreaming: true,
        );
        _messages.add(msg);
        messageIndex = _messages.length - 1;
      }
    });

    // Lưu ngay fullText vào local storage để không mất nội dung nếu thoát giữa chừng
    _persistCurrentSession();

    _scrollToBottom();
    _startTypewriterEffect(messageIndex);
  }

  void _handleAiReplyError(Object? errorMessage) {
    final wasRedoing = _redoingMessageIndex != null;
    setState(() {
      _isLoading = false;
      _redoingMessageIndex = null;
      if (!wasRedoing) {
        _messages.add(
          AiChatMessageModel(
            isUser: false,
            fullText: context.tr(
              'Rất tiếc, đã xảy ra lỗi: $errorMessage',
              'Sorry, an error occurred: $errorMessage',
            ),
            time: 'Vừa xong',
            isError: true,
          ),
        );
      }
    });
    if (wasRedoing) {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Không thể tạo lại phản hồi', 'Unable to regenerate'),
        ),
        description: Text('$errorMessage'),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    } else {
      _persistCurrentSession();
      _scrollToBottom();
    }
  }

  Future<void> _toggleSpeakMessage(String key, String text) async {
    final ok = await _ttsService.toggleSpeak(key: key, rawText: text);
    if (!ok && mounted) {
      toastification.show(
        context: context,
        type: ToastificationType.warning,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Không thể phát giọng nói', 'Unable to play speech'),
        ),
        description: Text(
          context.tr(
            'Thiết bị chưa hỗ trợ hoặc chưa cài gói giọng nói.',
            'Text-to-speech is unavailable on this device.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  void _switchAiVariant(int msgIndex, int delta) {
    if (_isBusy || msgIndex < 0 || msgIndex >= _messages.length) return;
    final msg = _messages[msgIndex];
    if (msg.isUser || !msg.hasMultipleVariants) return;
    final nextIndex = msg.activeVariantIndex + delta;
    if (nextIndex < 0 || nextIndex >= msg.variantCount) return;

    _ttsService.stop();
    setState(() => msg.selectVariant(nextIndex));
    _persistCurrentSession();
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
      _handleAiReplyError(result['message']);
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
      ..._chatContext.nonEmptyAdditionalEquipment,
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
      _handleAiReplyError(result['message']);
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
        AiChatMessageModel(
          isUser: true,
          fullText: trimmed,
          time: 'Vừa xong',
        ),
      );
      _isLoading = true;
    });

    _messageController.clear();
    _inputFocusNode.unfocus();
    _persistCurrentSession();
    _scrollToBottom();

    await _requestChatReply(prompt: trimmed, history: historyBeforeSend);
  }

  Future<void> _redoAiResponse(int aiIndex) async {
    if (_isBusy || aiIndex <= 0 || aiIndex >= _messages.length) return;
    final aiMsg = _messages[aiIndex];
    if (aiMsg.isUser || aiMsg.isWelcome) return;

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
      if (aiIndex + 1 < _messages.length) {
        _messages.removeRange(aiIndex + 1, _messages.length);
      }
      if (aiMsg.isError) {
        // Nếu phản hồi trước là lỗi thì thay thế hẳn bằng phản hồi mới
        _messages.removeAt(aiIndex);
        _redoingMessageIndex = null;
      } else {
        // Giữ lại các phiên bản phản hồi trước để người dùng chuyển đổi qua lại
        _redoingMessageIndex = aiIndex;
      }
      _isLoading = true;
    });
    _persistCurrentSession();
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

    final summaryMessage = buildShotGuideSummaryMessage(
      theme: trimmedTheme,
      shootContext: _chatContext,
      isEnglish: context.isEnglish,
    );

    setState(() {
      _editingMessageIndex = null;
      _messages.add(
        AiChatMessageModel(
          isUser: true,
          fullText: summaryMessage,
          time: 'Vừa xong',
          guideTheme: trimmedTheme,
        ),
      );
      _isLoading = true;
    });
    _persistCurrentSession();
    _scrollToBottom();

    await _requestGuideReply(trimmedTheme);
  }

  Future<void> _openContextSheet() async {
    final result = await showAiShootContextSheet(
      context: context,
      initialContext: _chatContext,
      onContextChanged: (updatedContext) {
        if (!mounted) return;
        setState(() => _chatContext = updatedContext);
        if (_hasUserMessages) {
          _persistCurrentSession();
        }
      },
    );
    if (!mounted || result == null) return;

    setState(() => _chatContext = result.context);
    if (_hasUserMessages) {
      _persistCurrentSession();
    }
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
            tooltip: context.tr('Lịch sử trò chuyện', 'Chat history'),
            onPressed: _isLoading ? null : _openSessionsSheet,
            icon: Badge(
              isLabelVisible: _savedSessions.isNotEmpty,
              label: Text('${_savedSessions.length}'),
              child: const Icon(Icons.history_rounded),
            ),
          ),
          if (_hasUserMessages)
            IconButton(
              tooltip: context.tr('Cuộc trò chuyện mới', 'New chat'),
              onPressed: _isLoading ? null : _startNewSession,
              icon: const Icon(Icons.add_comment_outlined),
            ),
          IconButton(
            tooltip: context.tr('Thông số buổi chụp', 'Shoot context'),
            onPressed: _openContextSheet,
            icon: Badge(
              isLabelVisible: hasActiveContext,
              child: const Icon(Icons.tune_rounded),
            ),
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
                final canSpeak = !msg.isUser && !msg.isStreaming;
                final speakKey =
                    '$_activeSessionId:$index:${msg.activeVariantIndex}';

                return ValueListenableBuilder<String?>(
                  valueListenable: _ttsService.speakingKey,
                  builder: (context, activeSpeakingKey, _) {
                    final isSpeaking = activeSpeakingKey == speakKey;
                    return AiMessageBubble(
                      isUser: msg.isUser,
                      text: displayText,
                      timeLabel: displayTime,
                      isStreaming: msg.isStreaming,
                      isEditing: _editingMessageIndex == index,
                      isSpeaking: isSpeaking,
                      variantIndex: msg.activeVariantIndex,
                      variantCount: msg.variantCount,
                      onPreviousVariant: !_isBusy
                          ? () => _switchAiVariant(index, -1)
                          : null,
                      onNextVariant: !_isBusy
                          ? () => _switchAiVariant(index, 1)
                          : null,
                      onSpeakToggle: canSpeak
                          ? () => _toggleSpeakMessage(speakKey, displayText)
                          : null,
                      onCopy: canCopy ? () => _copyMessage(msg.fullText) : null,
                      onEdit: canEdit ? () => _startEditingMessage(index) : null,
                      onRedo: canRedo ? () => _redoAiResponse(index) : null,
                    );
                  },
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

/// Liệt kê các thông số buổi chụp người dùng đã nhập khi bấm "Tạo Shot Guide".
String buildShotGuideSummaryMessage({
  required String theme,
  required PhotographyChatContextDTO shootContext,
  required bool isEnglish,
}) {
  final lines = <String>[
    isEnglish ? 'Shot Guide:' : 'Tạo Shot Guide:',
  ];

  void addLine(String labelVi, String labelEn, String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return;
    lines.add('• ${isEnglish ? labelEn : labelVi}: $trimmed');
  }

  addLine('Chủ đề / Chủ thể', 'Subject / Theme', theme);
  addLine('Địa điểm', 'Location', shootContext.location);
  addLine('Ánh sáng', 'Available light', shootContext.availableLight);
  addLine('Máy ảnh', 'Camera', shootContext.camera);
  addLine('Ống kính', 'Lens', shootContext.lens);
  addLine('Cuộn film', 'Film stock', shootContext.filmStock);

  const additionalLabels = <String, (String, String)>{
    'flash': ('Đèn flash', 'Flash'),
    'tripod': ('Chân máy', 'Tripod'),
    'filter': ('Kính lọc', 'Filter'),
    'lightMeter': ('Đo sáng', 'Light meter'),
    'other': ('Phụ kiện khác', 'Other gear'),
  };
  for (final entry in shootContext.additionalEquipment.entries) {
    final label = additionalLabels[entry.key] ?? ('Phụ kiện', 'Equipment');
    addLine(label.$1, label.$2, entry.value);
  }

  final expRaw = (shootContext.experienceLevel ?? '').trim().toLowerCase();
  final expLabel = switch (expRaw) {
    'intermediate' => isEnglish ? 'Intermediate' : 'Trung bình',
    'advanced' => isEnglish ? 'Advanced' : 'Nâng cao',
    'beginner' => isEnglish ? 'Beginner' : 'Mới bắt đầu',
    _ => '',
  };
  addLine('Kinh nghiệm', 'Experience', expLabel);

  return lines.join('\n');
}
