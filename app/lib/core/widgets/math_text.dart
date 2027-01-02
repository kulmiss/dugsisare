import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';

import 'ds_widgets.dart';
import 'format.dart';

/// A piece of a question: words, or a formula.
typedef TextPiece = ({String text, bool isMath});

/// "Solve $x^2=4$ for \$5" has the words "Solve ", the formula and " for $5".
/// Only what is between two dollar signs is a formula. A dollar sign alone stays a word.
List<TextPiece> splitMath(String source) {
  final pieces = <TextPiece>[];
  var at = 0;
  for (final m in RegExp(r'(?<!\\)\$((?:\\.|[^$\\])+)\$').allMatches(source)) {
    if (m.start > at) {
      pieces.add((text: source.substring(at, m.start), isMath: false));
    }
    pieces.add((text: m[1]!, isMath: true));
    at = m.end;
  }
  if (at < source.length) {
    pieces.add((text: source.substring(at), isMath: false));
  }
  return [
    for (final p in pieces)
      p.isMath ? p : (text: p.text.replaceAll(r'\$', r'$'), isMath: false),
  ];
}

/// A formula as words, for a screen reader: "\dfrac{1}{2}" is "(1) over (2)".
String speakMath(String tex) {
  var s = tex;
  final group = RegExp(r'\\[dt]?frac\{([^{}]*)\}\{([^{}]*)\}');
  final root = RegExp(r'\\sqrt\{([^{}]*)\}');
  for (var i = 0; i < 6; i++) {
    final next = s
        .replaceAllMapped(root, (m) => 'square root of (${m[1]})')
        .replaceAllMapped(group, (m) => '(${m[1]}) over (${m[2]})');
    if (next == s) break;
    s = next;
  }
  const words = {
    r'\times': ' times ',
    r'\cdot': ' times ',
    r'\div': ' divided by ',
    r'\pm': ' plus or minus ',
    r'\leq': ' at most ',
    r'\le': ' at most ',
    r'\geq': ' at least ',
    r'\ge': ' at least ',
    r'\neq': ' is not ',
    r'\ne': ' is not ',
    r'\infty': ' infinity ',
    r'\int': ' integral ',
    r'\to': ' to ',
    r'\cup': ' union ',
    r'\cap': ' intersection ',
    r'^\circ': ' degrees ',
    r'\circ': ' degrees ',
    '^2': ' squared',
    '^3': ' cubed',
    '^': ' to the power ',
    '-': ' minus ',
    '=': ' equals ',
  };
  for (final e in words.entries) {
    s = e.key.startsWith(r'\')
        // Only the whole command: "\to" is not in "\tongue".
        ? s.replaceAll(RegExp('${RegExp.escape(e.key)}(?![a-zA-Z])'), e.value)
        : s.replaceAll(e.key, e.value);
  }
  return s
      .replaceAll(RegExp(r'\\(left|right|limits|displaystyle|text|mathrm)'), '')
      .replaceAll(RegExp(r'[\\{}]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// The text as a screen reader says it, and for places that show only plain words.
String plainMath(String source) =>
    [for (final p in splitMath(source)) p.isMath ? speakMath(p.text) : p.text]
        .join();

/// Text of an exam question, an answer or a step. Formulas between dollar signs are
/// drawn like in the exam paper, in line with the words. Without any it is a
/// [ContentText].
class MathText extends StatelessWidget {
  const MathText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.direction,
  });
  final String text;
  final TextStyle? style;
  final int? maxLines;

  /// For a sentence of the app with Arabic in it. Left out, the letters decide.
  final TextDirection? direction;

  @override
  Widget build(BuildContext context) {
    final pieces = splitMath(text);
    if (pieces.every((p) => !p.isMath)) {
      final words = pieces.map((p) => p.text).join();
      if (maxLines == null) {
        return ContentText(words, style: style, direction: direction);
      }
      return Text(
        words,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textDirection: direction ?? directionOf(words),
      );
    }
    final base = DefaultTextStyle.of(context).style.merge(style);
    final detected = directionOf(
      pieces.where((p) => !p.isMath).map((p) => p.text).join(),
    );
    return Semantics(
      label: plainMath(text),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            for (final p in pieces)
              if (p.isMath)
                ..._formula(p.text, base)
              else
                TextSpan(text: p.text),
          ],
        ),
        style: detected == null ? base : base.copyWith(letterSpacing: 0),
        textDirection: direction ?? detected,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    );
  }

  Iterable<InlineSpan> _formula(String tex, TextStyle base) => [
    for (final part in breakMath(tex))
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        // A part wider than the phone gets smaller, never cut off.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Math.tex(
              part,
              mathStyle: MathStyle.text,
              // The words around it grow with the phone's text size, and this with them.
              textScaleFactor: 1,
              textStyle: TextStyle(
                inherit: false,
                fontSize: (base.fontSize ?? 15) * 1.06,
                color: base.color,
              ),
              onErrorFallback: (_) => Text(part, style: base),
            ),
          ),
        ),
      ),
  ];
}

final _mathToken = RegExp(r'\\[a-zA-Z]+|\\.|.', dotAll: true);

/// Cuts a formula where a line may end, so a long one goes on in the next line. A short
/// one stays whole, a longer one is cut after "=", and a very long one also before "+",
/// "-" and "\times". Nothing is cut inside brackets.
List<String> breakMath(String tex) {
  final length = tex
      .replaceAll(RegExp(r'\\[a-zA-Z]+'), 'x')
      .replaceAll(RegExp(r'[{}^_\s\\]'), '')
      .length;
  if (length <= 12 || tex.contains(r'\begin') || tex.contains(r'\left')) {
    return [tex];
  }
  final parts = <String>[];
  var part = '';
  var depth = 0;
  // Whether a value came just before, so a "-" here takes away and is not a sign.
  var value = false;
  for (final token in _mathToken.allMatches(tex).map((m) => m[0]!)) {
    if (const ['{', '(', '[', r'\{'].contains(token)) depth++;
    if (const ['}', ')', ']', r'\}'].contains(token)) depth--;
    if (depth == 0 && token == '=') {
      // The empty "{}" keeps the space around the sign.
      parts.add('$part={}');
      part = '';
      value = false;
      continue;
    }
    final sign = const ['+', '-', r'\times', r'\div', r'\pm'].contains(token);
    if (depth == 0 && sign && value && length > 26) {
      parts.add(part);
      part = '{}';
    }
    part += token;
    if (token.trim().isNotEmpty) value = !sign;
  }
  return [...parts, if (part.trim().isNotEmpty) part];
}
