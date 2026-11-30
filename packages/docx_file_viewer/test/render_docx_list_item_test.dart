import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/src/docx_view_config.dart';
import 'package:docx_file_viewer/src/rendering/docx_list_item_render_widget.dart';
import 'package:docx_file_viewer/src/rendering/docx_paragraph_render_widget.dart';
import 'package:docx_file_viewer/src/rendering/render_docx_list_item.dart';
import 'package:docx_file_viewer/src/rendering/render_docx_paragraph.dart';
import 'package:docx_file_viewer/src/theme/docx_view_theme.dart';
import 'package:docx_file_viewer/src/widget_generator/list_builder.dart';
import 'package:docx_file_viewer/src/widget_generator/paragraph_builder.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RenderDocxListItem', () {
    testWidgets('lays out marker and content in separate columns',
        (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 200,
            child: DocxListItemRenderWidget(
              key: key,
              markerWidth: 24,
              marker: DocxParagraphRenderWidget(
                text: const TextSpan(text: '•'),
              ),
              content: DocxParagraphRenderWidget(
                text: const TextSpan(text: 'Item one'),
              ),
            ),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxListItem;
      expect(render.plainText, 'Item one');

      // A tap in the marker column (x < markerWidth) isn't content text.
      expect(render.getPositionForOffset(const Offset(5, 5)), isNull);
      // A tap past the marker column resolves into the content text.
      final position = render.getPositionForOffset(const Offset(30, 5));
      expect(position, isNotNull);
    });

    testWidgets('marker column width matches the constructor value',
        (tester) async {
      final markerKey = GlobalKey();
      final contentKey = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 200,
            child: DocxListItemRenderWidget(
              markerWidth: 24,
              marker: DocxParagraphRenderWidget(
                key: markerKey,
                text: const TextSpan(text: '1.'),
              ),
              content: DocxParagraphRenderWidget(
                key: contentKey,
                text: const TextSpan(text: 'Item one'),
              ),
            ),
          ),
        ),
      );

      final markerBox =
          markerKey.currentContext!.findRenderObject() as RenderBox;
      final contentBox =
          contentKey.currentContext!.findRenderObject() as RenderBox;
      final markerGlobal = markerBox.localToGlobal(Offset.zero);
      final contentGlobal = contentBox.localToGlobal(Offset.zero);
      expect(contentGlobal.dx - markerGlobal.dx, 24);
    });
  });

  group('ListBuilder uses RenderDocxListItem for plain-text items', () {
    testWidgets(
        'a non-selectable plain-text list renders through '
        'DocxListItemRenderWidget, not Row/SizedBox/Expanded', (tester) async {
      final paragraphBuilder = ParagraphBuilder(
        config: const DocxViewConfig(enableSelection: false),
        theme: DocxViewTheme.light(),
      );
      final builder = ListBuilder(
        theme: DocxViewTheme.light(),
        config: const DocxViewConfig(enableSelection: false),
        paragraphBuilder: paragraphBuilder,
      );
      final list = DocxList.bullet(['Item one', 'Item two']);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: builder.build(list)),
      ));

      expect(find.byType(DocxListItemRenderWidget), findsNWidgets(2));
      expect(find.byType(RichText), findsNothing);

      final contentTexts = tester
          .widgetList<DocxListItemRenderWidget>(
              find.byType(DocxListItemRenderWidget))
          .map((w) =>
              (w.content as DocxParagraphRenderWidget).text.toPlainText())
          .toList();
      expect(contentTexts, ['Item one', 'Item two']);
    });

    testWidgets(
        'selection mode (default) also uses DocxListItemRenderWidget, wrapped in a SelectionArea',
        (tester) async {
      final paragraphBuilder = ParagraphBuilder(
        config: const DocxViewConfig(),
        theme: DocxViewTheme.light(),
      );
      final builder = ListBuilder(
        theme: DocxViewTheme.light(),
        config: const DocxViewConfig(),
        paragraphBuilder: paragraphBuilder,
      );
      final list = DocxList.bullet(['Item one']);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: builder.build(list)),
      ));

      // No more forcing the SelectableText.rich fallback just because
      // selection is on - RenderDocxListItem's content child
      // (RenderDocxParagraph) now participates in OS-level selection
      // directly, same as ParagraphBuilder's own paragraphs.
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(DocxListItemRenderWidget), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(DocxListItemRenderWidget),
          matching: find.byType(SelectionArea),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'a selection dragged from the marker through the content excludes '
        'the marker glyph from the selected text', (tester) async {
      SelectedContent? content;

      await tester.pumpWidget(
        MaterialApp(
          home: SelectionArea(
            onSelectionChanged: (selected) => content = selected,
            child: DocxListItemRenderWidget(
              markerWidth: 24,
              // Same SelectionContainer.disabled wrapping ListBuilder
              // applies in list_builder.dart - without it the marker would
              // register its own selectable fragment and get swept into
              // the drag below.
              marker: SelectionContainer.disabled(
                child: DocxParagraphRenderWidget(
                  text: const TextSpan(text: '•'),
                ),
              ),
              content: DocxParagraphRenderWidget(
                key: const Key('content'),
                text: const TextSpan(text: 'Item one'),
              ),
            ),
          ),
        ),
      );

      final contentParagraph = tester.renderObject<RenderDocxParagraph>(
          find.byKey(const Key('content')));
      final startGlobal = contentParagraph
          .localToGlobal(contentParagraph.getCaretRect(const TextPosition(offset: 0)).center);
      final endGlobal = contentParagraph
          .localToGlobal(contentParagraph.getCaretRect(const TextPosition(offset: 8)).center);

      // Start the drag before the content's own left edge - inside the
      // marker's column - to simulate a selection that sweeps across the
      // bullet on its way into the text.
      final gesture = await tester.startGesture(
        startGlobal - const Offset(20, 0),
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(endGlobal);
      await gesture.up();
      await tester.pump();

      expect(content, isNotNull);
      expect(content!.plainText, 'Item one');
    });
  });
}
