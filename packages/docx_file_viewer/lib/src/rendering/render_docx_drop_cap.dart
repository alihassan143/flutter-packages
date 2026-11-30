import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show WidgetSpan;

import '../widgets/drop_cap_text.dart';
import 'render_docx_paragraph.dart';

class _DropCapParentData extends ContainerBoxParentData<RenderBox> {}

/// A three-child [RenderBox] implementing `DropCapText`'s `DropCapMode.
/// inside` layout - the only mode `ParagraphBuilder.buildDropCap` actually
/// uses - as a real render object instead of a `LayoutBuilder` + `Column` +
/// `Row` + two `RichText`s rebuilt from scratch every frame.
///
/// Children, in order: the drop cap glyph, the narrow first-[dropCapLines]-
/// lines text (beside the glyph), and the full-width remainder text (below
/// both). All three are [RenderDocxParagraph]s - reused rather than
/// reimplemented, the same reasoning `RenderDocxListItem` documents for its
/// marker/content columns.
///
/// Splitting the paragraph's text between the narrow and remainder children
/// is width-dependent (how many characters fit in [dropCapLines] lines
/// beside the glyph changes with the available width), so it can't be done
/// once when the widget tree is built the way `RenderDocxListItem`'s
/// children can. Instead [performLayout] re-slices the full span - read off
/// the narrow child's own `text` field, which the widget wrapper feeds the
/// *unsliced* span into on every rebuild, see
/// `docx_drop_cap_render_widget.dart` - with a throwaway [TextPainter],
/// exactly the measurement `DropCapText.build()` does, then overwrites both
/// text children's `text` before laying them out.
///
/// Known gaps versus `DropCapText`: no `DropCapMode.upwards`/`aside`/
/// `baseline`, no `dropCapPosition` (RTL-mirrored layout), no custom
/// `indentation`, and `forceNoDescent`'s glyph-height trim isn't replicated
/// (cosmetic only - a few pixels of row height - and `buildDropCap` always
/// passes an explicit `dropCapLines`, so unlike `DropCapText` this class
/// never needs glyph height to decide line count in the first place). None
/// of those are exercised by `buildDropCap`'s single call site; `DropCapText`
/// itself is untouched and still used whenever `DocxViewConfig.
/// enableSelection` is on (this render core has no OS-level selection yet,
/// the same gap `RenderDocxParagraph` documents).
class RenderDocxDropCap extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DropCapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DropCapParentData> {
  RenderDocxDropCap({
    required TextSpan text,
    required int dropCapLines,
    EdgeInsets dropCapPadding = EdgeInsets.zero,
    required TextDirection textDirection,
  })  : _text = text,
        _dropCapLines = dropCapLines,
        _dropCapPadding = dropCapPadding,
        _textDirection = textDirection;

  // The full, unsliced rest-of-paragraph span. Kept as our own field rather
  // than read back from the narrow child's `.text` (which performLayout
  // overwrites with just its slice) - a pure relayout with no accompanying
  // widget rebuild must still see the real full span, not the previous
  // pass's already-sliced fragment.
  TextSpan _text;
  set text(TextSpan value) {
    if (_text == value) return;
    _text = value;
    markNeedsLayout();
  }

  int _dropCapLines;
  set dropCapLines(int value) {
    if (_dropCapLines == value) return;
    _dropCapLines = value;
    markNeedsLayout();
  }

