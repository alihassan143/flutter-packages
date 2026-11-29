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
          DocxParagraphRenderWidget(text: text, textAlign: textAlign),
          DocxParagraphRenderWidget(text: text, textAlign: textAlign),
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
      dropCapLines: dropCapLines,
      dropCapPadding: dropCapPadding,
      textDirection: Directionality.of(context),
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderDocxDropCap renderObject) {
    renderObject
      ..dropCapLines = dropCapLines
      ..dropCapPadding = dropCapPadding
      ..textDirection = Directionality.of(context);
  }
}
