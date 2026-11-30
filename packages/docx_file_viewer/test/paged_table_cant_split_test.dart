// Regression test for issue #67: a table row marked `cantSplit`
// (`DocxTableRow.cantSplit`, OOXML `<w:cantSplit/>`) that doesn't fit what's
// left of the current page must move whole to a fresh page, rather than
// being forced into that leftover space. Non-cantSplit rows keep the old
// "force it in, it's the only thing that fits" fallback - this only changes
// behavior for rows that explicitly opt in (`_splitTableToFit`,
// docx_widget_generator.dart).
import 'package:docx_creator/docx_creator.dart';
import 'package:docx_file_viewer/src/docx_view_config.dart';
import 'package:docx_file_viewer/src/rendering/docx_paragraph_render_widget.dart';
import 'package:docx_file_viewer/src/widget_generator/docx_widget_generator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether [needle] appears anywhere in the currently-pumped widget tree -
/// in a Text/RichText/SelectableText/EditableText (what `find.textContaining`
/// already covers), or in a DocxParagraphRenderWidget's span (the default,
/// non-float render-object path `find.textContaining` can't see, since it
/// isn't one of those four widget types).
bool _hasTextContaining(WidgetTester tester, String needle) {
  if (find.textContaining(needle).evaluate().isNotEmpty) return true;
  return tester
      .widgetList<DocxParagraphRenderWidget>(find.byType(DocxParagraphRenderWidget))
      .any((w) => w.text.toPlainText().contains(needle));
}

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

List<Widget> _generate(bool firstRowCantSplit) {
  final rowWords = List.generate(30, (i) => 'rw$i').join(' ');
  // `spacingBefore: 5550` twips (= 370px) plus one line of text leaves
  // ~390px used out of this page's ~404px budget (pageHeight 600 - the
  // generator's fixed page/header-footer margins) - a remainder smaller
  // than a table row (each row below measures to roughly 190px).
  final doc = _docWith([
    DocxParagraph(
        spacingBefore: 5550, spacingAfter: 0, children: [DocxText('filler')]),
    DocxTable(
        rows: List.generate(
            10,
            (i) => DocxTableRow(
                  cantSplit: i == 0 && firstRowCantSplit,
                  cells: [
                    DocxTableCell(
                        children: [DocxParagraph(children: [DocxText('ROW$i $rowWords')])]),
                  ],
                ))),
  ]);

  const config = DocxViewConfig(
      pageMode: DocxPageMode.paged, pageWidth: 300, pageHeight: 600);
  return DocxWidgetGenerator(config: config).generateWidgets(doc);
}

void main() {
  testWidgets(
      'a cantSplit row that does not fit the remaining page moves whole to '
      'a fresh page', (tester) async {
    final pages = _generate(true);
    expect(pages.length, greaterThan(1));

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'filler'), isTrue);
    expect(_hasTextContaining(tester, 'ROW0'), isFalse);

    await _pump(tester, pages[1]);
    expect(_hasTextContaining(tester, 'ROW0'), isTrue);
  });

  testWidgets(
      'without cantSplit, the same row is forced onto the page it does not '
      'fit (pre-existing fallback, unchanged)', (tester) async {
    final pages = _generate(false);

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'filler'), isTrue);
    expect(_hasTextContaining(tester, 'ROW0'), isTrue);
  });

  testWidgets(
      'a cantSplit first row taller than a whole fresh page is forced in '
      'alone, and later rows keep paginating across further pages instead '
      'of all being crammed onto that one overflowing page', (tester) async {
    // ROW0 alone (300 words) measures far taller than this page's ~500px
    // budget; ROW1..ROW9 (30 words each) are each a normal, much shorter
    // row - if the bug CodeRabbit flagged on #150 were still here,
    // `_splitTableToFit` would report "nothing fits" for the whole table
    // once ROW0's cantSplit forces an empty-slot retry, and the outer
    // pagination fallback would then place the *entire* remaining table -
    // every one of ROW0..ROW9 - on this single page instead of continuing
    // to split it across later pages.
    final row0Words = List.generate(300, (i) => 'rw$i').join(' ');
    final otherRowWords = List.generate(30, (i) => 'rw$i').join(' ');
    final doc = _docWith([
      DocxTable(
          rows: List.generate(
              10,
              (i) => DocxTableRow(
                    cantSplit: i == 0,
                    cells: [
                      DocxTableCell(children: [
                        DocxParagraph(children: [
                          DocxText('ROW$i ${i == 0 ? row0Words : otherRowWords}')
                        ])
                      ]),
                    ],
                  ))),
    ]);

    const config = DocxViewConfig(
        pageMode: DocxPageMode.paged, pageWidth: 300, pageHeight: 600);
    final pages = DocxWidgetGenerator(config: config).generateWidgets(doc);

    expect(pages.length, greaterThan(2),
        reason: 'ROW0 forced alone onto page 1 leaves ROW1+ to paginate '
            'across at least one more page, rather than all 10 rows '
            'landing on page 1');

    await _pump(tester, pages.first);
    expect(_hasTextContaining(tester, 'ROW0'), isTrue);
    expect(_hasTextContaining(tester, 'ROW1'), isFalse,
        reason: 'ROW1 must not be crammed onto the same overflowing page '
            'as the oversized ROW0');
  });
}
