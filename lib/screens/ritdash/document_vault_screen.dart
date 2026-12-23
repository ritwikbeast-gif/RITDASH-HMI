import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/mock_provider.dart';
import '../../ritdash/internal_apps.dart';
import '../../ritdash/local_files.dart';
import '../../ritdash/platform_files.dart';
import '../../state/riding_lockout.dart';
import '../../state/theme_state.dart';
import '../../theme/dash_theme.dart';
import '../../theme/typography.dart';

/// Local Document Vault. Files stay in RITDASH's app documents folder; no
/// cloud, no indexing service and no phone-side code is part of this app.
class DocumentVaultScreen extends ConsumerStatefulWidget {
  const DocumentVaultScreen({super.key});

  @override
  ConsumerState<DocumentVaultScreen> createState() =>
      _DocumentVaultScreenState();
}

class _DocumentVaultScreenState extends ConsumerState<DocumentVaultScreen> {
  String _search = '';
  bool _selection = false;
  final Set<String> _selected = <String>{};

  bool get _lockedInteractions =>
      ref.read(ridingLockoutProvider) || ref.read(vehicleProvider).speed > 0;

  Future<void> _add() async {
    if (_lockedInteractions) return;
    final result = await FilePicker.pickFiles(
      allowMultiple: true,
      type: FileType.any,
    );
    final paths =
        result?.files.map((f) => f.path).whereType<String>().toList() ??
        const <String>[];
    if (paths.isEmpty) return;
    await ref.read(vaultProvider.notifier).importFiles(paths);
  }

  Future<void> _importInbox() async {
    if (_lockedInteractions) return;
    final paths = await ref.read(companionInboxProvider)();
    final documents = paths
        .where((p) => kSupportedDocumentExtensions.contains(_extension(p)))
        .toList();
    if (documents.isEmpty) return;
    await ref.read(vaultProvider.notifier).importFiles(documents);
  }

