import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../models/video_model.dart';
import '../../models/video_override.dart';
import '../../providers/admin_auth_provider.dart';
import '../../providers/video_provider.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';

/// Long-press menu on any video card, for the signed-in admin only:
/// pin, move to another category, or hide.
class AdminVideoActions {
  AdminVideoActions._();

  /// Opens the menu if the admin is signed in; otherwise does nothing.
  static void maybeShow(BuildContext context, VideoModel video) {
    final auth = _readAuth(context);
    final user = auth?.user;
    if (auth == null || !auth.isAdmin || user == null) return;

    final videoProvider = Provider.of<VideoProvider>(context, listen: false);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _ActionsSheet(
        video: video,
        repo: AdminRepository(uid: user.uid),
        overrides: videoProvider.overrides,
        categories: videoProvider.categories,
        messengerContext: context,
      ),
    );
  }
}

AdminAuthProvider? _readAuth(BuildContext context) {
  try {
    return Provider.of<AdminAuthProvider>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({
    required this.video,
    required this.repo,
    required this.overrides,
    required this.categories,
    required this.messengerContext,
  });

  final VideoModel video;
  final AdminRepository repo;
  final VideoOverrideSet overrides;
  final List<CategoryModel> categories;

  /// The page behind the sheet, which shows the result snack bar.
  final BuildContext messengerContext;

  VideoOverride get _current =>
      overrides[video.id] ??
      VideoOverride.fromVideo(
        video,
        categoryId: video.category,
        source: VideoOverride.sourceOverride,
      );

  bool get _isNew => overrides[video.id] == null;

  CategoryModel? _category(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _write(
    BuildContext sheetContext,
    VideoOverride next,
    String success,
  ) async {
    Navigator.pop(sheetContext);
    await runAdminAction(
      messengerContext,
      () => repo.saveVideoOverride(next, isNew: _isNew),
      success: success,
    );
  }

  Future<void> _move(BuildContext sheetContext) async {
    final current = _current;
    final picked = await showDialog<String>(
      context: sheetContext,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Move to category'),
        children: [
          for (final c in categories)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, c.id),
              child: Text(
                '${c.icon} ${c.nameBn}'
                '${c.id == current.categoryId ? '  (current)' : ''}',
              ),
            ),
        ],
      ),
    );
    if (picked == null || picked == current.categoryId) return;
    if (!sheetContext.mounted) return;
    final name = _category(picked)?.nameBn ?? picked;
    await _write(
      sheetContext,
      current.copyWith(
        categoryId: picked,
        // A pinned video keeps its pin in the new category, at the end.
        order: current.pinned ? overrides.nextPinnedOrder(picked) : null,
      ),
      'Moved to $name',
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final category = _category(current.categoryId);
    final categoryName = category?.nameBn ?? 'its category';
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              video.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          ListTile(
            leading: Icon(
              current.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
            ),
            title: Text(
              current.pinned ? 'Unpin' : 'Pin to the top of $categoryName',
            ),
            subtitle: category == null
                ? const Text('Move it to a category first')
                : null,
            enabled: category != null,
            onTap: () => _write(
              context,
              current.copyWith(
                pinned: !current.pinned,
                order: current.pinned
                    ? null
                    : overrides.nextPinnedOrder(current.categoryId),
              ),
              current.pinned ? 'Unpinned' : 'Pinned',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open_rounded),
            title: const Text('Move to another category'),
            onTap: () => _move(context),
          ),
          ListTile(
            leading: Icon(
              current.hidden
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
            ),
            title: Text(current.hidden ? 'Show again' : 'Hide from the app'),
            onTap: () => _write(
              context,
              current.copyWith(hidden: !current.hidden),
              current.hidden ? 'Shown again' : 'Hidden',
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
