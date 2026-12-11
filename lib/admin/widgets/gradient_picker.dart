import 'package:flutter/material.dart';

import '../../models/category_model.dart';

/// Picks the two colours of a category card's gradient.
class GradientPicker extends StatelessWidget {
  const GradientPicker({
    super.key,
    required this.colors,
    required this.onChanged,
  });

  final List<Color> colors;
  final ValueChanged<List<Color>> onChanged;

  static const List<Color> presets = [
    Color(0xFFFF6B35),
    Color(0xFFFF8E53),
    Color(0xFFE53935),
    Color(0xFFD81B60),
    Color(0xFF8E24AA),
    Color(0xFF5E35B1),
    Color(0xFF3949AB),
    Color(0xFF1E88E5),
    Color(0xFF00ACC1),
    Color(0xFF00897B),
    Color(0xFF43A047),
    Color(0xFF7CB342),
    Color(0xFFC0CA33),
    Color(0xFFFDD835),
    Color(0xFFFFB300),
    Color(0xFF6D4C41),
    Color(0xFF546E7A),
    Color(0xFF212121),
  ];

  Future<void> _pick(BuildContext context, int index) async {
    final picked = await showDialog<Color>(
      context: context,
      builder: (_) => _ColorDialog(initial: colors[index]),
    );
    if (picked == null) return;
    final next = List<Color>.from(colors);
    next[index] = picked;
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < colors.length; i++) ...[
          Expanded(
            child: OutlinedButton(
              onPressed: () => _pick(context, i),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: colors[i],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      CategoryModel.colorToHex(colors[i]),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < colors.length - 1) const SizedBox(width: 12),
        ],
      ],
    );
  }
}

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.initial});

  final Color initial;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late final TextEditingController _hex = TextEditingController(
    text: CategoryModel.colorToHex(widget.initial).substring(4),
  );
  String? _error;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  /// Accepts RRGGBB or AARRGGBB, with or without # or 0x.
  Color? _parse(String input) {
    var value = input.trim().replaceFirst('#', '');
    if (value.toLowerCase().startsWith('0x')) value = value.substring(2);
    if (value.length == 6) value = 'FF$value';
    if (value.length != 8) return null;
    final parsed = int.tryParse(value, radix: 16);
    return parsed == null ? null : Color(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pick a colour'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final color in GradientPicker.presets)
                  InkWell(
                    onTap: () => Navigator.pop(context, color),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _hex,
              decoration: InputDecoration(
                labelText: 'Hex colour',
                hintText: 'FF6B35',
                prefixText: '#',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final color = _parse(_hex.text);
            if (color == null) {
              setState(() => _error = 'Use 6 hex digits, like FF6B35');
              return;
            }
            Navigator.pop(context, color);
          },
          child: const Text('Use colour'),
        ),
      ],
    );
  }
}
