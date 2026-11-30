import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [RenderBox] that lays out and paints paragraph text — including embedded
/// [WidgetSpan] children (inline images/shapes/math, the first-line-indent
/// spacer) — directly through a [TextPainter], the same primitive
/// [RenderParagraph] uses internally, but under our own control with one API
/// regardless of whether the viewer's selection mode is on or off.
///
/// This is the foundation an editor needs: a single render object that can
/// answer "what text position is under this point" ([getPositionForOffset])
/// and "where should the caret draw for this position" ([getCaretRect]),
/// instead of the viewer's two different text widgets (`RichText`/
/// `SelectableText.rich`, backed by `RenderParagraph`/`RenderEditable`
/// respectively) with two incompatible APIs for the same question.
///
/// Inline-widget layout reuses [RenderInlineChildrenContainerDefaults] — the
/// same mixin [RenderParagraph] itself uses for this — so there's no need to
/// reimplement placeholder-dimension bookkeeping from scratch; see
/// [DocxParagraphRenderWidget], which extracts each [WidgetSpan]'s child via
/// [WidgetSpan.extractFromInlineSpan] (also what [RichText] uses) and passes
/// them down as this render object's children.
///
/// Known gap: an interactive span (a link, a footnote reference) isn't
/// exposed as its own distinguishable semantics node the way
/// [RenderParagraph.assembleSemanticsNode] does per-span — the whole
/// paragraph reads as one block of text. Worth revisiting once an editor
/// needs per-span semantics (e.g. announcing "link" for a hyperlink run).
///
/// Also used (with no children) as [RenderDocxListItem]'s marker/content
/// columns — see that class.
class RenderDocxParagraph extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, TextParentData>,
        RenderInlineChildrenContainerDefaults {
  RenderDocxParagraph({
    required InlineSpan text,
    TextAlign textAlign = TextAlign.start,
    required TextDirection textDirection,
    List<RenderBox>? children,
  }) : _textPainter = TextPainter(
          text: text,
          textAlign: textAlign,
          textDirection: textDirection,
        ) {
    addAll(children);
  }

  final TextPainter _textPainter;

  @override
  void dispose() {
    if (_selectable != null) {
      _registrar?.remove(_selectable!);
      _selectable!.dispose();
      _selectable = null;
    }
    _textPainter.dispose();
    super.dispose();
  }

  /// The [SelectionRegistrar] this paragraph is, or will be, registered to.
  ///
  /// Set from [DocxParagraphRenderWidget] via `SelectionContainer.maybeOf` -
  /// non-null exactly when an ancestor [SelectionArea] exists, the same way
  /// [RichText]/[Text] pick it up. Creates a single [_DocxParagraphSelectable]
  /// covering this whole paragraph's text (see that class's doc comment for
  /// why this is one fragment rather than splitting on each [WidgetSpan] the
  /// way [RenderParagraph] does).
  SelectionRegistrar? get registrar => _registrar;
  SelectionRegistrar? _registrar;
  set registrar(SelectionRegistrar? value) {
    if (value == _registrar) return;
    if (_selectable != null) {
      _registrar?.remove(_selectable!);
      _selectable!.dispose();
      _selectable = null;
    }
    _registrar = value;
    if (_registrar != null) {
      _selectable = _DocxParagraphSelectable(this);
      _registrar!.add(_selectable!);
    }
    markNeedsCompositingBitsUpdate();
  }

  _DocxParagraphSelectable? _selectable;

  /// The color the selection highlight is painted with. Set from
  /// `DefaultSelectionStyle.of(context)` by [DocxParagraphRenderWidget], the
  /// same ambient style [RichText]'s own selection painting reads.
  Color? _selectionColor;
  Color? get selectionColor => _selectionColor;
  set selectionColor(Color? value) {
    if (_selectionColor == value) return;
    _selectionColor = value;
    markNeedsPaint();
  }

  // A LeaderLayer for the selection handles is only pushed while a selection
  // fragment exists, so compositing is only needed then - same condition
  // RenderParagraph uses for its own _lastSelectableFragments.
  @override
  bool get alwaysNeedsCompositing => _selectable != null;

  InlineSpan get text => _textPainter.text!;
  set text(InlineSpan value) {
    if (_textPainter.text == value) return;
    _textPainter.text = value;
    markNeedsLayout();
    // Offsets a selection fragment is holding may no longer be valid against
    // the new text; RenderParagraph handles this by disposing and recreating
    // its fragments on a text change, this just clears the one fragment.
    _selectable?.resetForTextChange();
  }

  TextAlign get textAlign => _textPainter.textAlign;
  set textAlign(TextAlign value) {
    if (_textPainter.textAlign == value) return;
    _textPainter.textAlign = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textPainter.textDirection!;
  set textDirection(TextDirection value) {
    if (_textPainter.textDirection == value) return;
    _textPainter.textDirection = value;
    markNeedsLayout();
  }

  /// Lays out every inline-widget child with `layoutChild`/`getBaseline`,
  /// feeds the result to the [TextPainter] as placeholder dimensions (one per
  /// [WidgetSpan], in document order — the contract
  /// [RenderInlineChildrenContainerDefaults.layoutInlineChildren] and
  /// [TextPainter.setPlaceholderDimensions] share), then lays out the text
  /// itself. Every call site that triggers a [TextPainter] layout goes
  /// through this so a paragraph with [WidgetSpan] children never lays out
  /// text with a stale/empty placeholder list, which [TextPainter.layout]
  /// treats as a mismatch (asserts) once any child render object exists.
  void _setPlaceholdersAndLayoutText(
    double minWidth,
    double maxWidth,
    ChildLayouter layoutChild,
    ChildBaselineGetter getBaseline,
  ) {
    _textPainter.setPlaceholderDimensions(
      layoutInlineChildren(maxWidth, layoutChild, getBaseline),
    );
    _textPainter.layout(minWidth: minWidth, maxWidth: maxWidth);
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    _setPlaceholdersAndLayoutText(
      0,
      double.infinity,
      (child, constraints) =>
          Size(child.getMinIntrinsicWidth(double.infinity), 0.0),
      ChildLayoutHelper.getDryBaseline,
    );
    return _textPainter.minIntrinsicWidth;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    _setPlaceholdersAndLayoutText(
      0,
      double.infinity,
      (child, constraints) =>
          Size(child.getMaxIntrinsicWidth(double.infinity), 0.0),
      ChildLayoutHelper.getDryBaseline,
    );
    return _textPainter.maxIntrinsicWidth;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    _setPlaceholdersAndLayoutText(
      0,
      width,
      ChildLayoutHelper.dryLayoutChild,
      ChildLayoutHelper.getDryBaseline,
    );
    return _textPainter.height;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    _setPlaceholdersAndLayoutText(
      0,
      width,
      ChildLayoutHelper.dryLayoutChild,
      ChildLayoutHelper.getDryBaseline,
    );
    return _textPainter.height;
  }

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) {
    _setPlaceholdersAndLayoutText(
      0,
      constraints.maxWidth,
      ChildLayoutHelper.dryLayoutChild,
      ChildLayoutHelper.getDryBaseline,
    );
    return _textPainter.computeDistanceToActualBaseline(baseline);
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    _setPlaceholdersAndLayoutText(
      constraints.minWidth,
      constraints.maxWidth,
      ChildLayoutHelper.layoutChild,
      ChildLayoutHelper.getBaseline,
    );
    positionInlineChildren(_textPainter.inlinePlaceholderBoxes!);
    size = constraints.constrain(_textPainter.size);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    defaultApplyPaintTransform(child, transform);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // RichText/RenderParagraph clip overflow by default; this painter
    // doesn't unless we tell it to, so a parent constraining us below the
    // laid-out text's size (e.g. a narrow column) would otherwise bleed
    // into whatever's drawn next to it.
    if (_textPainter.size.width > size.width ||
        _textPainter.size.height > size.height) {
      context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        (context, offset) {
          _selectable?.paintSelection(context, offset);
          _textPainter.paint(context.canvas, offset);
          paintInlineChildren(context, offset);
        },
      );
    } else {
      _selectable?.paintSelection(context, offset);
      _textPainter.paint(context.canvas, offset);
      paintInlineChildren(context, offset);
    }
    // Handles are pushed as LeaderLayers outside any clip - same as
    // RenderParagraph, since a handle is meant to be draggable past the
    // paragraph's own bounds.
    _selectable?.paintHandles(context, offset);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return hitTestInlineChildren(result, position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    // hitTestSelf claims every pointer hit on this box, so a span's own
    // recognizer (link taps, footnote-reference taps) only fires if we
    // dispatch to it ourselves - RenderParagraph does this internally,
    // we're not going through it anymore.
    if (event is! PointerDownEvent) return;
    final position = _textPainter.getPositionForOffset(entry.localPosition);
    final span = _textPainter.text?.getSpanForPosition(position);
    if (span is TextSpan) span.recognizer?.addPointer(event);
  }

  // RenderParagraph reports its text to accessibility services; this leaf
  // didn't, so a screen reader skipped every paragraph rendered through it.
  // This restores the paragraph-level label.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..textDirection = textDirection
      ..label = plainText;
  }

  /// Resolves a point in this render object's own coordinate space to a text
  /// position — the primitive hit-testing (tap-to-caret, tap-to-selection)
  /// needs, without going through `RenderParagraph`/`RenderEditable`-specific
  /// APIs that disagree on local-vs-global offsets.
  TextPosition getPositionForOffset(Offset localPosition) {
    return _textPainter.getPositionForOffset(localPosition);
  }

  /// Where to draw a caret for [position], in this render object's own
  /// coordinate space.
  Rect getCaretRect(TextPosition position, {double caretWidth = 1.0}) {
    final offset = _textPainter.getOffsetForCaret(
      position,
      Rect.fromLTWH(0, 0, caretWidth, 0),
    );
    final caretHeight = _textPainter.getFullHeightForCaret(position, Rect.zero);
    return Rect.fromLTWH(offset.dx, offset.dy, caretWidth, caretHeight);
  }

  /// Selection-highlight boxes for [selection], in this render object's own
  /// coordinate space — the same primitive [RenderEditable] uses internally
  /// for its selection painting, so a future caret/selection layer built on
  /// this render object gets identical geometry without needing that class.
  List<TextBox> getBoxesForSelection(TextSelection selection) {
    return _textPainter.getBoxesForSelection(selection);
  }

  /// The plain text content of this paragraph, for callers (hit-testing,
  /// tests) that need it without reaching into [text]'s span tree.
  String get plainText => _textPainter.text?.toPlainText() ?? '';

  /// The word at [position], for [_DocxParagraphSelectable]'s
  /// double-tap/long-press-to-select-word handling.
  TextRange getWordBoundary(TextPosition position) =>
      _textPainter.getWordBoundary(position);
}

