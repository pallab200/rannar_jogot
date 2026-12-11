/// Pulls the 11-character YouTube video id out of a link or a bare id.
/// Handles watch?v=, youtu.be/, /shorts/, /embed/, /live/ and m. links.
String? parseYouTubeVideoId(String input) {
  final idPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');
  final text = input.trim();
  if (idPattern.hasMatch(text)) return text;

  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null) return null;
  final host = uri.host.toLowerCase();

  String? candidate;
  if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
    candidate = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
  } else if (host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host == 'youtube-nocookie.com' ||
      host.endsWith('.youtube-nocookie.com')) {
    final v = uri.queryParameters['v'];
    if (v != null) {
      candidate = v;
    } else if (uri.pathSegments.length >= 2 &&
        const {'shorts', 'embed', 'live', 'v'}.contains(uri.pathSegments[0])) {
      candidate = uri.pathSegments[1];
    }
  }
  if (candidate != null && idPattern.hasMatch(candidate)) return candidate;
  return null;
}
