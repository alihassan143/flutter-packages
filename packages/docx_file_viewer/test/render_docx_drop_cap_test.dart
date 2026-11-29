import 'package:docx_file_viewer/docx_file_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RenderDocxDropCap', () {
    testWidgets('splits the body text between the narrow and remainder '
        'columns without losing or duplicating characters', (tester) async {
      final key = GlobalKey();
      const body = 'rop caps are used to emphasize the leading paragraph '
          'of a chapter, spanning several lines beside the big letter.';

      // Scaffold's body gives its child loose (not tight-to-screen)
      // constraints, the same reason render_docx_list_item_test.dart's
      // ListBuilder group pumps through MaterialApp/Scaffold rather than a
      // bare Directionality - a bare Directionality/SizedBox pair is pumped
      // with the test window's own tight constraints as its parent, so a
      // narrower SizedBox can't actually shrink below that.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: DocxDropCapRenderWidget(
                key: key,
                capLetter: 'D',
                capStyle:
                    const TextStyle(fontSize: 60, fontWeight: FontWeight.bold),
                text: const TextSpan(text: body),
                dropCapLines: 3,
              ),
            ),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxDropCap;
      final capGlyph = render.firstChild! as RenderDocxParagraph;
      final narrowText = render.childAfter(capGlyph)! as RenderDocxParagraph;
      final remainderText =
          render.childAfter(narrowText)! as RenderDocxParagraph;

      expect(capGlyph.plainText, 'D');
      // The narrow column is narrower than the full width (it shares the
      // row with the glyph); the remainder column gets the full width back.
      expect(narrowText.size.width, lessThan(300));
      expect(remainderText.constraints.maxWidth, 300);
      // No characters lost or duplicated across the split.
      expect(narrowText.plainText + remainderText.plainText, body);
      // The glyph spans more than one line's worth of the narrow column's
      // height, or the split wouldn't have been worth doing.
      expect(render.size.height, greaterThan(capGlyph.size.height));
    });

    testWidgets('an empty body text produces an empty remainder',
        (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: DocxDropCapRenderWidget(
                key: key,
                capLetter: 'A',
                capStyle: const TextStyle(fontSize: 40),
                text: const TextSpan(text: ''),
                dropCapLines: 2,
              ),
            ),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxDropCap;
      final capGlyph = render.firstChild! as RenderDocxParagraph;
      final narrowText = render.childAfter(capGlyph)! as RenderDocxParagraph;
      final remainderText =
          render.childAfter(narrowText)! as RenderDocxParagraph;

      expect(narrowText.plainText, '');
      expect(remainderText.plainText, '');
    });
  });
}