// U+FFFC OBJECT REPLACEMENT CHARACTER - what `InlineSpan.toPlainText`
// substitutes for each WidgetSpan (see `plainText`'s doc comment above and
// [TextPainter.getPositionForOffset], which counts it as one character in
// the same offset space `_DocxParagraphSelectable` selects over).
const String _kObjectReplacementCharacter = '￼';

/// A single [Selectable] fragment covering an entire [RenderDocxParagraph]'s
/// text - the render-object equivalent of what `SelectableText.rich`
/// (backed by `RenderEditable`) already gave the old composition path.
///
/// [RenderParagraph] instead splits itself into one fragment per run between
/// [WidgetSpan]s, so a selection can't continue across inline content it
/// doesn't own. This paragraph doesn't do that split: it's simpler, and the
/// cost is that dragging a selection edge across an inline image/shape/math
/// WidgetSpan includes that WidgetSpan's placeholder character in the
/// resulting [TextSelection] range. [getSelectedContent] strips that
/// character back out so copied text doesn't contain it; the selection
/// highlight itself (via [RenderDocxParagraph.getBoxesForSelection]) still
/// draws correctly across it either way, since `TextPainter` already
/// handles that.
///
/// This is also, by construction, the *only* [Selectable] registered with
/// whatever [SelectionRegistrar] it's given: [ParagraphBuilder] and
/// [ListBuilder] each wrap one paragraph/list item's render-object content
/// in its own [SelectionArea] (see those files), rather than sharing one
/// [SelectionArea] across a whole document. That keeps this class simple -
/// no need to hand selection off to a sibling fragment - at the cost of the
/// documented gap: dragging a selection from one paragraph into the next
/// doesn't work, the same as today's per-widget `SelectableText.rich`
/// already couldn't do without an enclosing `SelectionArea` either. A
/// document-wide `SelectionArea` sharing fragments across paragraphs is a
/// reasonable follow-up once cross-paragraph drag-select is actually asked
/// for.
///
/// Known gap: only pointer-driven selection is implemented (drag,
/// double-tap/long-press word-select, select-all, clear). Keyboard-driven
/// extension ([GranularlyExtendSelectionEvent], shift+arrow;
/// [DirectionallyExtendSelectionEvent]) is a no-op - rare for a read-only
/// document viewer, and not something `SelectableText.rich`'s
/// `RenderEditable` exposed here either without a focused `EditableText`.
class _DocxParagraphSelectable with Selectable, ChangeNotifier {
  _DocxParagraphSelectable(this.paragraph) {
    _geometry = _computeGeometry();
  }

