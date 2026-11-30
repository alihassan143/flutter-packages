import 'package:flutter/widgets.dart';

import 'render_docx_table.dart';

/// Thin [MultiChildRenderObjectWidget] wrapping [RenderDocxTable].
///
/// [rows] is the already-built per-row cell widget lists - exactly what
/// `TableBuilder._buildRow` produces today (one widget per occupied grid
/// slot, including empty placeholder cells for a vertical merge's
/// continuation rows), and [cellWidths] is the matching per-row list of
/// column widths (a colSpan cell's width already summed across the columns
/// it covers).
class DocxTableRenderWidget extends MultiChildRenderObjectWidget {
  DocxTableRenderWidget({
    super.key,
    required this.rows,
    required this.cellWidths,
    List<double>? rowMinHeights,
  })  : assert(rows.length == cellWidths.length),
        rowMinHeights = rowMinHeights ?? List.filled(rows.length, 0),
        super(children: rows.expand((row) => row).toList());

  final List<List<Widget>> rows;
  final List<List<double>> cellWidths;
  final List<double> rowMinHeights;

  List<int> get _rowLengths => [for (final row in rows) row.length];
  List<double> get _flatCellWidths =>
      [for (final widths in cellWidths) ...widths];

  @override
  RenderDocxTable createRenderObject(BuildContext context) {
    return RenderDocxTable(
      rowLengths: _rowLengths,
      cellWidths: _flatCellWidths,
      rowMinHeights: rowMinHeights,
      textDirection: Directionality.of(context),
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderDocxTable renderObject) {
    renderObject
      ..rowLengths = _rowLengths
      ..cellWidths = _flatCellWidths
      ..rowMinHeights = rowMinHeights
      ..textDirection = Directionality.of(context);
  }
}
