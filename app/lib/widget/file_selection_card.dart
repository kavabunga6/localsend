import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/util/message_preview.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:path/path.dart' as p;

/// The compact summary is also the entry point to the full, editable selection.
class FileSelectionCard extends StatelessWidget {
  final List<CrossFile> files;
  final VoidCallback onEdit;
  final VoidCallback onAdd;
  final VoidCallback onClear;

  const FileSelectionCard({required this.files, required this.onEdit, required this.onAdd, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final summary = Tooltip(
      message: t.general.edit,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          child: Row(
            children: [
              Expanded(child: FileSelectionSummary(files)),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(tooltip: t.general.add, onPressed: onAdd, icon: const Icon(Icons.add)),
        IconButton(tooltip: t.selectedFilesPage.deleteAll, onPressed: onClear, icon: const Icon(Icons.close)),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Leave room for a readable title and size next to the thumbnail and touch targets.
          if (constraints.maxWidth < 190 + 8 * MediaQuery.textScalerOf(context).scale(12)) {
            return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [summary, actions]);
          }
          return Row(
            children: [
              Expanded(child: summary),
              actions,
            ],
          );
        },
      ),
    );
  }
}

/// One preview for a single file, or a count and total without building a thumbnail strip.
class FileSelectionSummary extends StatelessWidget {
  static final _shortExtension = RegExp(r'^\.[a-zA-Z0-9]{1,6}$');
  final List<CrossFile> files;

  const FileSelectionSummary(this.files);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = files.length == 1 ? files.single : null;
    final message = file?.fileType == FileType.text ? file?.bytes : null;
    final title = file == null
        ? t.sendTab.selection.files(files: files.length)
        : message == null
        ? file.name
        : '"${createMessageLabel(message).replaceAll('\n', ' ')}"';
    final size = files.fold<int>(0, (total, file) => total + file.size).asReadableFileSize;
    // Keep the extension visible even when the file name is ellipsized.
    final ext = file != null && message == null ? p.extension(file.name) : '';
    final showType = _shortExtension.hasMatch(ext);
    return Row(
      children: [
        SizedBox.square(
          dimension: 44,
          child: file != null
              ? SmartFileThumbnail.fromCrossFile(file)
              : DecoratedBox(
                  decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.file_copy_outlined, color: theme.colorScheme.onSecondaryContainer),
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Tooltip(
                message: title,
                excludeFromSemantics: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall,
                  maxLines: file == null ? null : 1,
                  overflow: file == null ? TextOverflow.visible : TextOverflow.ellipsis,
                ),
              ),
              Text(
                showType ? '${ext.substring(1).toUpperCase()} · $size' : size,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
