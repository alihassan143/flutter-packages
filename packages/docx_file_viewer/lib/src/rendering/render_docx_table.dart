import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

class _TableCellParentData extends ContainerBoxParentData<RenderBox> {}

/// A [RenderBox] laying out a table's rows and cells directly, replacing
/// `table_builder.dart`'s old `Column(rows: [IntrinsicHeight(Row(cells))..])`
/// composition with one render object doing the same two-step measurement
/// per row - find the tallest cell, then stretch every cell in that row to
/// it - [RenderIntrinsicHeight] itself does for a single child: ask each
/// cell its [RenderBox.getMaxIntrinsicHeight] at its column width (safe for
/// any child, including [RenderDocxParagraph]/[RenderDocxListItem], neither
/// of which implements [RenderBox.computeDryLayout]), then lay it out once
/// for real with that height as a tight constraint.
///
/// Children are the already-built cell widgets - background/border/padding/
/// content, see `TableBuilder._buildCell`, unchanged - flattened across all
/// rows in row-major order. [rowLengths] says how many children belong to
/// each row and [cellWidths] (same flat order) gives each child's column
/// width - a colSpan cell's width is already the sum of the columns it
/// covers, computed by `TableBuilder._buildRow`'s existing
/// `skipCounts`/`skipColSpans` bookkeeping, unchanged by this migration.
/// [rowMinHeights] carries `DocxTableRow.height` (0 where unset), mirroring
/// the old per-row `ConstrainedBox(minHeight: ...)`.
///
/// Row span (vertical merge) is unaffected by this render object:
/// `_buildRow` already represents a continued merge as an empty bordered
/// placeholder cell in the row it continues into, rather than one cell
/// literally spanning two rows (same approximation the old `Row`-based
/// layout used) - nothing here needs to know a merge is happening.
class RenderDocxTable extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TableCellParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TableCellParentData> {
  RenderDocxTable({
    required List<int> rowLengths,
    required List<double> cellWidths,
    List<double>? rowMinHeights,
    TextDirection textDirection = TextDirection.ltr,
    List<RenderBox>? children,
  })  : _rowLengths = rowLengths,
        _cellWidths = cellWidths,
        _rowMinHeights = rowMinHeights ?? List.filled(rowLengths.length, 0),
        _textDirection = textDirection {
    addAll(children);
  }

  List<int> _rowLengths;
  List<int> get rowLengths => _rowLengths;
  set rowLengths(List<int> value) {
    if (listEquals(_rowLengths, value)) return;
    _rowLengths = value;
    markNeedsLayout();
  }

  List<double> _cellWidths;
  List<double> get cellWidths => _cellWidths;
  set cellWidths(List<double> value) {
    if (listEquals(_cellWidths, value)) return;
    _cellWidths = value;
    markNeedsLayout();
  }

  /// Per-row minimum height (twips-derived pixels), mirroring the old
  /// `ConstrainedBox(minHeight: row.height)` wrap around a row's `Row` -
  /// `0` where `DocxTableRow.height` was null.
  List<double> _rowMinHeights;
  List<double> get rowMinHeights => _rowMinHeights;
  set rowMinHeights(List<double> value) {
    if (listEquals(_rowMinHeights, value)) return;
    _rowMinHeights = value;
    markNeedsLayout();
  }

  // The Row this class replaces mirrors its children under an RTL
  // Directionality with no explicit textDirection of its own; this render
  // object has no ambient Directionality to read during paint, so it must
  // be told which side is visually "start" explicitly - same reasoning
  // RenderDocxFloatLayout documents for itself.
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableCellParentData) {
      child.parentData = _TableCellParentData();
    }
  }

  double get _tableWidth {
    if (_rowLengths.isEmpty) return 0;
    var width = 0.0;
    for (var k = 0; k < _rowLengths.first; k++) {
      width += _cellWidths[k];
    }
    return width;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _tableWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => _tableWidth;

  @override
  double computeMinIntrinsicHeight(double width) => _measureHeight();

  @override
  double computeMaxIntrinsicHeight(double width) => _measureHeight();

  /// Sum of each row's tallest cell, via the same safe
  /// [RenderBox.getMaxIntrinsicHeight] query [performLayout] uses - no
  /// child [RenderBox] layout/mutation happens here.
  double _measureHeight() {
    var height = 0.0;
    var childStart = 0;
    RenderBox? child = firstChild;
    for (var r = 0; r < _rowLengths.length; r++) {
      final length = _rowLengths[r];
      var rowHeight = _rowMinHeights[r];
      var c = child;
      for (var k = 0; k < length; k++) {
        final w = _cellWidths[childStart + k];
        final cellHeight = c!.getMaxIntrinsicHeight(w);
        if (cellHeight > rowHeight) rowHeight = cellHeight;
        c = childAfter(c);
      }
      height += rowHeight;
      childStart += length;
      child = c;
    }
    return height;
  }

  @override
  void performLayout() {
    var y = 0.0;
    var childStart = 0;
    RenderBox? child = firstChild;
    for (var r = 0; r < _rowLengths.length; r++) {
      final length = _rowLengths[r];
      // Find this row's tallest cell without laying any of them out yet -
      // same `getMaxIntrinsicHeight` query `RenderIntrinsicHeight` uses to
      // pick the tight height it then lays its child out with.
      var rowHeight = _rowMinHeights[r];
      var c = child;
      for (var k = 0; k < length; k++) {
        final w = _cellWidths[childStart + k];
        final cellHeight = c!.getMaxIntrinsicHeight(w);
        if (cellHeight > rowHeight) rowHeight = cellHeight;
        c = childAfter(c);
      }

      // Lay out every cell in this row for real, once, stretched to
      // `rowHeight` (matches `CrossAxisAlignment.stretch` on the old `Row`
      // this replaces), and position it. RTL mirrors which edge the first
      // cell in model order starts from, same as the Row this replaces did
      // for free under an ambient RTL Directionality.
      final isRtl = _textDirection == TextDirection.rtl;
      var x = isRtl ? _tableWidth : 0.0;
      c = child;
      for (var k = 0; k < length; k++) {
        final w = _cellWidths[childStart + k];
        c!.layout(BoxConstraints.tightFor(width: w, height: rowHeight));
        if (isRtl) x -= w;
        (c.parentData as _TableCellParentData).offset = Offset(x, y);
        if (!isRtl) x += w;
        c = childAfter(c);
      }

      y += rowHeight;
      childStart += length;
      child = c;
    }
    size = constraints.constrain(Size(_tableWidth, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
