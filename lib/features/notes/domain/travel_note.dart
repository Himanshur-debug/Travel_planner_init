import 'package:material_ui/material_ui.dart';

/// Categories for organizing travel notes and itineraries.
enum NoteCategory {
  itinerary('Itinerary', Icons.map_outlined),
  food('Food & Dining', Icons.restaurant_outlined),
  stay('Stay & Hotels', Icons.hotel_outlined),
  sightseeing('Sightseeing', Icons.photo_camera_outlined),
  packing('Packing', Icons.luggage_outlined),
  tips('Local Tips', Icons.lightbulb_outline);

  const NoteCategory(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Interactive checklist item embedded inside a travel note.
class NoteChecklistItem {
  const NoteChecklistItem({
    required this.id,
    required this.text,
    this.isDone = false,
  });

  final String id;
  final String text;
  final bool isDone;

  NoteChecklistItem copyWith({String? text, bool? isDone}) {
    return NoteChecklistItem(
      id: id,
      text: text ?? this.text,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'text': text,
        'isDone': isDone,
      };

  factory NoteChecklistItem.fromJson(Map<String, dynamic> json) {
    return NoteChecklistItem(
      id: json['id'] as String? ?? '',
      text: json['text'] as String? ?? '',
      isDone: json['isDone'] as bool? ?? false,
    );
  }
}

/// Immutable travel note model upgrading legacy `Notesave`.
class TravelNote {
  const TravelNote({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.city,
    required this.body,
    required this.category,
    required this.colorIndex,
    required this.updatedAt,
    this.isPinned = false,
    this.checklist = const <NoteChecklistItem>[],
  });

  final String id;
  final String title;
  final String subtitle;
  final String city;
  final String body;
  final NoteCategory category;
  final int colorIndex;
  final DateTime updatedAt;
  final bool isPinned;
  final List<NoteChecklistItem> checklist;

  int get completedChecklistCount =>
      checklist.where((item) => item.isDone).length;

  TravelNote copyWith({
    String? title,
    String? subtitle,
    String? city,
    String? body,
    NoteCategory? category,
    int? colorIndex,
    DateTime? updatedAt,
    bool? isPinned,
    List<NoteChecklistItem>? checklist,
  }) {
    return TravelNote(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      city: city ?? this.city,
      body: body ?? this.body,
      category: category ?? this.category,
      colorIndex: colorIndex ?? this.colorIndex,
      updatedAt: updatedAt ?? this.updatedAt,
      isPinned: isPinned ?? this.isPinned,
      checklist: checklist ?? this.checklist,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'city': city,
        'body': body,
        'category': category.name,
        'colorIndex': colorIndex,
        'updatedAt': updatedAt.toIso8601String(),
        'isPinned': isPinned,
        'checklist': checklist.map((e) => e.toJson()).toList(),
      };

  factory TravelNote.fromJson(Map<String, dynamic> json) {
    final categoryName = json['category'] as String? ?? NoteCategory.itinerary.name;
    final category = NoteCategory.values.firstWhere(
      (e) => e.name == categoryName,
      orElse: () => NoteCategory.itinerary,
    );
    final rawChecklist = json['checklist'] as List<dynamic>? ?? const <dynamic>[];
    return TravelNote(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      city: json['city'] as String? ?? '',
      body: json['body'] as String? ?? '',
      category: category,
      colorIndex: json['colorIndex'] as int? ?? 0,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      isPinned: json['isPinned'] as bool? ?? false,
      checklist: rawChecklist
          .map((e) => NoteChecklistItem.fromJson(
              Map<String, dynamic>.from(e as Map<dynamic, dynamic>)))
          .toList(),
    );
  }
}