  final RenderDocxParagraph paragraph;

  TextPosition? _start;
  TextPosition? _end;
  LayerLink? _startHandleLayerLink;
  LayerLink? _endHandleLayerLink;

  String get _fullText => paragraph.plainText;

  @override
  SelectionGeometry get value => _geometry;
  late SelectionGeometry _geometry;

  void resetForTextChange() {
    if (_start == null && _end == null) return;
    _start = null;
    _end = null;
    _updateGeometry();
  }

  void _updateGeometry() {
    final newGeometry = _computeGeometry();
    if (newGeometry == _geometry) return;
    _geometry = newGeometry;
    notifyListeners();
  }

  SelectionGeometry _computeGeometry() {
    final start = _start;
    final end = _end;
    if (start == null || end == null) {
      return const SelectionGeometry(status: SelectionStatus.none, hasContent: true);
    }
    final isReversed = start.offset > end.offset;
    final selection = TextSelection(baseOffset: start.offset, extentOffset: end.offset);
    final selectionRects = [
      for (final box in paragraph.getBoxesForSelection(selection)) box.toRect(),
    ];
    final collapsed = start.offset == end.offset;
    final (startType, endType) = switch ((collapsed, isReversed)) {
      (true, _) => (TextSelectionHandleType.collapsed, TextSelectionHandleType.collapsed),
      (false, true) => (TextSelectionHandleType.right, TextSelectionHandleType.left),
      (false, false) => (TextSelectionHandleType.left, TextSelectionHandleType.right),
    };
    return SelectionGeometry(
      startSelectionPoint: _selectionPointFor(start, startType),
      endSelectionPoint: collapsed
          ? _selectionPointFor(start, endType)
          : _selectionPointFor(end, endType),
      selectionRects: selectionRects,
      status: collapsed ? SelectionStatus.collapsed : SelectionStatus.uncollapsed,
      hasContent: true,
    );
  }

