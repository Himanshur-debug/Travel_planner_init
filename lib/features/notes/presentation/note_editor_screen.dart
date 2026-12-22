import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/animations/motion.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/security/secure_id_generator.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/travel_note.dart';
import 'notes_controller.dart';

/// Unified Create & Edit Travel Note screen (replaces legacy CreateNotes & Edit_Notes).
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.existingNote});

  final TravelNote? existingNote;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _cityController;
  late final TextEditingController _bodyController;
  final _checklistInput = TextEditingController();

  late NoteCategory _category;
  late int _colorIndex;
  late bool _isPinned;
  late List<NoteChecklistItem> _checklist;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingNote;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _subtitleController = TextEditingController(text: existing?.subtitle ?? '');
    _cityController = TextEditingController(text: existing?.city ?? '');
    _bodyController = TextEditingController(text: existing?.body ?? '');
    _category = existing?.category ?? NoteCategory.itinerary;
    _colorIndex = existing?.colorIndex ?? 0;
    _isPinned = existing?.isPinned ?? false;
    _checklist = List<NoteChecklistItem>.from(
      existing?.checklist ?? const <NoteChecklistItem>[],
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _cityController.dispose();
    _bodyController.dispose();
    _checklistInput.dispose();
    super.dispose();
  }

  void _addChecklistItem() {
    final text = InputSanitizer.sanitizeSingleLine(
      _checklistInput.text,
      maxLength: 120,
    );
    if (text.isEmpty) return;
    setState(() {
      _checklist.add(NoteChecklistItem(id: SecureIdGenerator.v4(), text: text));
      _checklistInput.clear();
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref.read(notesControllerProvider.notifier).saveNote(
          id: widget.existingNote?.id,
          title: _titleController.text,
          subtitle: _subtitleController.text,
          city: _cityController.text,
          body: _bodyController.text,
          category: _category,
          colorIndex: _colorIndex,
          isPinned: _isPinned,
          checklist: _checklist,
        );
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.existingNote == null
                ? 'Travel note saved to encrypted vault.'
                : 'Travel note updated.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppColors.noteTint(_colorIndex, theme.brightness);
    final accent = AppColors.noteAccent(_colorIndex);
    final isEditing = widget.existingNote != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Travel Note' : 'New Travel Note'),
        actions: <Widget>[
          IconButton(
            tooltip: _isPinned ? 'Unpin' : 'Pin',
            onPressed: () => setState(() => _isPinned = !_isPinned),
            icon: Icon(
              _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              color: _isPinned ? accent : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('note_save_button'),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Save'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
          children: <Widget>[
            Hero(
              tag: widget.existingNote != null
                  ? 'note_${widget.existingNote!.id}'
                  : 'note_new_card',
              child: Material(
                color: Colors.transparent,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: accent.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Card Theme',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: List<Widget>.generate(
                          AppColors.noteAccents.length,
                          (i) {
                            final selected = i == _colorIndex;
                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: ScaleBounceTap(
                                onTap: () => setState(() => _colorIndex = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: AppColors.noteAccents[i],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? theme.colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: selected
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('note_title_field'),
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Note Title',
                hintText: 'e.g., Kyoto Golden Loop',
                prefixIcon: Icon(Icons.title_rounded),
              ),
              validator: InputValidator.validateNoteTitle,
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextFormField(
                    key: const Key('note_city_field'),
                    controller: _cityController,
                    decoration: const InputDecoration(
                      labelText: 'Destination City',
                      hintText: 'Kyoto, Goa, Paris...',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('note_subtitle_field'),
              controller: _subtitleController,
              decoration: const InputDecoration(
                labelText: 'Subtitle / Summary',
                hintText: '3-day temples, local cafés & transit tips',
                prefixIcon: Icon(Icons.short_text_rounded),
              ),
            ),
            const SizedBox(height: 14),
            Text('Category', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: NoteCategory.values.map((cat) {
                final selected = cat == _category;
                return ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(
                    cat.icon,
                    size: 16,
                    color: selected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  label: Text(cat.label),
                  selected: selected,
                  labelStyle: TextStyle(
                    fontFamily: 'Ubuntu',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                  ),
                  onSelected: (_) => setState(() => _category = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('note_body_field'),
              controller: _bodyController,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Travel Notes & Itinerary',
                hintText:
                    'Capture timings, reservation codes, must-try food spots, or transit routes...',
                alignLabelWithHint: true,
              ),
              validator: (val) {
                if ((val ?? '').trim().isEmpty) {
                  return 'Please add some travel notes.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(Icons.checklist_rounded, color: accent, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Trip Checklist',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _checklistInput,
                            decoration: const InputDecoration(
                              hintText: 'Add a packing or booking item...',
                              isDense: true,
                            ),
                            onSubmitted: (_) => _addChecklistItem(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _addChecklistItem,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    if (_checklist.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      ..._checklist.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final item = entry.value;
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: item.isDone,
                          title: Text(
                            item.text,
                            style: TextStyle(
                              decoration: item.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          secondary: IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              setState(() => _checklist.removeAt(idx));
                            },
                          ),
                          onChanged: (checked) {
                            setState(() {
                              _checklist[idx] =
                                  item.copyWith(isDone: checked ?? false);
                            });
                          },
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
