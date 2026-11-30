import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/docx_file_viewer.dart';
import 'package:docx_file_viewer/src/widget_generator/paragraph_builder.dart';
import 'package:docx_file_viewer/src/widgets/drop_cap_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DropCap Rendering', () {
    testWidgets(
        'buildDropCap renders the drop cap letter through the custom '
        'RenderDocxDropCap core (selection off)', (tester) async {
      final dropCap = DocxDropCap(
        letter: 'D',
        lines: 3,
        restOfParagraph: [
          DocxText('rop caps are used to emphasize the leading paragraph.'),
        ],
      );

      final builder = ParagraphBuilder(
        config: const DocxViewConfig(enableSelection: false),
        theme: DocxViewTheme.light(),
        docxTheme: DocxTheme.empty(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: builder.buildDropCap(dropCap),
            ),
          ),
        ),
      );

      expect(find.byType(DocxDropCapRenderWidget), findsOneWidget,
          reason: 'Should render through the custom render-object core');
      // The old widget-composition fallback shouldn't be in the tree at all.
      expect(find.byType(DropCapText), findsNothing);

      final render = tester.renderObject(find.byType(DocxDropCapRenderWidget))
          as RenderDocxDropCap;
      final capGlyph = render.firstChild! as RenderDocxParagraph;
      final narrowText = render.childAfter(capGlyph)! as RenderDocxParagraph;
      final remainderText =
          render.childAfter(narrowText)! as RenderDocxParagraph;

      expect(capGlyph.plainText, 'D');
      expect(
        narrowText.plainText + remainderText.plainText,
        'rop caps are used to emphasize the leading paragraph.',
      );
    });

    testWidgets(
        'buildDropCap falls back to DropCapText when selection is on',
        (tester) async {
      final dropCap = DocxDropCap(
        letter: 'D',
        lines: 3,
        restOfParagraph: [
          DocxText('rop caps are used to emphasize the leading paragraph.'),
        ],
      );

      final builder = ParagraphBuilder(
        config: const DocxViewConfig(),
        theme: DocxViewTheme.light(),
        docxTheme: DocxTheme.empty(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: builder.buildDropCap(dropCap),
            ),
          ),
        ),
      );

      expect(find.byType(DropCapText), findsOneWidget);
      expect(find.byType(DocxDropCapRenderWidget), findsNothing);
      expect(find.byType(DropCap), findsOneWidget);
      expect(find.text('D'), findsOneWidget);

      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      final hasRestOfParagraph =
          richTexts.any((rt) => rt.text.toPlainText().contains('rop caps'));
      expect(hasRestOfParagraph, isTrue,
          reason: 'Should find rest of paragraph text in RichText widgets');
    });

    testWidgets(
        'buildDropCap falls back to DropCapText (selection off) when the '
        'rest-of-paragraph has a WidgetSpan, e.g. bordered text',
        (tester) async {
      final dropCap = DocxDropCap(
        letter: 'D',
        lines: 3,
        restOfParagraph: [
          DocxText(
            'rop caps can contain bordered text.',
            textBorder: const DocxBorderSide(),
          ),
        ],
      );

      final builder = ParagraphBuilder(
        config: const DocxViewConfig(enableSelection: false),
        theme: DocxViewTheme.light(),
        docxTheme: DocxTheme.empty(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: builder.buildDropCap(dropCap),
            ),
          ),
        ),
      );

      // DocxDropCapRenderWidget strips WidgetSpans (see its doc comment),
      // which would silently drop this bordered text - DropCapText doesn't
      // have that limitation, so bordered rest-of-paragraph text must fall
      // back to it even with selection off.
      expect(find.byType(DropCapText), findsOneWidget);
      expect(find.byType(DocxDropCapRenderWidget), findsNothing);
      expect(find.text('rop caps can contain bordered text.'), findsOneWidget);
    });
  });
}
