import 'package:dugsisare/core/theme/app_theme.dart';
import 'package:dugsisare/core/widgets/math_text.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget page(Widget child, {double scale = 1}) => MaterialApp(
  theme: AppTheme.light(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(
      body: Center(child: SizedBox(width: 200, child: child)),
    ),
  ),
);

void main() {
  test('a long formula is cut only where a line may end', () {
    expect(breakMath(r'x^2+1=5'), [r'x^2+1=5']);
    expect(breakMath(r'\sqrt{48}=\sqrt{16\times3}=4\sqrt{3}'), [
      r'\sqrt{48}={}',
      r'\sqrt{16\times3}={}',
      r'4\sqrt{3}',
    ]);
    expect(breakMath('(a+b)(c+d)+1000000=-5+2000000-30000'), [
      '(a+b)(c+d)',
      '{}+1000000={}',
      '-5',
      '{}+2000000',
      '{}-30000',
    ]);
  });

  test('only what is between two dollar signs is a formula', () {
    expect(splitMath(r'Solve $x^2=4$ now'), [
      (text: 'Solve ', isMath: false),
      (text: 'x^2=4', isMath: true),
      (text: ' now', isMath: false),
    ]);
    expect(splitMath(r'It costs \$5 or \$6'), [
      (text: r'It costs $5 or $6', isMath: false),
    ]);
    expect(splitMath(r'It costs $5').single, (
      text: r'It costs $5',
      isMath: false,
    ));
    expect(splitMath('').isEmpty, isTrue);
  });

  test('a screen reader gets words, not code', () {
    expect(
      plainMath(r'Find $\dfrac{1}{2}\times x^2$.'),
      'Find (1) over (2) times x squared.',
    );
    expect(plainMath(r'$\sqrt{9}=3$'), 'square root of (9) equals 3');
  });

  testWidgets('a formula is drawn, plain text stays plain', (t) async {
    await t.pumpWidget(
      page(
        Column(
          children: const [MathText(r'Area $a^2$'), MathText('No formula')],
        ),
      ),
    );
    expect(find.byType(Math), findsWidgets);
    expect(find.text('No formula'), findsOneWidget);
    expect(find.bySemanticsLabel('Area a squared'), findsOneWidget);
  });

  testWidgets('a long formula fits a narrow phone with large text', (t) async {
    await t.pumpWidget(
      page(
        const MathText(
          r'So $f(x)=\dfrac{1234567}{7654321}+\sqrt{12345678901234567890123}+x+y+z+a+b+c$ is it.',
        ),
        scale: 2,
      ),
    );
    expect(t.takeException(), isNull);
    for (final e in find.byType(Math).evaluate()) {
      final box = e.renderObject! as RenderBox;
      final right = box.localToGlobal(Offset(box.size.width, 0)).dx;
      expect(right, lessThanOrEqualTo(501));
    }
  });

  testWidgets('a broken formula shows its text and no error', (t) async {
    await t.pumpWidget(page(const MathText(r'Look $\frac{1$ here')));
    expect(t.takeException(), isNull);
  });
}
