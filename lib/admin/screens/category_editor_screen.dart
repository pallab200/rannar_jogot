import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/category_model.dart';
import '../../widgets/category_card.dart';
import '../admin_errors.dart';
import '../admin_repository.dart';
import '../widgets/gradient_picker.dart';
import '../widgets/keyword_chips_field.dart';

/// Adds a category ([category] is null) or edits one.
class CategoryEditorScreen extends StatefulWidget {
  const CategoryEditorScreen({
    super.key,
    this.category,
    required this.newOrder,
  });

  final CategoryModel? category;

  /// `order` for a new category (end of the list).
  final int newOrder;

  @override
  State<CategoryEditorScreen> createState() => _CategoryEditorScreenState();
}

class _CategoryEditorScreenState extends State<CategoryEditorScreen> {
  static final RegExp _idPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$');

  final _formKey = GlobalKey<FormState>();
  late final AdminRepository _repo;
  late final TextEditingController _id;
  late final TextEditingController _nameEn;
  late final TextEditingController _nameBn;
  late final TextEditingController _icon;
  late List<Color> _gradient;
  late List<String> _keywords;
  late bool _active;
  bool _busy = false;

  bool get _isNew => widget.category == null;

  @override
  void initState() {
    super.initState();
    _repo = context.read<AdminRepository>();
    final c = widget.category;
    _id = TextEditingController(text: c?.id ?? '');
    _nameEn = TextEditingController(text: c?.nameEn ?? '');
    _nameBn = TextEditingController(text: c?.nameBn ?? '');
    _icon = TextEditingController(text: c?.icon ?? '🍲');
    _gradient = List<Color>.from(
      c?.gradientColors ?? const [Color(0xFFFF6B35), Color(0xFFFF8E53)],
    );
    _keywords = List<String>.from(c?.keywords ?? const <String>[]);
    _active = c?.active ?? true;
    for (final controller in [_nameEn, _nameBn, _icon]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _id.dispose();
    _nameEn.dispose();
    _nameBn.dispose();
    _icon.dispose();
    super.dispose();
  }

  CategoryModel _buildModel() {
    return CategoryModel(
      id: _isNew ? _id.text.trim() : widget.category!.id,
      nameEn: _nameEn.text.trim(),
      nameBn: _nameBn.text.trim(),
      icon: _icon.text.trim(),
      gradientColors: _gradient,
      keywords: _keywords,
      order: widget.category?.order ?? widget.newOrder,
      active: _active,
    );
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final model = _buildModel();

    final keywordsChanged =
        !_isNew && !listEquals(widget.category!.keywords, _keywords);
    if (keywordsChanged &&
        !await _confirm(
          'Change keywords?',
          'Keywords decide which category new videos land in, for every '
              'user. Save the new keywords?',
          'Save',
        )) {
      return;
    }
    if (!mounted) return;

    setState(() => _busy = true);
    final ok = await runAdminAction(context, () async {
      if (_isNew && await _repo.categoryExists(model.id)) {
        throw StateError('A category with id "${model.id}" already exists.');
      }
      await _repo.saveCategory(model);
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirmed = await _confirm(
      'Delete category?',
      'This removes "${widget.category!.nameEn}" for good. Turning off '
          '"Shown to users" hides it and can be undone.',
      'Delete',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    final ok = await runAdminAction(
      context,
      () => _repo.deleteCategory(widget.category!.id),
      success: 'Category deleted',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  String? _required(String? value, {int max = 60}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Required';
    if (text.length > max) return 'At most $max characters';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New category' : 'Edit category'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: SizedBox(
                width: 170,
                height: 120,
                child: CategoryCard(
                  category: _buildModel(),
                  language: 'bn',
                  onTap: () {},
                ),
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _id,
              enabled: _isNew,
              decoration: const InputDecoration(
                labelText: 'Id',
                helperText:
                    'Lowercase, used in feed links, e.g. fish. '
                    "Can't change later.",
              ),
              validator: (value) {
                if (!_isNew) return null;
                final text = value?.trim() ?? '';
                if (!_idPattern.hasMatch(text)) {
                  return 'Use a-z, 0-9, - or _ (up to 40)';
                }
                if (text == 'all') return '"all" is reserved';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameBn,
              decoration: const InputDecoration(labelText: 'Name (Bangla)'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameEn,
              decoration: const InputDecoration(labelText: 'Name (English)'),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _icon,
              decoration: const InputDecoration(labelText: 'Emoji'),
              validator: (value) => _required(value, max: 16),
            ),
            const SizedBox(height: 20),
            Text('Card colours', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            GradientPicker(
              colors: _gradient,
              onChanged: (colors) => setState(() => _gradient = colors),
            ),
            const SizedBox(height: 20),
            Text('Keywords', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            KeywordChipsField(
              keywords: _keywords,
              onChanged: (keywords) => setState(() => _keywords = keywords),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Shown to users'),
              subtitle: const Text('Turn off to hide without deleting'),
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
