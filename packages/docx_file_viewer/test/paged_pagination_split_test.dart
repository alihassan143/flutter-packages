// Regression test: paged mode must flow an oversized paragraph/list/table
// across multiple pages instead of letting it overflow a single page's
// Container. Before this fix, DocxWidgetGenerator bucketed whole elements
// by estimated height, so anything taller than one page just overflowed.
import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/src/docx_view_config.dart';
import 'package:docx_file_viewer/src/rendering/docx_paragraph_render_widget.dart';
import 'package:docx_file_viewer/src/widget_generator/docx_widget_generator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DocxBuiltDocument _docWith(List<DocxNode> elements) => DocxBuiltDocument(
      elements: elements,
      footnotes: [],
      endnotes: [],
      theme: DocxTheme(colors: DocxThemeColors(), fonts: DocxThemeFonts()),
    );

Future<void> _pump(WidgetTester tester, Widget page) {
  return tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: page))));
}

/// Whether [needle] appears anywhere in the currently-pumped widget tree -
/// in a Text/RichText/SelectableText/EditableText (what `find.textContaining`
/// already covers), or in a DocxParagraphRenderWidget's span (the common,
/// non-float, default-config render-object path `find.textContaining` can't
/// see, since it isn't one of those four widget types).
bool _hasTextContaining(WidgetTester tester, String needle) {
  if (find.textContaining(needle).evaluate().isNotEmpty) return true;
  return tester
      .widgetList<DocxParagraphRenderWidget>(find.byType(DocxParagraphRenderWidget))
      .any((w) => w.text.toPlainText().contains(needle));
}

void main() {
  testWidgets('an oversized paragraph is split across pages, not overflowed',
      (tester) async {
    final words = List.generate(200, (i) => 'WORD$i');
    final doc = _docWith([
      DocxParagraph(
          children: [DocxText(words.join(' '), fontSize: 20)]),
    ]);

    const config =
        DocxViewConfig(pageMode: DocxPageMode.paged, pageWidth: 300, pageHeight: 400);
    final generator = DocxWidgetGenerator(config: config);
    final pages = generator.generateWidgets(doc);

    expect(pages.length, greaterThan(1));

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'WORD0'), isTrue);
    expect(_hasTextContaining(tester, 'WORD199'), isFalse);

    await _pump(tester, pages.last);
    expect(_hasTextContaining(tester, 'WORD199'), isTrue);
  });

  testWidgets('an oversized list is split between items, not overflowed',
      (tester) async {
    final items = List.generate(
        60, (i) => DocxListItem.text('Item number $i with some filler text'));
    final doc = _docWith([DocxList(items: items)]);

    const config =
        DocxViewConfig(pageMode: DocxPageMode.paged, pageWidth: 300, pageHeight: 400);
    final generator = DocxWidgetGenerator(config: config);
    final pages = generator.generateWidgets(doc);

    expect(pages.length, greaterThan(1));

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'Item number 0 '), isTrue);
    expect(_hasTextContaining(tester, 'Item number 59 '), isFalse);

    await _pump(tester, pages.last);
    expect(_hasTextContaining(tester, 'Item number 59 '), isTrue);
  });

  testWidgets('an oversized table is split between rows, not overflowed',
      (tester) async {
    final rows = List.generate(
        60,
        (i) => DocxTableRow(cells: [
              DocxTableCell(children: [
                DocxParagraph(
                    children: [DocxText('Row $i cell content here')])
              ]),
            ]));
    final doc = _docWith([DocxTable(rows: rows)]);

    const config =
        DocxViewConfig(pageMode: DocxPageMode.paged, pageWidth: 300, pageHeight: 400);
    final generator = DocxWidgetGenerator(config: config);
    final pages = generator.generateWidgets(doc);

    expect(pages.length, greaterThan(1));

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'Row 0 cell'), isTrue);
    expect(_hasTextContaining(tester, 'Row 59 cell'), isFalse);

    await _pump(tester, pages.last);
    expect(_hasTextContaining(tester, 'Row 59 cell'), isTrue);
  });

  test('DocxWidgetGenerator yields a single page for short content', () {
    const config =
        DocxViewConfig(pageMode: DocxPageMode.paged, pageWidth: 794);
    final generator = DocxWidgetGenerator(config: config);
    final doc = _docWith(
        [DocxParagraph(children: [DocxText('Short paragraph.')])]);

    final widgets = generator.generateWidgets(doc);

    expect(widgets.length, 1);
  });
}
