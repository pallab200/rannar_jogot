import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../models/video_override.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';
import '../widgets/video_override_tile.dart';
import 'add_video_screen.dart';
import 'video_editor_screen.dart';

enum _VideoFilter { all, pinned, hidden }

/// Videos the admin added or changed. Swipe right to hide or show, swipe
/// left to delete. With "Pinned" and one category chosen, drag to reorder.
class VideoListScreen extends StatefulWidget {
  const VideoListScreen({super.key});

  @override
  State<VideoListScreen> createState() => _VideoListScreenState();
}

class _VideoListScreenState extends State<VideoListScreen> {
  late final AdminRepository _repo;
  late final Stream<List<VideoOverride>> _videos;
  late final Stream<List<CategoryModel>> _categories;

  _VideoFilter _filter = _VideoFilter.all;
  String? _categoryId;
  String _query = '';
  List<VideoOverride>? _pendingOrder;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AdminRepository>();
    _videos = _repo.watchVideoOverrides();
    _categories = _repo.watchAllCategories();
  }

  bool get _canReorder =>
      _filter == _VideoFilter.pinned && _categoryId != null && _query.isEmpty;

  List<VideoOverride> _apply(List<VideoOverride> videos) {
    final query = _query.trim().toLowerCase();
    final result = videos.where((v) {
      if (_categoryId != null && v.categoryId != _categoryId) return false;
      if (_filter == _VideoFilter.pinned && !v.pinned) return false;
      if (_filter == _VideoFilter.hidden && !v.hidden) return false;
      if (query.isNotEmpty && !v.title.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
    if (_filter == _VideoFilter.pinned) {
      result.sort((a, b) => a.order.compareTo(b.order));
    } else {
      result.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    }
    return result;
  }

  void _push(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            Provider<AdminRepository>.value(value: _repo, child: screen),
      ),
    );
  }

  Future<bool> _confirmDelete(VideoOverride video) async {
    final message = video.isManual
        ? 'Remove this video you added?'
        : 'Remove your changes to this feed video? It goes back to its '
              'automatic category. To keep it out of the app, hide it '
              'instead.';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _reorder(
    List<VideoOverride> current,
    int oldIndex,
    int newIndex,
  ) async {
    final next = List<VideoOverride>.from(current);
    if (newIndex > oldIndex) newIndex -= 1;
    next.insert(newIndex, next.removeAt(oldIndex));
    setState(() => _pendingOrder = next);
    await runAdminAction(context, () => _repo.reorderPinned(next));
    if (mounted) setState(() => _pendingOrder = null);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CategoryModel>>(
      stream: _categories,
      builder: (context, categorySnap) {
        final categories = categorySnap.data ?? const <CategoryModel>[];
        final names = {for (final c in categories) c.id: c.nameBn};
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            tooltip: 'Add video',
            onPressed: () => _push(AddVideoScreen(categories: categories)),
            child: const Icon(Icons.add_rounded),
          ),
          body: Column(
            children: [
              _buildFilters(categories),
              Expanded(
                child: StreamBuilder<List<VideoOverride>>(
                  stream: _videos,
                  builder: (context, videoSnap) {
                    if (videoSnap.hasError) {
                      return Center(
                        child: Text(describeAdminError(videoSnap.error!)),
                      );
                    }
                    if (!videoSnap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final videos = _canReorder && _pendingOrder != null
                        ? _pendingOrder!
                        : _apply(videoSnap.data!);
                    if (videos.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No videos here. Add one with +, or long-press '
                            'a video anywhere in the app to pin, move or '
                            'hide it.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    if (_canReorder) {
                      return ReorderableListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: videos.length,
                        onReorder: (oldIndex, newIndex) =>
                            _reorder(videos, oldIndex, newIndex),
                        itemBuilder: (context, index) {
                          final video = videos[index];
                          return VideoOverrideTile(
                            key: ValueKey(video.id),
                            video: video,
                            categoryName:
                                names[video.categoryId] ?? video.categoryId,
                            onTap: () => _push(
                              VideoEditorScreen(
                                video: video,
                                categories: categories,
                              ),
                            ),
                          );
                        },
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 88),
                      itemCount: videos.length,
                      itemBuilder: (context, index) {
                        final video = videos[index];
                        return _SwipeTile(
                          key: ValueKey(video.id),
                          video: video,
                          onToggleHidden: () => runAdminAction(
                            context,
                            () => _repo.saveVideoOverride(
                              video.copyWith(hidden: !video.hidden),
                              isNew: false,
                            ),
                            success: video.hidden ? 'Shown again' : 'Hidden',
                          ),
                          onDelete: () async {
                            if (await _confirmDelete(video) &&
                                context.mounted) {
                              await runAdminAction(
                                context,
                                () => _repo.deleteVideoOverride(video.id),
                                success: 'Deleted',
                              );
                            }
                          },
                          child: VideoOverrideTile(
                            video: video,
                            categoryName:
                                names[video.categoryId] ?? video.categoryId,
                            onTap: () => _push(
                              VideoEditorScreen(
                                video: video,
                                categories: categories,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilters(List<CategoryModel> categories) {
    final validCategory =
        _categoryId == null || categories.any((c) => c.id == _categoryId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search titles',
              isDense: true,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<_VideoFilter>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: _VideoFilter.all, label: Text('All')),
                    ButtonSegment(
                      value: _VideoFilter.pinned,
                      label: Text('Pinned'),
                    ),
                    ButtonSegment(
                      value: _VideoFilter.hidden,
                      label: Text('Hidden'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (value) =>
                      setState(() => _filter = value.first),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String?>(
                value: validCategory ? _categoryId : null,
                hint: const Text('Category'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final c in categories)
                    DropdownMenuItem<String?>(
                      value: c.id,
                      child: Text('${c.icon} ${c.nameBn}'),
                    ),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            ],
          ),
          if (_filter == _VideoFilter.pinned && _categoryId == null)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Pick one category to drag pinned videos into order.'),
            ),
        ],
      ),
    );
  }
}

class _SwipeTile extends StatelessWidget {
  const _SwipeTile({
    super.key,
    required this.video,
    required this.onToggleHidden,
    required this.onDelete,
    required this.child,
  });

  final VideoOverride video;
  final Future<void> Function() onToggleHidden;
  final Future<void> Function() onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('swipe-${video.id}'),
      background: Container(
        color: scheme.secondaryContainer,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(video.hidden ? 'Show' : 'Hide'),
      ),
      secondaryBackground: Container(
        color: scheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Text('Delete'),
      ),
      // The action runs here and the tile stays; the Firestore stream then
      // updates or removes it.
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await onToggleHidden();
        } else {
          await onDelete();
        }
        return false;
      },
      child: child,
    );
  }
}
