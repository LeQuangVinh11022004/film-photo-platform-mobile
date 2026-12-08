import 'package:film_photography_platform/features/ai_tools/widgets/ai_markdown_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AiMarkdownText renders headings, lists, inline bold/code, and cursor', (
    tester,
  ) async {
    const sample = '''
### Gợi ý thông số chụp
- **Film**: `Kodak Portra 400`
- *Khẩu độ*: f/2.8
1. Đo sáng vào vùng shadow
> Mẹo: Chụp ngược sáng tạo viền tóc đẹp
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AiMarkdownText(
            data: sample,
            baseStyle: TextStyle(fontSize: 15, color: Colors.black),
            isStreaming: true,
          ),
        ),
      ),
    );

    expect(find.textContaining('Gợi ý thông số chụp', findRichText: true), findsOneWidget);
    expect(find.text('Kodak Portra 400'), findsOneWidget);
    expect(find.text('•'), findsNWidgets(2));
    expect(find.text('1.'), findsOneWidget);
    expect(find.textContaining('▍', findRichText: true), findsOneWidget);
  });
}
