import 'package:docx_file_viewer/src/rendering/docx_table_render_widget.dart';
import 'package:docx_file_viewer/src/rendering/render_docx_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _cell(String text, {double width = 40, double height = 20}) {
  return SizedBox(width: width, height: height, child: Text(text));
}

/// Wraps [child] so the test viewport's tight constraints don't force it to
/// the full 800x600 surface - loosens them to the child's own natural size,
/// anchored at the origin so `getTopLeft` comparisons stay simple.
Widget _unconstrained(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.topLeft, child: child),
  );
}

void main() {
  group('RenderDocxTable', () {
    testWidgets('positions cells in a grid by row and column',
        (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(_unconstrained(DocxTableRenderWidget(
        key: key,
        rows: [
          [_cell('A1', width: 50), _cell('B1', width: 30)],
          [_cell('A2', width: 50), _cell('B2', width: 30)],
        ],
        cellWidths: const [
          [50, 30],
          [50, 30],
        ],
      )));

      final render = key.currentContext!.findRenderObject() as RenderDocxTable;
      expect(render.size.width, 80);

      final a1 = tester.getTopLeft(find.text('A1'));
      final b1 = tester.getTopLeft(find.text('B1'));
      final a2 = tester.getTopLeft(find.text('A2'));
      expect(b1.dx - a1.dx, 50);
      expect(a1.dx, a2.dx);
      expect(a2.dy, greaterThan(a1.dy));
    });

    testWidgets('stretches every cell in a row to the tallest cell',
        (tester) async {
      final tallKey = GlobalKey();
      final shortKey = GlobalKey();

      await tester.pumpWidget(_unconstrained(DocxTableRenderWidget(
        rows: [
          [
            SizedBox(key: tallKey, width: 40, height: 80),
            SizedBox(key: shortKey, width: 40, height: 10),
          ],
        ],
        cellWidths: const [
          [40, 40],
        ],
      )));

      final tallBox = tallKey.currentContext!.findRenderObject() as RenderBox;
      final shortBox =
          shortKey.currentContext!.findRenderObject() as RenderBox;
      expect(tallBox.size.height, 80);
      // Stretched to match the row's tallest cell, same as the old
      // `Row(crossAxisAlignment: stretch)` this replaces.
      expect(shortBox.size.height, 80);
    });

    testWidgets('a colSpan cell uses the summed width of the columns it covers',
        (tester) async {
      final key = GlobalKey();

      await tester.pumpWidget(_unconstrained(DocxTableRenderWidget(
        key: key,
        rows: [
          [_cell('Spanned', width: 80)],
          [_cell('C1', width: 40), _cell('C2', width: 40)],
        ],
        cellWidths: const [
          [80],
          [40, 40],
        ],
      )));

      final render = key.currentContext!.findRenderObject() as RenderDocxTable;
      expect(render.size.width, 80);

      final spanned = tester.getSize(find.text('Spanned'));
      expect(spanned.width, 80);
    });

    testWidgets('respects an explicit row minimum height', (tester) async {
      final cellKey = GlobalKey();

      await tester.pumpWidget(_unconstrained(DocxTableRenderWidget(
        rows: [
          [SizedBox(key: cellKey, width: 40, height: 10)],
        ],
        cellWidths: const [
          [40],
        ],
        rowMinHeights: const [100],
      )));

      final cellBox = cellKey.currentContext!.findRenderObject() as RenderBox;
      expect(cellBox.size.height, 100);
    });

    testWidgets(
        'mirrors column order under RTL, same as the Row it replaces',
        (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: DocxTableRenderWidget(
              rows: [
                [_cell('A1', width: 50), _cell('B1', width: 30)],
              ],
              cellWidths: const [
                [50, 30],
              ],
            ),
          ),
        ),
      );

      // Model order is still [A1, B1], but under RTL the first cell in that
      // order visually starts from the right edge - A1 ends up to the
      // right of B1, mirroring what an RTL-ambient Row would do.
      final a1 = tester.getTopLeft(find.text('A1'));
      final b1 = tester.getTopLeft(find.text('B1'));
      expect(a1.dx, greaterThan(b1.dx));
      expect(a1.dx - b1.dx, 30);
      expect(b1.dx, 0);
    });
  });
}