  static String _extension(String path) {
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i).toLowerCase();
  }

  static const _images = {'.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif'};

  /// A picture opens in the app, where it can be zoomed and closed; anything
  /// else goes to Android's own viewer.
  Future<void> _openDocument(BuildContext context, VaultDocument d) async {
    if (_images.contains(_extension(d.path))) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0xE6000000),
        builder: (_) => _ImageViewer(path: d.path, name: d.name),
      );
      return;
    }
    final ok = await openLocalFile(d.path);
    if (!ok && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('No app is available to open this file.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(uiThemeProvider);
    final vault = ref.watch(vaultProvider);
    final docs = vault.documents
        .where((d) => d.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();

    return Positioned.fill(
      key: const ValueKey('document-vault-screen'),
      child: ColoredBox(
        color: theme.ink,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                theme: theme,
                used: vault.usedBytes,
                count: vault.documents.length,
                onClose: () =>
                    ref.read(ritInternalAppProvider.notifier).close(),
              ),
              if (vault.notice.isNotEmpty)
                _Banner(
                  text: vault.notice,
                  color: theme.eco,
                  onDone: () => ref.read(vaultProvider.notifier).clearNotice(),
                ),
              if (vault.error.isNotEmpty)
                _Banner(
                  text: vault.error,
                  color: theme.warning,
                  onDone: () => ref.read(vaultProvider.notifier).clearNotice(),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        enabled: !_lockedInteractions,
                        onChanged: (v) => setState(() => _search = v),
                        style: DashText.value(22, color: theme.bone),
                        decoration: InputDecoration(
                          hintText: 'Search documents',
                          hintStyle: DashText.caption(20, color: theme.ash),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: theme.ash,
                          ),
                          filled: true,
                          fillColor: theme.inkLift,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: theme.slate),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      key: const ValueKey('vault-add'),
                      onPressed: _lockedInteractions ? null : _add,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add file'),
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.normal,
                        foregroundColor: theme.ink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _lockedInteractions ? null : _importInbox,
                      icon: const Icon(Icons.inbox_rounded),
                      label: const Text('Local inbox'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: [
                    Text(
                      'My documents (${docs.length})',
                      style: DashText.title(24, color: theme.bone),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _lockedInteractions
                          ? null
                          : () => setState(() {
                              _selection = !_selection;
                              _selected.clear();
                            }),
                      child: Text(
                        _selection ? 'Done' : 'Select',
                        style: DashText.caption(20, color: theme.normal),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: docs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(30),
                          child: Text(
                            'No documents yet. Add PDFs, images or text files from this device.',
                            style: DashText.caption(22, color: theme.ash),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.82,
                            ),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final d = docs[index];
                          return _DocumentCard(
                            theme: theme,
                            document: d,
                            selected: _selected.contains(d.id),
                            selection: _selection,
                            locked: _lockedInteractions,
                            onSelect: () => setState(() {
                              if (_selected.contains(d.id)) {
                                _selected.remove(d.id);
                              } else {
                                _selected.add(d.id);
                              }
                            }),
                            onOpen: () => _openDocument(context, d),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                decoration: BoxDecoration(
                  color: theme.inkLift,
                  border: Border(top: BorderSide(color: theme.slate)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Stored locally · ${formatBytes(vault.usedBytes)} · verify before adding',
                        style: DashText.caption(18, color: theme.ash),
                      ),
                    ),
                    if (_selection)
                      FilledButton.icon(
                        key: const ValueKey('vault-delete'),
                        onPressed: _selected.isEmpty || _lockedInteractions
                            ? null
                            : () => _confirmDelete(context),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: Text('Delete ${_selected.length}'),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.critical,
                          foregroundColor: theme.ink,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    final theme = ref.read(uiThemeProvider);
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.inkLift,
        title: Text(
          'Delete selected documents?',
          style: DashText.title(24, color: theme.bone),
        ),
        content: Text(
          'This permanently removes ${_selected.length} document${_selected.length == 1 ? '' : 's'} from the Document Vault. Music files are not affected.',
          style: DashText.caption(20, color: theme.ash),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Delete', style: TextStyle(color: theme.critical)),
          ),
        ],
      ),
    ).then((ok) async {
      if (ok != true) return;
      await ref.read(vaultProvider.notifier).deleteDocuments(_selected);
      if (mounted) {
        setState(() {
          _selected.clear();
          _selection = false;
        });
      }
    });
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.theme,
    required this.used,
    required this.count,
    required this.onClose,
  });
  final DashTheme theme;
  final int used;
  final int count;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(28, 18, 20, 12),
    decoration: BoxDecoration(
      color: theme.inkLift,
      border: Border(bottom: BorderSide(color: theme.slate)),
    ),
    child: Row(
      children: [
        Image.asset('assets/logo/ritdash_logo.png', width: 44, height: 44),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Document Vault',
                key: const ValueKey('vault-title'),
                style: DashText.title(32, color: theme.bone),
              ),
              Text(
                '$count files · ${formatBytes(used)} stored locally',
                style: DashText.caption(20, color: theme.ash),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: theme.normal.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.normal),
          ),
          child: Text(
            'OFFLINE',
            style: DashText.caption(18, color: theme.normal),
          ),
        ),
        const SizedBox(width: 12),
        IconButton(
          key: const ValueKey('vault-close'),
          icon: Icon(Icons.close_rounded, color: theme.bone),
          onPressed: onClose,
        ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.color,
    required this.onDone,
  });
  final String text;
  final Color color;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onDone,
    child: Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: DashText.caption(20, color: color)),
    ),
  );
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.theme,
    required this.document,
    required this.selected,
    required this.selection,
    required this.locked,
    required this.onSelect,
    required this.onOpen,
  });
  final DashTheme theme;
  final VaultDocument document;
  final bool selected;
  final bool selection;
  final bool locked;
  final VoidCallback onSelect;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: ValueKey('vault-doc-${document.id}'),
    onTap: locked
        ? null
        : selection
        ? onSelect
        : onOpen,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.inkLift,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: selected ? theme.normal : theme.slate,
          width: selected ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.slate.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(16),
              ),
              child: document.isImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.file(
                        File(document.path),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _docIcon(theme),
                      ),
                    )
                  : _docIcon(theme),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            document.name,
            style: DashText.value(20, color: theme.bone),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                document.extension.replaceFirst('.', '').toUpperCase(),
                style: DashText.caption(18, color: theme.normal),
              ),
              const Spacer(),
              if (selection)
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? theme.normal : theme.ash,
                  size: 22,
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _docIcon(DashTheme theme) => Center(
    child: Icon(
      document.isImage ? Icons.image_rounded : Icons.description_rounded,
      size: 52,
      color: theme.ash,
    ),
  );
}

/// A picture from the vault, full screen, with pinch or button zoom and a
/// way out that is always there.
class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.path, required this.name});
  final String path;
  final String name;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  final _controller = TransformationController();
  static const _min = 0.5, _max = 6.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoom(double by) {
    final now = _controller.value.getMaxScaleOnAxis();
    final next = (now * by).clamp(_min, _max);
    _controller.value = Matrix4.diagonal3Values(next, next, 1);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: const Color(0xFF0B0612),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFFF5FC8), width: 2),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashText.value(20, color: const Color(0xFFF8F1FF)),
                  ),
                ),
                _ZoomKey(
                  id: 'image-zoom-out',
                  icon: Icons.remove_rounded,
                  onTap: () => _zoom(1 / 1.4),
                ),
                _ZoomKey(
                  id: 'image-zoom-in',
                  icon: Icons.add_rounded,
                  onTap: () => _zoom(1.4),
                ),
                _ZoomKey(
                  id: 'image-viewer-exit',
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRect(
              child: InteractiveViewer(
                transformationController: _controller,
                minScale: _min,
                maxScale: _max,
                child: Center(
                  child: Image.file(
                    File(widget.path),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Text(
                      'This picture cannot be shown.',
                      style: DashText.value(20, color: const Color(0xFFF8F1FF)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _ZoomKey extends StatelessWidget {
  const _ZoomKey({required this.id, required this.icon, required this.onTap});
  final String id;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: ValueKey(id),
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      width: 56,
      height: 48,
      margin: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1A3E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x66FF5FC8)),
      ),
      child: Icon(icon, color: const Color(0xFFF8F1FF), size: 26),
    ),
  );
}
