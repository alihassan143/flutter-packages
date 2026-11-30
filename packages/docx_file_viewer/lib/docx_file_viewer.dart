/// docx_viewer - Native Flutter DOCX Viewer
///
/// Render Word documents with native Flutter widgets:
/// ```dart
/// import 'package:docx_file_viewer/docx_viewer.dart';
///
/// DocxView(
///   file: myDocxFile,
///   config: DocxViewConfig(enableSearch: true),
/// )
/// ```
library;

export 'src/docx_view.dart';
export 'src/docx_view_config.dart';
export 'src/editing/docx_edit_command_stack.dart';
export 'src/editing/docx_edit_ops.dart';
export 'src/editing/docx_hit_tester.dart';
export 'src/editing/docx_paragraph_text.dart';
export 'src/editing/docx_text_position.dart';
export 'src/rendering/docx_drop_cap_render_widget.dart';
export 'src/rendering/docx_float_layout_render_widget.dart';
export 'src/rendering/docx_list_item_render_widget.dart';
export 'src/rendering/docx_paragraph_render_widget.dart';
export 'src/rendering/docx_table_render_widget.dart';
export 'src/rendering/render_docx_drop_cap.dart';
export 'src/rendering/render_docx_float_layout.dart';
export 'src/rendering/render_docx_list_item.dart';
export 'src/rendering/render_docx_paragraph.dart';
export 'src/rendering/render_docx_table.dart';
export 'src/search/docx_search_controller.dart';
export 'src/theme/docx_view_theme.dart';
export 'src/utils/block_index_counter.dart';
export 'src/utils/docx_units.dart';
export 'src/widgets/docx_node_bound.dart';
