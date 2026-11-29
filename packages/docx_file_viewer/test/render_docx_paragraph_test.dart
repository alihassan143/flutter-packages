import 'dart:typed_data';

import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/src/docx_view_config.dart';
import 'package:docx_file_viewer/src/rendering/docx_paragraph_render_widget.dart';
import 'package:docx_file_viewer/src/rendering/render_docx_paragraph.dart';
import 'package:docx_file_viewer/src/theme/docx_view_theme.dart';
import 'package:docx_file_viewer/src/widget_generator/paragraph_builder.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RenderDocxParagraph', () {
    testWidgets('hit-testing resolves a point to the correct text position',
        (tester) async {
      const span = TextSpan(text: 'Hello World');
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(key: key, text: span),
          ),
        ),
      );

      final render = key.currentContext!.findRenderObject() as RenderDocxParagraph;
      expect(render.plainText, 'Hello World');

      // Use the render object's own caret-rect for offset 6 ("Hello |World")
      // to find an x-coordinate guaranteed to be at/after that position,
      // rather than guessing a pixel value against font metrics.
      final caretAtSix = render.getCaretRect(const TextPosition(offset: 6));
      final position =
          render.getPositionForOffset(Offset(caretAtSix.left + 1, 5));
      expect(position.offset, greaterThanOrEqualTo(6));
    });

    testWidgets('caret rect is positioned at the requested text offset',
        (tester) async {
      const span = TextSpan(text: 'AB');
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(key: key, text: span),
          ),
        ),
      );

      final render = key.currentContext!.findRenderObject() as RenderDocxParagraph;
      final caretAtStart = render.getCaretRect(const TextPosition(offset: 0));
      final caretAfterA = render.getCaretRect(const TextPosition(offset: 1));

      expect(caretAtStart.left, 0);
      expect(caretAfterA.left, greaterThan(caretAtStart.left));
    });

    testWidgets('selection boxes cover the requested range', (tester) async {
      const span = TextSpan(text: 'Hello World');
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(key: key, text: span),
          ),
        ),
      );

      final render = key.currentContext!.findRenderObject() as RenderDocxParagraph;
      final boxes = render
          .getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 5));

      expect(boxes, isNotEmpty);
      expect(boxes.first.left, 0);
    });

    testWidgets('a tap on a recognizer span fires it', (tester) async {
      var tapped = false;
      final recognizer = TapGestureRecognizer()..onTap = () => tapped = true;
      addTearDown(recognizer.dispose);
      final span = TextSpan(children: [
        const TextSpan(text: 'before '),
        TextSpan(text: 'link', recognizer: recognizer),
      ]);
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(key: key, text: span),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxParagraph;
      // "before link" -> offset 10 lands inside "link".
      final caret = render.getCaretRect(const TextPosition(offset: 10));
      final renderBox = find.byType(DocxParagraphRenderWidget);
      await tester.tapAt(
          tester.getTopLeft(renderBox) + Offset(caret.left + 1, 5));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });

    testWidgets('overflow is clipped, not left to bleed into siblings',
        (tester) async {
      final key = GlobalKey();

      // Force a height far shorter than the laid-out text needs.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 50,
              height: 10,
              child: DocxParagraphRenderWidget(
                key: key,
                text: const TextSpan(
                    text: 'A long run of text that will wrap onto many '
                        'lines inside a very narrow, very short box.'),
              ),
            ),
          ),
        ),
      );

      // Must not throw during paint, and must stay sized to the box its
      // parent gave it rather than growing to fit the overflowing text.
      final render =
          key.currentContext!.findRenderObject() as RenderDocxParagraph;
      expect(render.size, const Size(50, 10));
      expect(tester.takeException(), isNull);
    });

    testWidgets('exposes paragraph text to accessibility', (tester) async {
      final handle = tester.ensureSemantics();
      const span = TextSpan(text: 'Hello World');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(text: span),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(DocxParagraphRenderWidget)),
        matchesSemantics(label: 'Hello World'),
      );
      handle.dispose();
    });

    testWidgets('disposing the widget tree does not throw', (tester) async {
      const span = TextSpan(text: 'Hello World');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(text: span),
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a WidgetSpan child lays out inline with the surrounding text',
        (tester) async {
      final imageKey = GlobalKey();
      final span = TextSpan(children: [
        const TextSpan(text: 'before '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: SizedBox(key: imageKey, width: 20, height: 20),
        ),
        const TextSpan(text: ' after'),
      ]);
      final key = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(key: key, text: span),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      final paragraphTopLeft = tester.getTopLeft(find.byKey(key));
      final imageTopLeft = tester.getTopLeft(find.byKey(imageKey));
      // The placeholder sits after "before " and before " after", so it must
      // be offset to the right of the paragraph's own left edge, not stacked
      // at (0, 0) the way an un-laid-out/ignored child would be.
      expect(imageTopLeft.dx, greaterThan(paragraphTopLeft.dx));
    });

    testWidgets('a DocxMath-shaped WidgetSpan renders inline without throwing',
        (tester) async {
      // RenderDocxParagraph doesn't know about DocxMath - it only sees
      // whatever widget ParagraphBuilder put inside the WidgetSpan. A plain
      // widget standing in for the math rendering is enough to prove the
      // render object's WidgetSpan handling is content-agnostic.
      final span = TextSpan(children: [
        const TextSpan(text: 'x = '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(width: 30, height: 15, color: const Color(0xFF000000)),
        ),
      ]);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(text: span),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Container), findsOneWidget);
    });

    testWidgets('tapping an embedded widget span reaches it',
        (tester) async {
      var tapped = false;
      final span = TextSpan(children: [
        const TextSpan(text: 'before '),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tapped = true,
            child: const SizedBox(width: 24, height: 24),
          ),
        ),
      ]);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 400,
            child: DocxParagraphRenderWidget(text: span),
          ),
        ),
      );

      await tester.tap(find.byType(GestureDetector));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });
  });

  group('ParagraphBuilder uses RenderDocxParagraph for plain text', () {
    testWidgets(
        'a non-selectable plain-text paragraph renders through DocxParagraphRenderWidget, not RichText',
        (tester) async {
      final builder = ParagraphBuilder(
        theme: DocxViewTheme.light(),
        config: const DocxViewConfig(enableSelection: false),
      );
      final paragraph = DocxParagraph(children: [
        DocxText('Plain, bold-free text', fontWeight: DocxFontWeight.bold),
      ]);

      final widget = builder.build(paragraph);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byType(DocxParagraphRenderWidget), findsOneWidget);

      final rendered =
          tester.widget<DocxParagraphRenderWidget>(find.byType(DocxParagraphRenderWidget));
      expect((rendered.text as TextSpan).toPlainText(), 'Plain, bold-free text');
    });

    testWidgets(
        'a paragraph containing an inline image renders through DocxParagraphRenderWidget',
        (tester) async {
      final builder = ParagraphBuilder(
        theme: DocxViewTheme.light(),
        config: const DocxViewConfig(enableSelection: false),
      );
      final paragraph = DocxParagraph(children: [
        DocxText('before '),
        DocxInlineImage(
            bytes: Uint8List(0), extension: 'png', width: 20, height: 20),
        DocxText(' after'),
      ]);

      final widget = builder.build(paragraph);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      // WidgetSpan children (the image) are now laid out as real render
      // children of RenderDocxParagraph via WidgetSpan.extractFromInlineSpan
      // - no more falling back to RichText for this case.
      expect(find.byType(DocxParagraphRenderWidget), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets(
        'selection mode (default) also uses DocxParagraphRenderWidget, wrapped in a SelectionArea',
        (tester) async {
      final builder = ParagraphBuilder(
        theme: DocxViewTheme.light(),
        config: const DocxViewConfig(), // enableSelection defaults to true
      );
      final paragraph =
          DocxParagraph(children: [DocxText('Selectable text')]);

      final widget = builder.build(paragraph);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      // No more forcing the SelectableText.rich/RenderEditable fallback just
      // because selection is on - RenderDocxParagraph now participates in
      // OS-level selection directly (see render_docx_paragraph.dart's
      // _DocxParagraphSelectable).
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(DocxParagraphRenderWidget), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(DocxParagraphRenderWidget),
          matching: find.byType(SelectionArea),
        ),
        findsOneWidget,
      );
    });
  });

  group('RenderDocxParagraph OS-level selection', () {
    testWidgets(
        'dragging across the text under a SelectionArea selects it and '
        'reports a non-empty selected string', (tester) async {
      SelectedContent? content;

      await tester.pumpWidget(
        MaterialApp(
          home: SelectionArea(
            onSelectionChanged: (selected) => content = selected,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: DocxParagraphRenderWidget(text: const TextSpan(text: 'How are you')),
            ),
          ),
        ),
      );

      final paragraph = tester
          .renderObject<RenderDocxParagraph>(find.byType(DocxParagraphRenderWidget));
      Offset offsetFor(int textOffset) => paragraph.localToGlobal(
          paragraph.getCaretRect(TextPosition(offset: textOffset)).center);

      final gesture =
          await tester.startGesture(offsetFor(4), kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(offsetFor(7));
      await gesture.up();
      await tester.pump();

      expect(content, isNotNull);
      expect(content!.plainText, isNotEmpty);
      expect(content!.plainText, 'are');
    });

    testWidgets('a double-tap selects the whole word under the tap',
        (tester) async {
      SelectedContent? content;

      await tester.pumpWidget(
        MaterialApp(
          home: SelectionArea(
            onSelectionChanged: (selected) => content = selected,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: DocxParagraphRenderWidget(text: const TextSpan(text: 'Hello World')),
            ),
          ),
        ),
      );

      final paragraph = tester
          .renderObject<RenderDocxParagraph>(find.byType(DocxParagraphRenderWidget));
      final insideWorld =
          paragraph.localToGlobal(paragraph.getCaretRect(const TextPosition(offset: 8)).center);

      await tester.tapAt(insideWorld);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(insideWorld);
      await tester.pumpAndSettle();

      expect(content, isNotNull);
      expect(content!.plainText, 'World');
    });
  });
}
