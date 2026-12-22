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
  static const List<String> _colorNames = <String>[
    'Coastal Teal',
    'Terracotta Blush',
    'Sunlit Sand',
    'Alpine Sage',
    'Lavender Dusk',
    'Sky Horizon',
  ];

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
  bool _isSaving = false;
  bool _hasDirtyChanges = false;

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

    for (final ctrl in <TextEditingController>[
      _titleController,
      _subtitleController,
      _cityController,
      _bodyController,
    ]) {
      ctrl.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!_hasDirtyChanges) {
      setState(() => _hasDirtyChanges = true);
    }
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
      _hasDirtyChanges = true;
    });
  }

  Future<bool> _confirmDiscardChanges() async {
    if (!_hasDirtyChanges) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: const Text('Discard unsaved changes?'),
        content: const Text(
          'Your latest edits to this travel note have not been saved yet.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Discard',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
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
        _hasDirtyChanges = false;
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
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppColors.noteTint(_colorIndex, theme.brightness);
    final accent = AppColors.noteAccent(_colorIndex);
    final isEditing = widget.existingNote != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return PopScope(
      canPop: !_hasDirtyChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldDiscard = await _confirmDiscardChanges();
        if (shouldDiscard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? 'Edit Travel Note' : 'New Travel Note'),
          actions: <Widget>[
            IconButton(
              tooltip: _isPinned ? 'Unpin note' : 'Pin note',
              onPressed: () => setState(() {
                _isPinned = !_isPinned;
                _hasDirtyChanges = true;
              }),
              icon: Icon(
                _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: _isPinned ? accent : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                key: const Key('note_save_button'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 38),
                ),
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 17),
                label: const Text('Save'),
              ),
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
            children: <Widget>[
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Card Theme', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: List<Widget>.generate(
                        AppColors.noteAccents.length,
                        (i) {
                          final selected = i == _colorIndex;
                          final colorName = _colorNames[i % _colorNames.length];
                          return ScaleBounceTap(
                            semanticLabel: '$colorName card theme',
                            selected: selected,
                            excludeSemantics: true,
                            onTap: () => setState(() {
                              _colorIndex = i;
                              _hasDirtyChanges = true;
                            }),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  width: 32,
                                  height: 32,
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
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('note_title_field'),
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Note Title',
                  hintText: 'e.g., Kyoto Golden Loop',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: InputValidator.validateNoteTitle,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('note_city_field'),
                controller: _cityController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Destination City',
                  hintText: 'Kyoto, Goa, Paris...',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('note_subtitle_field'),
                controller: _subtitleController,
                textInputAction: TextInputAction.next,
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
                    onSelected: (_) => setState(() {
                      _category = cat;
                      _hasDirtyChanges = true;
                    }),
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
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                hintText: 'Add a packing or booking item...',
                                isDense: true,
                              ),
                              onSubmitted: (_) => _addChecklistItem(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Add checklist item',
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
                            controlAffinity: ListTileControlAffinity.leading,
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
                              tooltip: 'Remove "${item.text}"',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                setState(() {
                                  _checklist.removeAt(idx);
                                  _hasDirtyChanges = true;
                                });
                              },
                            ),
                            onChanged: (checked) {
                              setState(() {
                                _checklist[idx] =
                                    item.copyWith(isDone: checked ?? false);
                                _hasDirtyChanges = true;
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
      ),
    );
  }
}
