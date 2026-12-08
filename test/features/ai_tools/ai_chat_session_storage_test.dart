import 'package:film_photography_platform/features/ai_tools/services/ai_api_service.dart';
import 'package:film_photography_platform/features/ai_tools/services/ai_chat_session_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saves, loads, sorts by updatedAt, and isolates sessions by userId',
      () async {
    final storage = AiChatSessionStorage();

    final s1 = AiChatSession(
      id: 's1',
      title: 'Chụp phố đêm',
      updatedAt: DateTime(2026, 12, 8, 10, 0),
      messages: [
        AiChatMessageModel(
          isUser: true,
          fullText: 'Chụp phố đêm với Portra 400?',
          time: '10:00',
        ),
        AiChatMessageModel(
          isUser: false,
          fullText: 'Bạn nên mở khẩu lớn f/1.8 - f/2.8...',
          time: '10:00',
        ),
      ],
      chatContext: const PhotographyChatContextDTO(
        filmStock: 'Kodak Portra 400',
        camera: 'Canon AE-1',
      ),
    );

    final s2 = AiChatSession(
      id: 's2',
      title: 'Quy tắc Sunny 16',
      updatedAt: DateTime(2026, 12, 8, 12, 0),
      messages: [
        AiChatMessageModel(
          isUser: true,
          fullText: 'Quy tắc Sunny 16 là gì?',
          time: '12:00',
        ),
      ],
    );

    await storage.saveSession(s1, userId: 'user-a');
    await storage.saveSession(s2, userId: 'user-a');
    await storage.saveSession(s1.copyWith(id: 's-other'), userId: 'user-b');

    final userASessions = await storage.loadSessions(userId: 'user-a');
    final userBSessions = await storage.loadSessions(userId: 'user-b');

    expect(userASessions.map((s) => s.id).toList(), ['s2', 's1']);
    expect(userASessions.last.chatContext.filmStock, 'Kodak Portra 400');
    expect(userBSessions.map((s) => s.id).toList(), ['s-other']);

    final afterDelete = await storage.deleteSession('s2', userId: 'user-a');
    expect(afterDelete.map((s) => s.id).toList(), ['s1']);
  });

  test('caps stored sessions at maxSessions', () async {
    final storage = AiChatSessionStorage();
    for (var i = 0; i < AiChatSessionStorage.maxSessions + 5; i++) {
      await storage.saveSession(
        AiChatSession(
          id: 'session-$i',
          title: 'Prompt $i',
          updatedAt: DateTime(2026, 12, 8, 0, i),
          messages: [
            AiChatMessageModel(
              isUser: true,
              fullText: 'Prompt $i',
              time: 'now',
            ),
          ],
        ),
        userId: 'user-cap',
      );
    }

    final loaded = await storage.loadSessions(userId: 'user-cap');
    expect(loaded.length, AiChatSessionStorage.maxSessions);
    expect(loaded.first.id, 'session-${AiChatSessionStorage.maxSessions + 4}');
  });
}
