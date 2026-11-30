import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Lightweight markdown renderer for streaming bot replies.
// ---------------------------------------------------------------------------
enum _BlockType { paragraph, bullet, code, heading, divider }

class _Block {
  final _BlockType type;
  final String content;
  final int level;

  const _Block._(this.type, this.content, {this.level = 0});
  const _Block.paragraph(String content)
    : this._(_BlockType.paragraph, content);
  const _Block.bullet(String content) : this._(_BlockType.bullet, content);
  const _Block.code(String content) : this._(_BlockType.code, content);
  const _Block.heading(String content, int level)
    : this._(_BlockType.heading, content, level: level);
  const _Block.divider() : this._(_BlockType.divider, '');
}

class BotRichText extends StatefulWidget {
  final String text;
  final ColorScheme cs;
  final TextTheme tt;
  final bool isStreaming;

  const BotRichText({
    super.key,
    required this.text,
    required this.cs,
    required this.tt,
    required this.isStreaming,
  });

  @override
  State<BotRichText> createState() => BotRichTextState();
}

class BotRichTextState extends State<BotRichText> {
  String _lastText = '';
  List<_Block> _cachedBlocks = [];

  List<_Block> _parseBlocks(String raw) {
    final blocks = <_Block>[];
    final lines = raw.split('\n');
    final buffer = StringBuffer();
    var inCodeFence = false;

    void flushBuffer() {
      final text = buffer.toString().trim();
      if (text.isNotEmpty) blocks.add(_Block.paragraph(text));
      buffer.clear();
    }

    for (final line in lines) {
      if (line.trimLeft().startsWith('```')) {
        if (inCodeFence) {
          blocks.add(_Block.code(buffer.toString()));
          buffer.clear();
          inCodeFence = false;
        } else {
          flushBuffer();
          inCodeFence = true;
        }
        continue;
      }
      if (inCodeFence) {
        if (buffer.isNotEmpty) buffer.writeln();
        buffer.write(line);
        continue;
      }
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flushBuffer();
        continue;
      }
      if (RegExp(r'^[-*_]{3,}$').hasMatch(trimmed)) {
        flushBuffer();
        blocks.add(const _Block.divider());
        continue;
      }
      final headingMatch = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(trimmed);
      if (headingMatch != null) {
        flushBuffer();
        final level = headingMatch.group(1)!.length;
        final content = headingMatch
            .group(2)!
            .replaceAll(RegExp(r'\s+#+\s*$'), '')
            .trim();
        blocks.add(_Block.heading(content, level));
        continue;
      }
      if (RegExp(r'^[-*•]\s').hasMatch(trimmed)) {
        flushBuffer();
        blocks.add(_Block.bullet(trimmed.substring(2).trim()));
        continue;
      }
      final numbered = RegExp(r'^\d+\.\s+(.+)').firstMatch(trimmed);
      if (numbered != null) {
        flushBuffer();
        blocks.add(_Block.bullet(numbered.group(1)!));
        continue;
      }
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(trimmed);
    }
    if (inCodeFence) {
      blocks.add(_Block.code(buffer.toString()));
    } else {
      flushBuffer();
    }
    return blocks;
  }

  List<InlineSpan> _parseInline(String line, TextStyle base) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*|`(.+?)`|([^*`]+)');
    for (final match in regex.allMatches(line)) {
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: widget.cs.surfaceContainerHighest,
              fontSize: (base.fontSize ?? 14) * 0.92,
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(TextSpan(text: match.group(4), style: base));
      }
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text != _lastText) {
      _lastText = widget.text;
      _cachedBlocks = _parseBlocks(_lastText);
    }
    final base = (widget.tt.bodyMedium ?? const TextStyle()).copyWith(
      color: widget.cs.onSurface,
      height: 1.45,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _cachedBlocks.length; i++) ...[
          if (i > 0) SizedBox(height: _blockSpacing(_cachedBlocks[i])),
          _buildBlock(_cachedBlocks[i], base),
        ],
      ],
    );
  }

  double _blockSpacing(_Block block) {
    switch (block.type) {
      case _BlockType.heading:
        return 10;
      case _BlockType.divider:
        return 8;
      default:
        return 5;
    }
  }

  Widget _buildBlock(_Block block, TextStyle base) {
    switch (block.type) {
      case _BlockType.heading:
        final headingStyle = base.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: block.level == 1
              ? (base.fontSize ?? 14) * 1.22
              : block.level == 2
              ? (base.fontSize ?? 14) * 1.10
              : (base.fontSize ?? 14),
          height: 1.3,
        );
        return Padding(
          padding: EdgeInsets.only(top: block.level <= 2 ? 4 : 2),
          child: RichText(
            text: TextSpan(children: _parseInline(block.content, headingStyle)),
          ),
        );
      case _BlockType.divider:
        return Divider(
          color: widget.cs.outlineVariant.withValues(alpha: 0.5),
          thickness: 1,
          height: 16,
        );
      case _BlockType.code:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            block.content,
            style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: (base.fontSize ?? 14) * 0.90,
            ),
          ),
        );
      case _BlockType.bullet:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 7, right: 8),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: widget.cs.onSurface.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Flexible(
              child: RichText(
                text: TextSpan(children: _parseInline(block.content, base)),
              ),
            ),
          ],
        );
      case _BlockType.paragraph:
        return RichText(
          text: TextSpan(children: _parseInline(block.content, base)),
        );
    }
  }
}
