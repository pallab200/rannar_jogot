import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../models/video_override.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';
import 'category_editor_screen.dart';

/// All categories in order. Drag to reorder, switch to show or hide, tap to
/// edit, + to add.
class CategoryListScreen extends StatefulWidget {
  const CategoryListScreen({super.key});

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  late final AdminRepository _repo;
  late final Stream<List<CategoryModel>> _categories;
  late final Stream<List<VideoOverride>> _videos;

  /// Shown while a reorder is being written, so the list doesn't jump back.
  List<CategoryModel>? _pendingOrder;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AdminRepository>();
    _categories = _repo.watchAllCategories();
    _videos = _repo.watchVideoOverrides();
  }

  Future<void> _import() async {
    setState(() => _importing = true);
    var added = 0;
    final ok = await runAdminAction(context, () async {
      added = await _repo.importBuiltInCategories();
    });
    if (!mounted) return;
    setState(() => _importing = false);
    if (ok) showAdminSnack(context, 'Imported $added built-in categories');
  }

  Future<void> _reorder(
    List<CategoryModel> current,
    int oldIndex,
    int newIndex,
  ) async {
    final next = List<CategoryModel>.from(current);
    if (newIndex > oldIndex) newIndex -= 1;
    next.insert(newIndex, next.removeAt(oldIndex));
    setState(() => _pendingOrder = next);
    await runAdminAction(context, () => _repo.reorderCategories(next));
    if (mounted) setState(() => _pendingOrder = null);
  }

  void _openEditor({CategoryModel? category, required int nextOrder}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Provider<AdminRepository>.value(
          value: _repo,
          child: CategoryEditorScreen(category: category, newOrder: nextOrder),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CategoryModel>>(
      stream: _categories,
      builder: (context, categorySnap) {
        if (categorySnap.hasError) {
          return _Message(describeAdminError(categorySnap.error!));
        }
        if (!categorySnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final categories = _pendingOrder ?? categorySnap.data!;
        final nextOrder = categories.isEmpty
            ? 0
            : categories.map((c) => c.order).reduce((a, b) => a > b ? a : b) +
                  10;

        return Scaffold(
          floatingActionButton: FloatingActionButton(
            tooltip: 'Add category',
            onPressed: () => _openEditor(nextOrder: nextOrder),
            child: const Icon(Icons.add_rounded),
          ),
          body: categories.isEmpty
              ? _EmptyCategories(busy: _importing, onImport: _import)
              : StreamBuilder<List<VideoOverride>>(
                  stream: _videos,
                  builder: (context, videoSnap) {
                    final counts = <String, int>{};
                    for (final video in videoSnap.data ?? const <VideoOverride>[]) {
                      counts[video.categoryId] =
                          (counts[video.categoryId] ?? 0) + 1;
                    }
                    return ReorderableListView.builder(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: categories.length,
                      onReorder: (oldIndex, newIndex) =>
                          _reorder(categories, oldIndex, newIndex),
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        return _CategoryTile(
                          key: ValueKey(category.id),
                          category: category,
                          overrideCount: counts[category.id] ?? 0,
                          onTap: () => _openEditor(
                            category: category,
                            nextOrder: nextOrder,
                          ),
                          onActiveChanged: (active) => runAdminAction(
                            context,
                            () => _repo.setCategoryActive(category.id, active),
                          ),
                        );
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    super.key,
    required this.category,
    required this.overrideCount,
    required this.onTap,
    required this.onActiveChanged,
  });

  final CategoryModel category;
  final int overrideCount;
  final VoidCallback onTap;
  final ValueChanged<bool> onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: category.active ? 1 : 0.5,
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: category.gradientColors.first,
          child: Text(category.icon, style: const TextStyle(fontSize: 20)),
        ),
        title: Text('${category.nameBn} · ${category.nameEn}'),
        subtitle: Text(
          '${category.id} · $overrideCount admin '
          '${overrideCount == 1 ? 'video' : 'videos'}'
          '${category.active ? '' : ' · hidden'}',
        ),
        trailing: Switch(value: category.active, onChanged: onActiveChanged),
      ),
    );
  }
}

class _EmptyCategories extends StatelessWidget {
  const _EmptyCategories({required this.busy, required this.onImport});

  final bool busy;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'No categories in Firestore yet. Users still see the built-in '
              'list. Import it to start editing.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : onImport,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Import built-in categories'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
