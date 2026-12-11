import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/video_override.dart';

/// One admin-managed video in a list.
class VideoOverrideTile extends StatelessWidget {
  const VideoOverrideTile({
    super.key,
    required this.video,
    required this.categoryName,
    this.onTap,
    this.trailing,
  });

  final VideoOverride video;
  final String categoryName;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final labels = <String>[
      categoryName,
      video.isManual ? 'added' : 'feed',
      if (video.pinned) 'pinned',
      if (video.hidden) 'hidden',
    ];
    return Opacity(
      opacity: video.hidden ? 0.5 : 1,
      child: ListTile(
        onTap: onTap,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 80,
            height: 45,
            child: video.thumbnailUrl.isEmpty
                ? const ColoredBox(color: Colors.black12)
                : CachedNetworkImage(
                    imageUrl: video.thumbnailUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        const ColoredBox(color: Colors.black12),
                  ),
          ),
        ),
        title: Text(
          video.title.isEmpty ? video.id : video.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(labels.join(' · ')),
        trailing: trailing,
      ),
    );
  }
}
