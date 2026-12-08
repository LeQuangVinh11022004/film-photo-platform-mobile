import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Lightweight, streaming-safe Markdown renderer tailored for AI chat responses.
/// Supports headings (#..####), bullet & numbered lists, blockquotes (>),
/// fenced code blocks (```), horizontal rules (---), and inline styles
/// (**bold**, *italic*, ***bold italic***, `code`, ~~strike~~, [link](url)).
class AiMarkdownText extends StatelessWidget {
  final String data;
  final TextStyle baseStyle;
  final bool isStreaming;

  const AiMarkdownText({
    super.key,
    required this.data,
    required this.baseStyle,
    this.isStreaming = false,
  });

  static final RegExp _headingRegex = RegExp(r'^(#{1,4})\s+(.+)$');
  static final RegExp _bulletRegex = RegExp(r'^(\s*)[-*•]\s+(.+)$');
  static final RegExp _orderedRegex = RegExp(r'^(\s*)(\d+)\.\s+(.+)$');
  static final RegExp _hrRegex = RegExp(r'^(\-{3,}|\*{3,}|_{3,})$');
  static final RegExp _blockquoteRegex = RegExp(r'^>\s?(.*)$');

  static final RegExp _inlineRegex = RegExp(
    r'(\*\*\*[^*]+\*\*\*|\*\*[^*\n]+\*\*|__[^_\n]+__|~~[^~\n]+~~|`[^`\n]+`|\[[^\]]+\]\([^\)]+\)|\*[^*\n]+\*)',
  );