  SelectionPoint _selectionPointFor(TextPosition position, TextSelectionHandleType handleType) {
    final caretRect = paragraph.getCaretRect(position);
    return SelectionPoint(
      localPosition: caretRect.bottomLeft,
      lineHeight: caretRect.height,
      handleType: handleType,
    );
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    final existingStart = _start;
    final existingEnd = _end;
    final SelectionResult result;
    switch (event.type) {
      case SelectionEventType.startEdgeUpdate:
      case SelectionEventType.endEdgeUpdate:
        final edgeUpdate = event as SelectionEdgeUpdateEvent;
        final isEnd = edgeUpdate.type == SelectionEventType.endEdgeUpdate;
        result = edgeUpdate.granularity == TextGranularity.word
            ? _updateSelectionEdgeByWord(edgeUpdate.globalPosition, isEnd: isEnd)
            : _updateSelectionEdge(edgeUpdate.globalPosition, isEnd: isEnd);
      case SelectionEventType.clear:
        _start = null;
        _end = null;
        result = SelectionResult.none;
      case SelectionEventType.selectAll:
        _start = const TextPosition(offset: 0);
        _end = TextPosition(offset: _fullText.length, affinity: TextAffinity.upstream);
        result = SelectionResult.none;
      case SelectionEventType.selectWord:
        result = _handleSelectWord((event as SelectWordSelectionEvent).globalPosition);
      case SelectionEventType.selectParagraph:
        // This fragment already covers the whole paragraph - selecting "the
        // paragraph at this point" is the same as selecting everything in it.
        _start = const TextPosition(offset: 0);
        _end = TextPosition(offset: _fullText.length, affinity: TextAffinity.upstream);
        result = SelectionResult.end;
      case SelectionEventType.granularlyExtendSelection:
      case SelectionEventType.directionallyExtendSelection:
        // Not implemented - see class doc comment.
        result = SelectionResult.end;
    }
    if (existingStart != _start || existingEnd != _end) {
      paragraph.markNeedsPaint();
      _updateGeometry();
    }
    return result;
  }