  EdgeInsets _dropCapPadding;
  set dropCapPadding(EdgeInsets value) {
    if (_dropCapPadding == value) return;
    _dropCapPadding = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DropCapParentData) {
      child.parentData = _DropCapParentData();
    }
  }

  RenderDocxParagraph get _capGlyph => firstChild! as RenderDocxParagraph;
  RenderDocxParagraph get _narrowText =>
      childAfter(_capGlyph)! as RenderDocxParagraph;
  RenderDocxParagraph get _remainderText =>
      childAfter(_narrowText)! as RenderDocxParagraph;

  @override
  void performLayout() {
    final capGlyph = _capGlyph;
    final narrowText = _narrowText;
    final remainderText = _remainderText;
    final maxWidth = constraints.maxWidth;

    capGlyph.layout(const BoxConstraints(), parentUsesSize: true);
    final capWidth = capGlyph.size.width + _dropCapPadding.horizontal;
    final capHeight = capGlyph.size.height + _dropCapPadding.vertical;
    final boundsWidth = (maxWidth - capWidth).clamp(0.0, double.infinity);

    final fullSpan = _text;

    // A glyph at least as wide as the paragraph leaves no room for a narrow
    // column at all - send every bit of body text straight to the full-width
    // remainder below rather than let the measurer below (which only checks
    // whether text overflows `dropCapLines` lines, not whether that width is
    // literally zero) decide a short body "fits" in a column with no width
    // to actually show it in.
    var charIndexEnd = boundsWidth > 0 ? fullSpan.toPlainText().length : 0;
    if (_dropCapLines > 0 && boundsWidth > 0) {
      // This measurer only needs text metrics (line height, character
      // offsets), never paints or sizes any inline widget - but
      // TextPainter.layout asserts a placeholder-dimensions entry per
      // WidgetSpan regardless, so a rest-of-paragraph containing an inline
      // image/shape/math would otherwise crash here. Dummy zero-size
      // placeholders satisfy the assert without doing real widget layout.
      final placeholderCount = _countWidgetSpans(fullSpan);
      final measurer =
          TextPainter(text: fullSpan, textDirection: _textDirection)
            ..setPlaceholderDimensions(List.filled(
              placeholderCount,
              const PlaceholderDimensions(
                size: Size.zero,
                alignment: PlaceholderAlignment.middle,
              ),
            ))
            ..layout(maxWidth: boundsWidth);
      final yPos = _dropCapLines * measurer.preferredLineHeight;
      final charIndex = measurer.getPositionForOffset(Offset(0, yPos)).offset;
      measurer
        ..maxLines = _dropCapLines
        ..layout(maxWidth: boundsWidth);
      if (measurer.didExceedMaxLines) charIndexEnd = charIndex;
      measurer.dispose();
    }

    // RenderObject forbids a plain field write that calls markNeedsLayout on
    // a child while the parent's own performLayout is running ("must not
    // mutate its descendants") - invokeLayoutCallback is the framework's
    // sanctioned escape hatch for exactly this (a parent that needs to
    // reconfigure a child using information only available mid-layout; e.g.
    // CustomMultiChildLayout's own delegate does the same).
    invokeLayoutCallback<BoxConstraints>((_) {
      narrowText.text =
          sliceDropCapTextSpan(fullSpan, 0, charIndexEnd) ?? const TextSpan();
      remainderText.text =
          sliceDropCapTextSpan(fullSpan, charIndexEnd) ?? const TextSpan();
    });

    narrowText.layout(BoxConstraints(maxWidth: boundsWidth), parentUsesSize: true);
    remainderText.layout(BoxConstraints(maxWidth: maxWidth), parentUsesSize: true);

    (capGlyph.parentData as _DropCapParentData).offset =
        Offset(_dropCapPadding.left, _dropCapPadding.top);
    (narrowText.parentData as _DropCapParentData).offset =
        Offset(capWidth, 0);
    final topRowHeight = math.max(capHeight, narrowText.size.height);
    (remainderText.parentData as _DropCapParentData).offset =
        Offset(0, topRowHeight);

    size = constraints
        .constrain(Size(maxWidth, topRowHeight + remainderText.size.height));
  }

  // Approximate, same reasoning as RenderDocxFloatLayout's intrinsics -
  // nothing in this tree queries them through an Intrinsic* ancestor, and an
  // exact figure would mean duplicating the width-dependent slice above.
  @override
  double computeMinIntrinsicWidth(double height) =>
      _capGlyph.getMinIntrinsicWidth(height) +
      _narrowText.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _capGlyph.getMaxIntrinsicWidth(height) +
      _remainderText.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _capGlyph.getMinIntrinsicHeight(width) +
      _remainderText.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _capGlyph.getDistanceToActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    // A drop-cap glyph wider than the available column clamps boundsWidth
    // to 0 above rather than growing past it, but the glyph's own natural
    // width (laid out unconstrained) can still exceed `size` in that case -
    // clip so it's cropped instead of painting past this box's bounds.
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) => defaultPaint(context, offset),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

int _countWidgetSpans(InlineSpan span) {
  var count = 0;
  span.visitChildren((child) {
    if (child is WidgetSpan) count++;
    return true;
  });
  return count;
}
