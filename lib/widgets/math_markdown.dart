import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';

/// Renders mixed prose + inline `$...$` LaTeX with natural line wrapping,
/// while also remaining backwards-compatible with pure LaTeX strings
/// (e.g. from legacy imported JSON files).
class MathText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const MathText(this.text, {super.key, this.style});

  bool _isPureLegacyTex(String s) {
    if (s.contains(r'$')) return false;
    return s.contains(r'\') || RegExp(r'[A-Za-z0-9]\s*[\^_]').hasMatch(s);
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? Theme.of(context).textTheme.bodyLarge ?? const TextStyle(fontSize: 15);
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    if (_isPureLegacyTex(trimmed)) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Math.tex(
          trimmed,
          textStyle: baseStyle,
          onErrorFallback: (_) => Text(trimmed, style: baseStyle),
        ),
      );
    }

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: _parseInlineSpans(trimmed, baseStyle),
      ),
    );
  }
}

/// Renders Markdown chapter study notes (headings, lists, bold, italic,
/// inline `$...$` math, and display `$$...$$` math blocks).
class MathMarkdownView extends StatelessWidget {
  final String markdown;

  const MathMarkdownView({super.key, required this.markdown});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(height: 1.5, fontSize: 15) ??
        const TextStyle(fontSize: 15, height: 1.5);
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final widgets = <Widget>[];

    var i = 0;
    while (i < lines.length) {
      final raw = lines[i];
      final trimmed = raw.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // Display math block: $$ ... $$
      if (trimmed.startsWith(r'$$')) {
        var formula = trimmed.substring(2);
        if (formula.endsWith(r'$$') && formula.length >= 2) {
          formula = formula.substring(0, formula.length - 2).trim();
        } else {
          final buf = StringBuffer(formula);
          i++;
          while (i < lines.length && !lines[i].trim().endsWith(r'$$')) {
            buf.writeln(lines[i]);
            i++;
          }
          if (i < lines.length) {
            final endLine = lines[i].trim();
            buf.write(endLine.substring(0, endLine.length - 2));
          }
          formula = buf.toString().trim();
        }
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Math.tex(
                formula,
                textStyle: bodyStyle.copyWith(fontSize: 16),
                onErrorFallback: (_) => Text(formula, style: bodyStyle),
              ),
            ),
          ),
        );
        i++;
        continue;
      }

      // Headings
      if (trimmed.startsWith('### ')) {
        final headingStyle = theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ) ??
            bodyStyle.copyWith(fontWeight: FontWeight.bold);
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text.rich(TextSpan(
            style: headingStyle,
            children: _parseInlineSpans(trimmed.substring(4), headingStyle),
          )),
        ));
        i++;
        continue;
      }

      if (trimmed.startsWith('## ')) {
        final headingStyle = theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ) ??
            bodyStyle.copyWith(fontSize: 17, fontWeight: FontWeight.bold);
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(TextSpan(
                style: headingStyle,
                children: _parseInlineSpans(trimmed.substring(3), headingStyle),
              )),
              const Divider(height: 10),
            ],
          ),
        ));
        i++;
        continue;
      }

      if (trimmed.startsWith('# ')) {
        final headingStyle = theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ) ??
            bodyStyle.copyWith(fontSize: 20, fontWeight: FontWeight.bold);
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text.rich(TextSpan(
            style: headingStyle,
            children: _parseInlineSpans(trimmed.substring(2), headingStyle),
          )),
        ));
        i++;
        continue;
      }

      // Bullet list items (supports indentation)
      final bulletMatch = RegExp(r'^(\s*)[-*]\s+(.*)$').firstMatch(raw);
      if (bulletMatch != null) {
        final indent = bulletMatch.group(1)!.length;
        final content = bulletMatch.group(2)!;
        final leftPad = indent >= 2 ? 22.0 : 4.0;
        final bulletChar = indent >= 2 ? '◦' : '•';
        widgets.add(Padding(
          padding: EdgeInsets.only(left: leftPad, bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 8),
                child: Text(bulletChar, style: bodyStyle.copyWith(fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: Text.rich(TextSpan(
                  style: bodyStyle,
                  children: _parseInlineSpans(content, bodyStyle),
                )),
              ),
            ],
          ),
        ));
        i++;
        continue;
      }

      // Numbered list items
      final numMatch = RegExp(r'^(\s*)(\d+\.)\s+(.*)$').firstMatch(raw);
      if (numMatch != null) {
        final indent = numMatch.group(1)!.length;
        final numLabel = numMatch.group(2)!;
        final content = numMatch.group(3)!;
        widgets.add(Padding(
          padding: EdgeInsets.only(left: indent >= 2 ? 22.0 : 4.0, bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(numLabel, style: bodyStyle.copyWith(fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: Text.rich(TextSpan(
                  style: bodyStyle,
                  children: _parseInlineSpans(content, bodyStyle),
                )),
              ),
            ],
          ),
        ));
        i++;
        continue;
      }

      // Regular paragraph
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(TextSpan(
          style: bodyStyle,
          children: _parseInlineSpans(trimmed, bodyStyle),
        )),
      ));
      i++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}

List<InlineSpan> _parseInlineSpans(String input, TextStyle baseStyle) {
  final spans = <InlineSpan>[];
  // Match inline math $...$, bold **...**, or italic *...*
  final pattern = RegExp(r'(\$(?:\\\$|[^\$])+\$|\*\*[^*]+\*\*|\*[^*\n]+\*)');
  var cursor = 0;

  for (final match in pattern.allMatches(input)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: input.substring(cursor, match.start)));
    }
    final token = match.group(0)!;
    if (token.startsWith(r'$') && token.endsWith(r'$') && token.length >= 2) {
      final tex = token.substring(1, token.length - 1);
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Math.tex(
            tex,
            textStyle: baseStyle,
            onErrorFallback: (_) => Text(tex, style: baseStyle),
          ),
        ),
      );
    } else if (token.startsWith('**') && token.endsWith('**') && token.length >= 4) {
      final inner = token.substring(2, token.length - 2);
      final boldStyle = baseStyle.copyWith(fontWeight: FontWeight.bold);
      spans.add(TextSpan(style: boldStyle, children: _parseInlineSpans(inner, boldStyle)));
    } else if (token.startsWith('*') && token.endsWith('*') && token.length >= 2) {
      final inner = token.substring(1, token.length - 1);
      final italicStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
      spans.add(TextSpan(style: italicStyle, children: _parseInlineSpans(inner, italicStyle)));
    } else {
      spans.add(TextSpan(text: token));
    }
    cursor = match.end;
  }

  if (cursor < input.length) {
    spans.add(TextSpan(text: input.substring(cursor)));
  }

  return spans;
}