  @override
  Widget build(BuildContext context) {
    final normalized = data.replaceAll('\r\n', '\n');
    final lines = normalized.split('\n');
    final widgets = <Widget>[];

    var i = 0;
    while (i < lines.length) {
      final rawLine = lines[i];
      final trimmed = rawLine.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // Fenced code block: ```
      if (trimmed.startsWith('```')) {
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        if (i < lines.length && lines[i].trim().startsWith('```')) {
          i++;
        }
        final isLastBlock = _isRemainingEmpty(lines, i);
        final codeText = codeLines.join('\n') +
            (isStreaming && isLastBlock ? '▍' : '');
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.inputColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.borderColor),
            ),
            child: Text(
              codeText,
              style: baseStyle.copyWith(
                fontFamily: 'monospace',
                fontSize: (baseStyle.fontSize ?? 15) - 1.5,
                height: 1.45,
              ),
            ),
          ),
        );
        continue;
      }

      // Horizontal rule: --- / *** / ___
      if (_hrRegex.hasMatch(trimmed)) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: context.borderColor),
          ),
        );
        i++;
        continue;
      }

      // Heading: # / ## / ### / ####
      final headingMatch = _headingRegex.firstMatch(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final content = headingMatch.group(2)!.trim();
        i++;
        final isLastBlock = _isRemainingEmpty(lines, i);
        final baseSize = baseStyle.fontSize ?? 15;
        final headingSize = switch (level) {
          1 => baseSize + 3.5,
          2 => baseSize + 2.0,
          3 => baseSize + 1.0,
          _ => baseSize,
        };
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : 8,
              bottom: 4,
            ),
            child: RichText(
              text: TextSpan(
                style: baseStyle.copyWith(
                  fontSize: headingSize,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
                children: _parseInline(
                  context,
                  content,
                  baseStyle.copyWith(
                    fontSize: headingSize,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                  appendCursor: isStreaming && isLastBlock,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      // Blockquote: > ...
      final quoteMatch = _blockquoteRegex.firstMatch(trimmed);
      if (quoteMatch != null) {
        final quoteLines = <String>[];
        while (i < lines.length) {
          final m = _blockquoteRegex.firstMatch(lines[i].trim());
          if (m == null) break;
          quoteLines.add(m.group(1) ?? '');
          i++;
        }
        final isLastBlock = _isRemainingEmpty(lines, i);
        final quoteStyle = baseStyle.copyWith(
          color: context.textSecColor,
          fontStyle: FontStyle.italic,
        );
        widgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              border: const Border(
                left: BorderSide(color: AppColors.primary, width: 3),
              ),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: RichText(
              text: TextSpan(
                style: quoteStyle,
                children: _parseInline(
                  context,
                  quoteLines.join('\n'),
                  quoteStyle,
                  appendCursor: isStreaming && isLastBlock,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      // Bullet list item: - / * / •
      final bulletMatch = _bulletRegex.firstMatch(rawLine);
      if (bulletMatch != null) {
        final indentSpaces = bulletMatch.group(1)?.length ?? 0;
        final content = bulletMatch.group(2)!.trim();
        i++;
        final isLastBlock = _isRemainingEmpty(lines, i);
        final extraIndent = (indentSpaces ~/ 2) * 12.0;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: 4 + extraIndent, top: 2, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: 8),
                  child: Text(
                    '•',
                    style: baseStyle.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: baseStyle,
                      children: _parseInline(
                        context,
                        content,
                        baseStyle,
                        appendCursor: isStreaming && isLastBlock,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // Ordered list item: 1. / 2. ...
      final orderedMatch = _orderedRegex.firstMatch(rawLine);
      if (orderedMatch != null) {
        final indentSpaces = orderedMatch.group(1)?.length ?? 0;
        final number = orderedMatch.group(2)!;
        final content = orderedMatch.group(3)!.trim();
        i++;
        final isLastBlock = _isRemainingEmpty(lines, i);
        final extraIndent = (indentSpaces ~/ 2) * 12.0;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: 2 + extraIndent, top: 2, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '$number.',
                    style: baseStyle.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: baseStyle,
                      children: _parseInline(
                        context,
                        content,
                        baseStyle,
                        appendCursor: isStreaming && isLastBlock,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      // Regular paragraph: combine consecutive plain lines
      final paragraphLines = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final nextRaw = lines[i];
        final nextTrimmed = nextRaw.trim();
        if (nextTrimmed.isEmpty ||
            nextTrimmed.startsWith('```') ||
            _hrRegex.hasMatch(nextTrimmed) ||
            _headingRegex.hasMatch(nextTrimmed) ||
            _blockquoteRegex.hasMatch(nextTrimmed) ||
            _bulletRegex.hasMatch(nextRaw) ||
            _orderedRegex.hasMatch(nextRaw)) {
          break;
        }
        paragraphLines.add(nextTrimmed);
        i++;
      }
      final isLastBlock = _isRemainingEmpty(lines, i);
      widgets.add(
        Padding(
          padding: EdgeInsets.only(bottom: isLastBlock ? 0 : 6),
          child: RichText(
            text: TextSpan(
              style: baseStyle,
              children: _parseInline(
                context,
                paragraphLines.join('\n'),
                baseStyle,
                appendCursor: isStreaming && isLastBlock,
              ),
            ),
          ),
        ),
      );
    }

    if (widgets.isEmpty && isStreaming) {
      return Text('▍', style: baseStyle);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: widgets,
    );
  }

  bool _isRemainingEmpty(List<String> lines, int startIndex) {
    for (var idx = startIndex; idx < lines.length; idx++) {
      if (lines[idx].trim().isNotEmpty) return false;
    }
    return true;
  }

  List<InlineSpan> _parseInline(
    BuildContext context,
    String text,
    TextStyle style, {
    bool appendCursor = false,
  }) {
    final spans = <InlineSpan>[];
    var lastEnd = 0;

    for (final match in _inlineRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(
          TextSpan(text: text.substring(lastEnd, match.start), style: style),
        );
      }

      final token = match.group(0)!;
      if (token.startsWith('***') && token.endsWith('***') && token.length > 6) {
        spans.add(
          TextSpan(
            text: token.substring(3, token.length - 3),
            style: style.copyWith(
              fontWeight: FontWeight.bold,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if ((token.startsWith('**') && token.endsWith('**')) ||
          (token.startsWith('__') && token.endsWith('__'))) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: style.copyWith(fontWeight: FontWeight.w800),
          ),
        );
      } else if (token.startsWith('~~') && token.endsWith('~~')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: style.copyWith(decoration: TextDecoration.lineThrough),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`') && token.length > 2) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: context.inputColor,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                token.substring(1, token.length - 1),
                style: style.copyWith(
                  fontFamily: 'monospace',
                  fontSize: (style.fontSize ?? 15) - 1.5,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      } else if (token.startsWith('[') && token.contains('](')) {
        final splitIdx = token.indexOf('](');
        final label = token.substring(1, splitIdx);
        spans.add(
          TextSpan(
            text: label,
            style: style.copyWith(
              color: AppColors.primary,
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*') && token.length > 2) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: style.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else {
        spans.add(TextSpan(text: token, style: style));
      }

      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd), style: style));
    }

    if (appendCursor) {
      spans.add(
        TextSpan(
          text: '▍',
          style: style.copyWith(color: AppColors.primary),
        ),
      );
    }

    return spans;
  }
}
