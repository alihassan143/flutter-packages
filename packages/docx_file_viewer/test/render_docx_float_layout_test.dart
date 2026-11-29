import 'dart:typed_data';

import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/docx_file_viewer.dart';
import 'package:docx_file_viewer/src/widget_generator/paragraph_builder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RenderDocxFloatLayout', () {
    testWidgets('content column fills the width left over by the float',
        (tester) async {
      final key = GlobalKey();

      // Scaffold's body gives its child loose (not tight-to-screen)
      // constraints, so the SizedBox below can actually shrink to 300 - a
      // bare Directionality/SizedBox pumped directly inherits the test
      // window's own tight constraints as its parent instead.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: DocxFloatLayoutRenderWidget(
                key: key,
                left: const SizedBox(width: 50, height: 50),
                content: DocxParagraphRenderWidget(
                  text: TextSpan(text: 'Beside the float.'),
                ),
                right: const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxFloatLayout;
      final left = render.firstChild!;
      final content = render.childAfter(left)! as RenderDocxParagraph;

      // Content starts after the float plus the fixed spacing.
      expect((content.parentData! as BoxParentData).offset.dx, 50 + 12);
      // ... and is narrower than the full 300px by exactly that amount.
      expect(content.size.width, 300 - 50 - 12);
    });

    testWidgets('both float columns absent leaves content the full width',
        (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: DocxFloatLayoutRenderWidget(
                key: key,
                left: const SizedBox.shrink(),
                content: DocxParagraphRenderWidget(
                  text: TextSpan(text: 'No floats here.'),
                ),
                right: const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );

      final render =
          key.currentContext!.findRenderObject() as RenderDocxFloatLayout;
      final content = render.childAfter(render.firstChild!)!;
      expect((content.parentData! as BoxParentData).offset.dx, 0);
      expect(content.size.width, 200);
    });
  });

  group('ParagraphBuilder uses RenderDocxFloatLayout without selection', () {
    testWidgets(
        'a non-selectable paragraph with a right float renders through '
        'DocxFloatLayoutRenderWidget, not Row/SelectableText', (tester) async {
      final image = DocxInlineImage(
        bytes: _tinyGif(),
        extension: 'gif',
        width: 50,
        height: 50,
        positionMode: DocxDrawingPosition.floating,
        hAlign: DrawingHAlign.right,
      );
      final paragraph = DocxParagraph(
        children: [
          DocxText('Text beside a right float.'),
          image,
        ],
      );

      final builder = ParagraphBuilder(
        config: const DocxViewConfig(enableSelection: false),
        theme: DocxViewTheme.light(),
        docxTheme: DocxTheme.empty(),
      );

      await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: builder.build(paragraph))));

      expect(find.byType(DocxFloatLayoutRenderWidget), findsOneWidget);
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byType(DocxParagraphRenderWidget), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });
  });
}

Uint8List _tinyGif() {
  return Uint8List.fromList([
    0x47, 0x49, 0x46, 0x38, 0x39, 0x61, // GIF89a
    0x01, 0x00, 0x01, 0x00, // 1x1 dimensions
    0x80, 0x00, 0x00, // Global Color Table Flag
    0xff, 0xff, 0xff, // White
    0x00, 0x00, 0x00, // Black
    0x21, 0xf9, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, // Graphic Control Extension
    0x2c, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
    0x00, // Image Descriptor
    0x02, 0x02, 0x44, 0x01, 0x00, 0x3b // Image Data + Terminator
  ]);
}
