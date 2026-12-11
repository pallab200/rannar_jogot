import 'package:flutter/material.dart';

/// Edits a list of keywords as chips. Type a keyword and press enter, or
/// paste several separated by commas.
class KeywordChipsField extends StatefulWidget {
  const KeywordChipsField({
    super.key,
    required this.keywords,
    required this.onChanged,
    this.maxKeywords = 100,
  });

  final List<String> keywords;
  final ValueChanged<List<String>> onChanged;
  final int maxKeywords;

  @override
  State<KeywordChipsField> createState() => _KeywordChipsFieldState();
}

class _KeywordChipsFieldState extends State<KeywordChipsField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final next = List<String>.from(widget.keywords);
    for (final part in raw.split(',')) {
      final keyword = part.trim();
      if (keyword.isEmpty || next.contains(keyword)) continue;
      if (next.length >= widget.maxKeywords) break;
      next.add(keyword);
    }
    _controller.clear();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final keyword in widget.keywords)
              InputChip(
                label: Text(keyword),
                onDeleted: () => widget.onChanged(
                  widget.keywords.where((k) => k != keyword).toList(),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Add keyword',
            helperText:
                '${widget.keywords.length} of ${widget.maxKeywords}. '
                'Separate several with commas.',
            suffixIcon: IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _add(_controller.text),
            ),
          ),
          onSubmitted: _add,
        ),
      ],
    );
  }
}
