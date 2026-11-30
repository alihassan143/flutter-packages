import 'package:flutter/widgets.dart';

import 'docx_paragraph_render_widget.dart';
import 'render_docx_drop_cap.dart';

/// [MultiChildRenderObjectWidget] wrapping [RenderDocxDropCap].
///
/// [capLetter]/[capStyle] build the glyph child; [text] (the full, unsliced
/// rest-of-paragraph span) is handed to *both* the narrow and remainder
/// children - [RenderDocxDropCap.performLayout] re-slices it into the two
/// per layout, since how much fits beside the glyph depends on the
/// available width. Passing the same unsliced span on every rebuild (rather
/// than trying to precompute a slice here, before layout has run) is what
/// lets that re-slice see this widget's latest [text] instead of a stale
/// one from the previous layout pass.
///
/// [WidgetSpan]s are stripped out of what the narrow/remainder children
/// actually render ([_stripWidgetSpans]): the framework extracts each
/// child's attached [WidgetSpan] widgets once, from this constructor's
/// [text], and that fixed set is shared unsliced by both children - but
/// [RenderDocxDropCap.performLayout] re-slices by character offset, which
/// can cut a [WidgetSpan] away from the attached widget that was extracted
/// for it. [TextPainter.setPlaceholderDimensions] asserts on that mismatch.
/// Reconciling a dynamic per-slice placeholder count against one fixed
/// widget-tree child list isn't worth it for what `buildDropCap`'s single
/// call site needs - inline widgets simply don't render inside a drop
/// cap's rest-of-paragraph, one more entry in this class's documented gaps
/// versus `DropCapText`.
class DocxDropCapRenderWidget extends MultiChildRenderObjectWidget {
  DocxDropCapRenderWidget({
    super.key,
    required this.capLetter,
    required this.capStyle,
    required this.text,
    required this.dropCapLines,
    this.dropCapPadding = EdgeInsets.zero,
    this.textAlign = TextAlign.start,
  }) : super(children: [
          DocxParagraphRenderWidget(text: TextSpan(text: capLetter, style: capStyle)),
          DocxParagraphRenderWidget(
              text: _stripWidgetSpans(text), textAlign: textAlign),
          DocxParagraphRenderWidget(
              text: _stripWidgetSpans(text), textAlign: textAlign),
        ]);

  final String capLetter;
  final TextStyle capStyle;
  final TextSpan text;
  final int dropCapLines;
  final EdgeInsets dropCapPadding;
  final TextAlign textAlign;

  @override
  RenderDocxDropCap createRenderObject(BuildContext context) {
    return RenderDocxDropCap(
      text: _stripWidgetSpans(text),
      dropCapLines: dropCapLines,
      dropCapPadding: dropCapPadding,
      textDirection: Directionality.of(context),
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderDocxDropCap renderObject) {
    renderObject
      ..text = _stripWidgetSpans(text)
      ..dropCapLines = dropCapLines
      ..dropCapPadding = dropCapPadding
      ..textDirection = Directionality.of(context);
  }
}

TextSpan _stripWidgetSpans(TextSpan span) {
  List<InlineSpan>? strip(List<InlineSpan>? children) {
    if (children == null) return null;
    return [
      for (final child in children)
        if (child is TextSpan)
          TextSpan(
            text: child.text,
            style: child.style,
            recognizer: child.recognizer,
            children: strip(child.children),
          ),
      // Any other InlineSpan (WidgetSpan included) is dropped.
    ];
  }

  return TextSpan(
    text: span.text,
    style: span.style,
    recognizer: span.recognizer,
    children: strip(span.children),
  );
}
