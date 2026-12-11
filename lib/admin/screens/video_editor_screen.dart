import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../models/video_override.dart';
import '../../services/youtube_service.dart';
import '../../utils/constants.dart';
import '../../widgets/video_card.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';

/// Changes one admin video: category, pinned, hidden, or refreshed details.
class VideoEditorScreen extends StatefulWidget {
  const VideoEditorScreen({
    super.key,
    required this.video,
    required this.categories,
  });

  final VideoOverride video;
  final List<CategoryModel> categories;

  @override
  State<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends State<VideoEditorScreen> {
  late final AdminRepository _repo;
  late VideoOverride _video;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AdminRepository>();
    _video = widget.video;
  }

  Future<void> _refreshDetails() async {
    if (AppConstants.youtubeApiKey.isEmpty) {
      showAdminSnack(context, 'This build has no YOUTUBE_API_KEY.');
      return;
    }
    setState(() => _busy = true);
    final details = await YouTubeService().getVideoDetails([_video.id]);
    if (!mounted) return;
    setState(() => _busy = false);
    if (details.isEmpty) {
      showAdminSnack(context, "Couldn't load this video from YouTube.");
      return;
    }
    setState(() => _video = _video.copyWith(details: details.first));
    showAdminSnack(context, 'Details updated. Save to keep them.');
  }

  Future<void> _setPinned(bool pinned) async {
    var order = _video.order;
    if (pinned && !_video.pinned) {
      final all = await _repo.watchVideoOverrides().first;
      order = VideoOverrideSet(all).nextPinnedOrder(_video.categoryId);
    }
    if (mounted) {
      setState(() => _video = _video.copyWith(pinned: pinned, order: order));
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await runAdminAction(
      context,
      () => _repo.saveVideoOverride(_video, isNew: false),
      success: 'Saved',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete?'),
        content: Text(
          _video.isManual
              ? 'Remove this video you added?'
              : 'Remove your changes? The video goes back to its automatic '
                    'category. Turn on "Hidden" instead to keep it out of '
                    'the app.',
        ),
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
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final ok = await runAdminAction(
      context,
      () => _repo.deleteVideoOverride(_video.id),
      success: 'Deleted',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final knownCategory = widget.categories.any(
      (c) => c.id == _video.categoryId,
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit video'),
        actions: [
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _busy ? null : _delete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VideoCard(video: _video.toVideoModel(), onTap: () {}),
          const SizedBox(height: 8),
          Text(
            _video.isManual
                ? 'Added by you'
                : 'From the automatic feed, changed by you',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: knownCategory ? _video.categoryId : null,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in widget.categories)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    '${c.icon} ${c.nameBn}${c.active ? '' : ' (hidden)'}',
                  ),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() => _video = _video.copyWith(categoryId: value));
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pinned to the top'),
            value: _video.pinned,
            onChanged: _busy ? null : _setPinned,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hidden'),
            subtitle: const Text('Removed from every list in the app'),
            value: _video.hidden,
            onChanged: (value) =>
                setState(() => _video = _video.copyWith(hidden: value)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _refreshDetails,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh title and thumbnail from YouTube'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
