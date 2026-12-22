import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/security/input_validator.dart';
import '../../../core/security/secure_id_generator.dart';
import '../../../core/security/secure_vault_storage.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/travel_note.dart';

class NotesState {
  const NotesState({
    this.notes = const <TravelNote>[],
    this.searchQuery = '',
    this.selectedCategory,
    this.isLoaded = false,
  });

  final List<TravelNote> notes;
  final String searchQuery;
  final NoteCategory? selectedCategory;
  final bool isLoaded;

  List<TravelNote> get filteredNotes {
    final q = searchQuery.trim().toLowerCase();
    final filtered = notes.where((note) {
      if (selectedCategory != null && note.category != selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return note.title.toLowerCase().contains(q) ||
          note.subtitle.toLowerCase().contains(q) ||
          note.city.toLowerCase().contains(q) ||
          note.body.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return filtered;
  }

  int get uniqueCitiesCount => notes
      .map((n) => n.city.trim().toLowerCase())
      .where((c) => c.isNotEmpty)
      .toSet()
      .length;

  int get pinnedCount => notes.where((n) => n.isPinned).length;

  NotesState copyWith({
    List<TravelNote>? notes,
    String? searchQuery,
    NoteCategory? selectedCategory,
    bool clearCategory = false,
    bool? isLoaded,
  }) {
    return NotesState(
      notes: notes ?? this.notes,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCategory:
          clearCategory ? null : (selectedCategory ?? this.selectedCategory),
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class NotesController extends StateNotifier<NotesState> {
  NotesController(
    this._vault, {
    required String? userId,
    bool isDemo = false,
    List<TravelNote>? seedNotes,
  })  : _userId = userId,
        _isDemo = isDemo,
        super(NotesState(notes: seedNotes ?? const <TravelNote>[])) {
    if (seedNotes != null) {
      state = state.copyWith(isLoaded: true);
    } else if (_userId != null && _userId.isNotEmpty) {
      Future<void>.microtask(load);
    } else {
      state = state.copyWith(isLoaded: true);
    }
  }

  final SecureKeyValueStore _vault;
  final String? _userId;
  final bool _isDemo;

  String? get _storageKey =>
      (_userId == null || _userId.isEmpty) ? null : 'travelgo_v2_notes_$_userId';

  Future<void> load() async {
    final key = _storageKey;
    if (key == null) {
      if (mounted) state = state.copyWith(notes: const <TravelNote>[], isLoaded: true);
      return;
    }

    final raw = await _vault.read(key);
    if (!mounted) return;

    if (raw == null || raw.isEmpty) {
      final initial = _isDemo ? defaultStarterNotes() : const <TravelNote>[];
      state = state.copyWith(notes: initial, isLoaded: true);
      if (initial.isNotEmpty) {
        await _persist(initial);
      }
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        state = state.copyWith(notes: const <TravelNote>[], isLoaded: true);
        return;
      }
      final loaded = decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => TravelNote.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      state = state.copyWith(notes: loaded, isLoaded: true);
    } catch (_) {
      state = state.copyWith(notes: const <TravelNote>[], isLoaded: true);
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void selectCategory(NoteCategory? category) {
    if (category == state.selectedCategory) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(selectedCategory: category);
    }
  }

  void clearFilters() {
    state = state.copyWith(searchQuery: '', clearCategory: true);
  }

  Future<TravelNote> saveNote({
    String? id,
    required String title,
    required String subtitle,
    required String city,
    required String body,
    required NoteCategory category,
    required int colorIndex,
    bool isPinned = false,
    List<NoteChecklistItem> checklist = const <NoteChecklistItem>[],
  }) async {
    final cleanTitle = InputSanitizer.sanitizeSingleLine(title, maxLength: 120);
    final cleanSubtitle =
        InputSanitizer.sanitizeSingleLine(subtitle, maxLength: 160);
    final cleanCity = InputSanitizer.sanitizeSingleLine(city, maxLength: 80);
    final cleanBody = InputSanitizer.sanitizeMultiline(body, maxLength: 5000);

    final note = TravelNote(
      id: (id != null && id.isNotEmpty) ? id : SecureIdGenerator.v4(),
      title: cleanTitle,
      subtitle: cleanSubtitle,
      city: cleanCity,
      body: cleanBody,
      category: category,
      colorIndex: colorIndex,
      updatedAt: DateTime.now(),
      isPinned: isPinned,
      checklist: checklist,
    );

    final updated = List<TravelNote>.from(state.notes);
    final idx = updated.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      updated[idx] = note;
    } else {
      updated.insert(0, note);
    }
    state = state.copyWith(notes: updated);
    await _persist(updated);
    return note;
  }

  Future<void> togglePin(String noteId) async {
    final updated = state.notes.map((n) {
      if (n.id == noteId) {
        return n.copyWith(isPinned: !n.isPinned);
      }
      return n;
    }).toList();
    state = state.copyWith(notes: updated);
    await _persist(updated);
  }

  Future<void> toggleChecklistItem(String noteId, String itemId) async {
    final updated = state.notes.map((n) {
      if (n.id != noteId) return n;
      final items = n.checklist.map((item) {
        if (item.id == itemId) {
          return item.copyWith(isDone: !item.isDone);
        }
        return item;
      }).toList();
      return n.copyWith(checklist: items, updatedAt: DateTime.now());
    }).toList();
    state = state.copyWith(notes: updated);
    await _persist(updated);
  }

  Future<TravelNote?> deleteNote(String noteId) async {
    final idx = state.notes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return null;
    final removed = state.notes[idx];
    final updated = List<TravelNote>.from(state.notes)..removeAt(idx);
    state = state.copyWith(notes: updated);
    await _persist(updated);
    return removed;
  }

  Future<void> restoreNote(TravelNote note) async {
    final updated = <TravelNote>[note, ...state.notes];
    state = state.copyWith(notes: updated);
    await _persist(updated);
  }

  Future<void> resetDemoNotes() async {
    final starter = defaultStarterNotes();
    state = state.copyWith(notes: starter, searchQuery: '', clearCategory: true);
    await _persist(starter);
  }

  Future<void> _persist(List<TravelNote> notes) async {
    final key = _storageKey;
    if (key == null) return;
    await _vault.write(
      key,
      jsonEncode(notes.map((e) => e.toJson()).toList()),
    );
  }

  static List<TravelNote> defaultStarterNotes() {
    final now = DateTime(2026, 12, 22, 10, 30);
    return <TravelNote>[
      TravelNote(
        id: 'note-kyoto-1',
        title: 'Kyoto Golden Loop',
        subtitle: '3-day temples, bamboo grove & tea houses',
        city: 'Kyoto',
        body:
            'Start sunrise at Fushimi Inari before 7:00 AM to beat crowds. Take the Keihan line to Kiyomizu-dera, stroll Ninenzaka lanes, and book an evening kaiseki table in Gion.',
        category: NoteCategory.itinerary,
        colorIndex: 0,
        updatedAt: now,
        isPinned: true,
        checklist: const <NoteChecklistItem>[
          NoteChecklistItem(
            id: 'c1',
            text: 'Reserve Shinkansen window seats (Mt. Fuji side)',
            isDone: true,
          ),
          NoteChecklistItem(
            id: 'c2',
            text: 'Load ICOCA transit card on phone',
            isDone: true,
          ),
          NoteChecklistItem(
            id: 'c3',
            text: 'Book Arashiyama river boat',
            isDone: false,
          ),
        ],
      ),
      TravelNote(
        id: 'note-goa-2',
        title: 'North Goa Coastal Food Trail',
        subtitle: 'Best cafés, fish thali & sunset spots',
        city: 'Goa',
        body:
            'Lunch at Vinayak Family Restaurant in Assagao for Goan fish thali. Espresso stop at Babka, then head to Chapora cliff or Ashwem beach for golden hour.',
        category: NoteCategory.food,
        colorIndex: 1,
        updatedAt: now.subtract(const Duration(hours: 6)),
        isPinned: true,
        checklist: const <NoteChecklistItem>[
          NoteChecklistItem(id: 'c4', text: 'Reserve table at Gunpowder', isDone: true),
          NoteChecklistItem(id: 'c5', text: 'Try warm bebinca in Panjim', isDone: false),
        ],
      ),
      TravelNote(
        id: 'note-alps-3',
        title: 'Alpine Winter Essentials',
        subtitle: 'Smart carry-on packing checklist',
        city: 'Zermatt',
        body:
            'Layering is key: merino base layer, packable down jacket, waterproof shell, polarized sunglasses for snow glare, and universal Type-J adapter.',
        category: NoteCategory.packing,
        colorIndex: 3,
        updatedAt: now.subtract(const Duration(days: 1)),
        checklist: const <NoteChecklistItem>[
          NoteChecklistItem(id: 'c6', text: 'Passport & travel insurance PDF', isDone: true),
          NoteChecklistItem(id: 'c7', text: '20,000mAh power bank', isDone: true),
          NoteChecklistItem(id: 'c8', text: 'Thermal gloves & neck gaiter', isDone: false),
        ],
      ),
      TravelNote(
        id: 'note-jaipur-4',
        title: 'Pink City Sunrise Forts',
        subtitle: 'Amer Fort, Nahargarh & Johari Bazaar',
        city: 'Jaipur',
        body:
            'Visit Hawa Mahal at 7:30 AM from Wind View Café rooftop, drive up to Amer Fort before midday heat, and end at Nahargarh Fort for panoramic sunset views.',
        category: NoteCategory.sightseeing,
        colorIndex: 2,
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }
}

final notesControllerProvider =
    StateNotifierProvider<NotesController, NotesState>((ref) {
  final user = ref.watch(authControllerProvider.select((s) => s.user));
  return NotesController(
    ref.watch(secureVaultProvider),
    userId: user?.id,
    isDemo: user?.isDemo ?? false,
  );
});
