import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/animations/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/travel_note.dart';
import 'note_editor_screen.dart';
import 'notes_controller.dart';

/// Travel Journal & City Notes home screen (major upgrade of legacy MainActivity).
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(notesControllerProvider).searchQuery;
    if (initialQuery.isNotEmpty) {
      _searchController.text = initialQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor(BuildContext context, [TravelNote? existing]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NoteEditorScreen(existingNote: existing),
      ),
    );
  }

  Future<void> _deleteWithUndo(TravelNote note) async {
    final removed =
        await ref.read(notesControllerProvider.notifier).deleteNote(note.id);
    if (removed == null || !mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${removed.title}"'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            ref.read(notesControllerProvider.notifier).restoreNote(removed);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final notesState = ref.watch(notesControllerProvider);
    final filtered = notesState.filteredNotes;
    final theme = Theme.of(context);
    final firstName = (user?.name ?? 'Explorer').split(' ').first;
    final hasActiveFilters = notesState.searchQuery.trim().isNotEmpty ||
        notesState.selectedCategory != null;
    final bottomClearance = MediaQuery.paddingOf(context).bottom + 156;

    if (_searchController.text != notesState.searchQuery &&
        notesState.searchQuery.isEmpty) {
      _searchController.clear();
    }

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          sliver: SliverToBoxAdapter(
            child: StaggeredEntrance(
              index: 0,
              child: TopographicHeroBackdrop(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Welcome back, $firstName',
                                  style: TextStyle(
                                    fontFamily: 'Ubuntu',
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'My Travel Journal',
                                  style: TextStyle(
                                    fontFamily: 'Ubuntu',
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Semantics(
                            label: 'Signed in as ${user?.name ?? 'Explorer'}',
                            child: CircleAvatar(
                              radius: 22,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.18),
                              child: Text(
                                user?.initials ?? 'TG',
                                style: const TextStyle(
                                  fontFamily: 'Ubuntu',
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          _HeroMetricPill(
                            icon: Icons.article_outlined,
                            value: '${notesState.notes.length}',
                            label: 'Notes',
                          ),
                          const SizedBox(width: 10),
                          _HeroMetricPill(
                            icon: Icons.location_city_rounded,
                            value: '${notesState.uniqueCitiesCount}',
                            label: 'Cities',
                          ),
                          const SizedBox(width: 10),
                          _HeroMetricPill(
                            icon: Icons.push_pin_outlined,
                            value: '${notesState.pinnedCount}',
                            label: 'Pinned',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          sliver: SliverToBoxAdapter(
            child: StaggeredEntrance(
              index: 1,
              child: TextField(
                key: const Key('notes_search_field'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (v) =>
                    ref.read(notesControllerProvider.notifier).setSearchQuery(v),
                decoration: InputDecoration(
                  hintText: 'Search cities, itineraries, or packing tips...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: notesState.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(notesControllerProvider.notifier)
                                .setSearchQuery('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(top: 12),
          sliver: SliverToBoxAdapter(
            child: SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: <Widget>[
                  _CategoryPill(
                    label: 'All',
                    icon: Icons.apps_rounded,
                    selected: notesState.selectedCategory == null,
                    onTap: () => ref
                        .read(notesControllerProvider.notifier)
                        .selectCategory(null),
                  ),
                  ...NoteCategory.values.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _CategoryPill(
                        label: cat.label,
                        icon: cat.icon,
                        selected: notesState.selectedCategory == cat,
                        onTap: () => ref
                            .read(notesControllerProvider.notifier)
                            .selectCategory(cat),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(32, 24, 32, bottomClearance),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      hasActiveFilters
                          ? Icons.filter_alt_off_outlined
                          : Icons.auto_stories_outlined,
                      size: 52,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      hasActiveFilters
                          ? 'No matching notes'
                          : 'Start your travel journal',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hasActiveFilters
                          ? 'Try a different keyword or reset your category filter.'
                          : 'Tap "New Note" to capture a city itinerary, food list, or packing checklist.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (hasActiveFilters) ...<Widget>[
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(notesControllerProvider.notifier)
                              .clearFilters();
                        },
                        icon: const Icon(Icons.clear_all_rounded, size: 18),
                        label: const Text('Clear Filters'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, bottomClearance),
            sliver: SliverToBoxAdapter(
              child: _MasonryNotesGrid(
                notes: filtered,
                onOpen: (note) => _openEditor(context, note),
                onTogglePin: (note) => ref
                    .read(notesControllerProvider.notifier)
                    .togglePin(note.id),
                onDelete: _deleteWithUndo,
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroMetricPill extends StatelessWidget {
  const _HeroMetricPill({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 17, color: AppColors.amberSand),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    value,
                    style: const TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ScaleBounceTap(
      onTap: onTap,
      selected: selected,
      semanticLabel: '$label category filter',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Ubuntu',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Balanced two-column staggered masonry layout for editorial travel note cards.
class _MasonryNotesGrid extends StatelessWidget {
  const _MasonryNotesGrid({
    required this.notes,
    required this.onOpen,
    required this.onTogglePin,
    required this.onDelete,
  });

  final List<TravelNote> notes;
  final ValueChanged<TravelNote> onOpen;
  final ValueChanged<TravelNote> onTogglePin;
  final ValueChanged<TravelNote> onDelete;

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[];
    final right = <Widget>[];

    for (var i = 0; i < notes.length; i++) {
      final card = Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: StaggeredEntrance(
          index: i + 2,
          child: _TravelNoteCard(
            note: notes[i],
            onTap: () => onOpen(notes[i]),
            onTogglePin: () => onTogglePin(notes[i]),
            onDelete: () => onDelete(notes[i]),
          ),
        ),
      );
      if (i.isEven) {
        left.add(card);
      } else {
        right.add(card);
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: Column(children: left)),
        const SizedBox(width: 12),
        Expanded(child: Column(children: right)),
      ],
    );
  }
}

class _TravelNoteCard extends StatelessWidget {
  const _TravelNoteCard({
    required this.note,
    required this.onTap,
    required this.onTogglePin,
    required this.onDelete,
  });

  final TravelNote note;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppColors.noteTint(note.colorIndex, theme.brightness);
    final accent = AppColors.noteAccent(note.colorIndex);
    final dateStr = DateFormat('MMM d').format(note.updatedAt);

    return ScaleBounceTap(
      onTap: onTap,
      semanticLabel:
          'Open travel note ${note.title}, ${note.city.isEmpty ? 'Trip' : note.city}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: accent.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.35 : 0.22,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.place_rounded, size: 12, color: accent),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            note.city.isEmpty ? 'Trip' : note.city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Ubuntu',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: PopupMenuButton<String>(
                    tooltip: 'More options for ${note.title}',
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onSelected: (value) {
                      if (value == 'pin') onTogglePin();
                      if (value == 'edit') onTap();
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (ctx) => <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'pin',
                        child: Text(note.isPinned ? 'Unpin Note' : 'Pin Note'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Edit Note'),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(
                          'Delete',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          note.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            height: 1.25,
                          ),
                        ),
                      ),
                      if (note.isPinned)
                        Padding(
                          padding: const EdgeInsets.only(left: 4, top: 2),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                  if (note.subtitle.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      note.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    note.body,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                      height: 1.4,
                    ),
                  ),
                  if (note.checklist.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.checklist_rounded,
                            size: 13,
                            color: accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${note.completedChecklistCount}/${note.checklist.length} done',
                            style: TextStyle(
                              fontFamily: 'Ubuntu',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Icon(
                        note.category.icon,
                        size: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          note.category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                      Text(dateStr, style: theme.textTheme.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
