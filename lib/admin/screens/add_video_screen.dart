import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../models/video_model.dart';
import '../../models/video_override.dart';
import '../../services/youtube_service.dart';
import '../../utils/constants.dart';
import '../../widgets/video_card.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';
import '../youtube_link.dart';

/// Adds a YouTube video by link or id, into a chosen category.
class AddVideoScreen extends StatefulWidget {
  const AddVideoScreen({super.key, required this.categories});

  final List<CategoryModel> categories;

  @override
  State<AddVideoScreen> createState() => _AddVideoScreenState();
}

class _AddVideoScreenState extends State<AddVideoScreen> {
  final TextEditingController _link = TextEditingController();
  late final AdminRepository _repo;

  VideoModel? _video;
  String? _categoryId;
  bool _pinned = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AdminRepository>();
    final active = widget.categories.where((c) => c.active);
    _categoryId = active.isEmpty ? null : active.first.id;
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _lookUp() async {
    final id = parseYouTubeVideoId(_link.text);
    if (id == null) {
      setState(() => _error = "That doesn't look like a YouTube link or id.");
      return;
    }
    if (AppConstants.youtubeApiKey.isEmpty) {
      setState(
        () => _error =
            'This build has no YOUTUBE_API_KEY, so video details '
            "can't be fetched.",
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _video = null;
    });
    try {
      final existing = await _repo.getVideoOverride(id);
      if (existing != null) {
        throw StateError(
          'This video is already in the admin list. Open it there to edit.',
        );
      }
      final details = await YouTubeService().getVideoDetails([id]);
      if (details.isEmpty) {
        throw StateError(
          "Couldn't load this video. It may be private, removed or a Short "
          "(Shorts aren't shown in the app).",
        );
      }
      if (!await YouTubeService().isVideoEmbeddable(id)) {
        throw StateError(
          "This video can't be played inside other apps, so it won't work "
          'in Rannar Jogot.',
        );
      }
      if (mounted) setState(() => _video = details.first);
    } catch (error) {
      if (mounted) setState(() => _error = describeAdminError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final video = _video;
    final categoryId = _categoryId;
    if (video == null || categoryId == null) return;
    setState(() => _busy = true);
    final overrides = VideoOverrideSet(await _currentOverrides());
    final override = VideoOverride.fromVideo(
      video,
      categoryId: categoryId,
      source: VideoOverride.sourceManual,
      pinned: _pinned,
      order: _pinned ? overrides.nextPinnedOrder(categoryId) : 0,
    );
    if (!mounted) return;
    final ok = await runAdminAction(
      context,
      () => _repo.saveVideoOverride(override, isNew: true),
      success: 'Video added',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Future<List<VideoOverride>> _currentOverrides() async {
    try {
      return await _repo.watchVideoOverrides().first;
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return Scaffold(
      appBar: AppBar(title: const Text('Add video')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _link,
            decoration: InputDecoration(
              labelText: 'YouTube link or video id',
              errorText: _error,
              errorMaxLines: 3,
              suffixIcon: IconButton(
                tooltip: 'Look up',
                icon: const Icon(Icons.search_rounded),
                onPressed: _busy ? null : _lookUp,
              ),
            ),
            onSubmitted: (_) => _lookUp(),
          ),
          if (_busy && video == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (video != null) ...[
            const SizedBox(height: 16),
            VideoCard(video: video, onTap: () {}),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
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
              onChanged: (value) => setState(() => _categoryId = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pin to the top of the category'),
              value: _pinned,
              onChanged: (value) => setState(() => _pinned = value),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _categoryId == null ? null : _save,
              child: const Text('Save'),
            ),
            if (widget.categories.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Import or add a category first, on the Categories tab.',
                ),
              ),
          ],
        ],
      ),
    );
  }
}
