import 'package:flutter/widgets.dart';

import 'render_docx_float_layout.dart';

/// Thin [MultiChildRenderObjectWidget] wrapping [RenderDocxFloatLayout].
///
/// [left] and [right] are typically a `Column` of `Image.memory`s (or
/// `SizedBox.shrink()` when that side has no floats - see
/// `ParagraphBuilder.buildFloatColumn`); [content] is typically a
/// [DocxParagraphRenderWidget], but falls back to `RichText`/
/// `SelectableText.rich` when OS-level selection is on - see
/// `ParagraphBuilder._buildFloatingLayout`.
class DocxFloatLayoutRenderWidget extends MultiChildRenderObjectWidget {
  DocxFloatLayoutRenderWidget({
    super.key,
    required this.left,
    required this.content,
    required this.right,
    this.spacing = 12.0,
  }) : super(children: [left, content, right]);

  final Widget left;
  final Widget content;
  final Widget right;
  final double spacing;

  @override
  RenderDocxFloatLayout createRenderObject(BuildContext context) {
    return RenderDocxFloatLayout(
      spacing: spacing,
      textDirection: Directionality.of(context),
    );
  }

  @override
  void updateRenderObject(
      BuildContext context, RenderDocxFloatLayout renderObject) {
    renderObject
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}