  SelectionResult _updateSelectionEdge(Offset globalPosition, {required bool isEnd}) {
    final localPosition = _toLocal(globalPosition);
    final rect = Offset.zero & paragraph.size;
    final adjusted =
        SelectionUtils.adjustDragOffset(rect, localPosition, direction: paragraph.textDirection);
    _setEdge(paragraph.getPositionForOffset(adjusted), isEnd: isEnd);
    return SelectionUtils.getResultBasedOnRect(rect, localPosition);
  }

  SelectionResult _updateSelectionEdgeByWord(Offset globalPosition, {required bool isEnd}) {
    final localPosition = _toLocal(globalPosition);
    final rect = Offset.zero & paragraph.size;
    final adjusted =
        SelectionUtils.adjustDragOffset(rect, localPosition, direction: paragraph.textDirection);
    final position = paragraph.getPositionForOffset(adjusted);
    final word = paragraph.getWordBoundary(position);
    // Snap to whichever edge of the word is closer to the drag point, so the
    // selection grows/shrinks by whole words as the edge is dragged.
    final target = position.offset - word.start <= word.end - position.offset
        ? TextPosition(offset: word.start)
        : TextPosition(offset: word.end, affinity: TextAffinity.upstream);
    _setEdge(target, isEnd: isEnd);
    return SelectionUtils.getResultBasedOnRect(rect, localPosition);
  }

  SelectionResult _handleSelectWord(Offset globalPosition) {
    final position = paragraph.getPositionForOffset(paragraph.globalToLocal(globalPosition));
    final word = paragraph.getWordBoundary(position);
    _start = TextPosition(offset: word.start);
    _end = TextPosition(offset: word.end, affinity: TextAffinity.upstream);
    return SelectionResult.end;
  }

  void _setEdge(TextPosition position, {required bool isEnd}) {
    if (isEnd) {
      _end = position;
    } else {
      _start = position;
    }
  }

  Offset _toLocal(Offset globalPosition) {
    final transform = paragraph.getTransformTo(null)..invert();
    return MatrixUtils.transformPoint(transform, globalPosition);
  }

  @override
  SelectedContent? getSelectedContent() {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return null;
    final s = math.min(start.offset, end.offset);
    final e = math.max(start.offset, end.offset);
    final text = _fullText.substring(s, e).replaceAll(_kObjectReplacementCharacter, '');
    return SelectedContent(plainText: text);
  }

  @override
  SelectedContentRange? getSelection() {
    final start = _start;
    final end = _end;
    if (start == null || end == null) return null;
    return SelectedContentRange(startOffset: start.offset, endOffset: end.offset);
  }

  @override
  int get contentLength => _fullText.length;

  @override
  Size get size => paragraph.size;

  @override
  List<Rect> get boundingBoxes => [Offset.zero & paragraph.size];

  @override
  Matrix4 getTransformTo(RenderObject? ancestor) => paragraph.getTransformTo(ancestor);

  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) {
    if (!paragraph.attached) return;
    if (_startHandleLayerLink != startHandle) {
      _startHandleLayerLink = startHandle;
      paragraph.markNeedsPaint();
    }
    if (_endHandleLayerLink != endHandle) {
      _endHandleLayerLink = endHandle;
      paragraph.markNeedsPaint();
    }
  }

  void paintSelection(PaintingContext context, Offset offset) {
    final start = _start;
    final end = _end;
    final color = paragraph.selectionColor;
    if (start == null || end == null || color == null) return;
    final selection = TextSelection(baseOffset: start.offset, extentOffset: end.offset);
    final paint = Paint()..color = color;
    for (final box in paragraph.getBoxesForSelection(selection)) {
      context.canvas.drawRect(box.toRect().shift(offset), paint);
    }
  }

  void paintHandles(PaintingContext context, Offset offset) {
    if (_start == null || _end == null) return;
    final startPoint = value.startSelectionPoint;
    if (_startHandleLayerLink != null && startPoint != null) {
      context.pushLayer(
        LeaderLayer(link: _startHandleLayerLink!, offset: offset + startPoint.localPosition),
        (context, offset) {},
        Offset.zero,
      );
    }
    final endPoint = value.endSelectionPoint;
    if (_endHandleLayerLink != null && endPoint != null) {
      context.pushLayer(
        LeaderLayer(link: _endHandleLayerLink!, offset: offset + endPoint.localPosition),
        (context, offset) {},
        Offset.zero,
      );
    }
  }

  @override
  void dispose() {
    _startHandleLayerLink = null;
    _endHandleLayerLink = null;
    super.dispose();
  }
}
