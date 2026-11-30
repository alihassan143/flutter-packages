import 'dart:math' as math;

import 'package:flutter/rendering.dart';

class _FloatLayoutParentData extends ContainerBoxParentData<RenderBox> {}

/// A three-child [RenderBox] laying out an optional left float column, a
/// flexible text content column, and an optional right float column side by
/// side - the same shape `ParagraphBuilder._buildFloatingLayout`'s
/// `IntrinsicHeight(Row(...))` already produces (a fixed-width float column
/// on either side with the paragraph text `Expanded` between them), just
/// under one controlled render object instead of four framework widgets.
///
/// All three children are always present (an absent float side is a
/// `SizedBox.shrink()`, the same placeholder `ParagraphBuilder.
/// buildFloatColumn` already returns for an empty side) - this class only
/// has to measure each side's own natural width and give the remainder to
/// content, not track which sides exist.
///
/// The float columns themselves stay plain widgets (typically a `Column` of
/// `Image.memory`s) - nothing about stacking a handful of images is
/// paragraph-text-shaped, so there's no benefit migrating them the way
/// `content` migrates to [DocxParagraphRenderWidget]. See
/// `docx_float_layout_render_widget.dart` for the wrapper and
/// `ParagraphBuilder._buildFloatingLayout` for where this replaces the Row.
class RenderDocxFloatLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FloatLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FloatLayoutParentData> {
  RenderDocxFloatLayout({
    double spacing = 12.0,
    required TextDirection textDirection,
  })  : _spacing = spacing,
        _textDirection = textDirection;

  double _spacing;
  double get spacing => _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  // The Row this class replaces mirrors its children under an RTL
  // Directionality with no explicit textDirection of its own; this render
  // object has no ambient Directionality to read during paint, so it must
  // be told which side is visually "start" explicitly.
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FloatLayoutParentData) {
      child.parentData = _FloatLayoutParentData();
    }
  }

  RenderBox get _left => firstChild!;
  RenderBox get _content => childAfter(_left)!;
  RenderBox get _right => childAfter(_content)!;

  // These intrinsics are approximate - an exact figure would require the
  // same width-dependent reflow performLayout does - but nothing in this
  // tree queries them through an IntrinsicWidth/IntrinsicHeight ancestor
  // today, so getting them exactly right isn't worth the duplicated layout
  // work. Revisit if that changes.
  @override
  double computeMinIntrinsicWidth(double height) =>
      _left.getMinIntrinsicWidth(height) +
      _content.getMinIntrinsicWidth(height) +
      _right.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _left.getMaxIntrinsicWidth(height) +
      _content.getMaxIntrinsicWidth(height) +
      _right.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
        _left.getMinIntrinsicHeight(width),
        math.max(
          _content.getMinIntrinsicHeight(width),
          _right.getMinIntrinsicHeight(width),
        ),
      );

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _content.getDistanceToActualBaseline(baseline);

  @override
  void performLayout() {
    final left = _left;
    final content = _content;
    final right = _right;

    final maxWidth = constraints.maxWidth;
    left.layout(BoxConstraints(maxWidth: maxWidth), parentUsesSize: true);
    right.layout(BoxConstraints(maxWidth: maxWidth), parentUsesSize: true);

    final leftWidth = left.size.width;
    final rightWidth = right.size.width;
    final leftGap = leftWidth > 0 ? _spacing : 0.0;
    final rightGap = rightWidth > 0 ? _spacing : 0.0;
    final contentWidth =
        (maxWidth - leftWidth - leftGap - rightWidth - rightGap)
            .clamp(0.0, double.infinity);
    content.layout(
      BoxConstraints(minWidth: contentWidth, maxWidth: contentWidth),
      parentUsesSize: true,
    );

    // "left"/"right" are the model's fixed sides (unaffected by the
    // viewer's own text direction - DocxFloat already carries its own
    // explicit side), but the Row this replaces mirrored visual placement
    // under RTL Directionality; match that by swapping which side paints
    // where, not by swapping the children's meaning.
    final leftOnScreen = _textDirection == TextDirection.ltr ? left : right;
    final rightOnScreen = _textDirection == TextDirection.ltr ? right : left;
    final leftOnScreenGap =
        _textDirection == TextDirection.ltr ? leftGap : rightGap;
    final rightOnScreenGap =
        _textDirection == TextDirection.ltr ? rightGap : leftGap;

    (leftOnScreen.parentData as _FloatLayoutParentData).offset = Offset.zero;
    (content.parentData as _FloatLayoutParentData).offset =
        Offset(leftOnScreen.size.width + leftOnScreenGap, 0);
    (rightOnScreen.parentData as _FloatLayoutParentData).offset = Offset(
      leftOnScreen.size.width + leftOnScreenGap + contentWidth + rightOnScreenGap,
      0,
    );

    final height = math.max(
      left.size.height,
      math.max(content.size.height, right.size.height),
    );
    size = constraints.constrain(Size(maxWidth, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
