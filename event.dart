

import 'package:cloud_firestore/cloud_firestore.dart';

class Event {
  final String id;
  final String title;
  final String description;
  final DateTime date;
  final String location;
  final String category;
  final String organizer;
  final String? imagePath;
  final String? imageBase64; // Added for cross-device support
  final List<String> participants;
  final Map<String, String> feedback;
  final Map<String, List<String>> activityPreferences;
  final bool isUnplanned;
  final String? city;
  final String? timeZone;
  final String? department;
  final List<String>? performances;
  final String? duration;
  final String? notes;
  final String createdBy;
  final String eventType;
  final Map<String, dynamic> eventDetails;

  Event({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.location,
    required this.category,
    required this.organizer,
    this.imagePath,
    this.imageBase64,
    required this.participants,
    required this.feedback,
    required this.activityPreferences,
    required this.isUnplanned,
    this.city,
    this.timeZone,
    this.department,
    this.performances,
    this.duration,
    this.notes,
    required this.createdBy,
    this.eventType = 'General',
    this.eventDetails = const {},
  });

  // Factory method for Realtime Database
  factory Event.fromMap(String id, Map<Object?, Object?> data) {
    return Event(
      id: id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      date: DateTime.parse(data['date']?.toString() ?? DateTime.now().toIso8601String()),
      location: data['location'] as String? ?? '',
      category: data['category'] as String? ?? 'General',
      organizer: data['organizer'] as String? ?? '',
      imagePath: data['imagePath'] as String?,
      imageBase64: data['imageBase64'] as String?,
      participants: List<String>.from((data['participants'] as List<dynamic>?) ?? []),
      feedback: Map<String, String>.from((data['feedback'] as Map<dynamic, dynamic>?) ?? {}),
      activityPreferences: (data['activityPreferences'] as Map<Object?, Object?>?)?.map(
        (key, value) => MapEntry(key as String, List<String>.from((value as List<dynamic>?) ?? [])),
      ) ?? {},
      isUnplanned: data['isUnplanned'] as bool? ?? false,
      city: data['city'] as String?,
      timeZone: data['timeZone'] as String?,
      department: data['department'] as String?,
      performances: List<String>.from((data['performances'] as List<dynamic>?) ?? []),
      duration: data['duration'] as String?,
      notes: data['notes'] as String?,
      createdBy: data['createdBy'] as String? ?? '',
      eventType: data['eventType'] as String? ?? 'General',
      eventDetails: Map<String, dynamic>.from((data['eventDetails'] as Map<dynamic, dynamic>?) ?? {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'date': date.toIso8601String(),
      'location': location,
      'category': category,
      'organizer': organizer,
      'imagePath': imagePath,
      'imageBase64': imageBase64,
      'participants': participants,
      'feedback': feedback,
      'activityPreferences': activityPreferences,
      'isUnplanned': isUnplanned,
      'city': city,
      'timeZone': timeZone,
      'department': department,
      'performances': performances,
      'duration': duration,
      'notes': notes,
      'createdBy': createdBy,
      'eventType': eventType,
      'eventDetails': eventDetails,
    };
  }

  // Convert Event to JSON for local storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'date': date.toIso8601String(),
      'location': location,
      'category': category,
      'organizer': organizer,
      'imagePath': imagePath,
      'imageBase64': imageBase64,
      'participants': participants,
      'feedback': feedback,
      'activityPreferences': activityPreferences,
      'isUnplanned': isUnplanned,
      'city': city,
      'timeZone': timeZone,
      'department': department,
      'performances': performances,
      'duration': duration,
      'notes': notes,
      'createdBy': createdBy,
      'eventType': eventType,
      'eventDetails': eventDetails,
    };
  }

  // Create Event from JSON for local storage
  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      date: DateTime.parse(json['date']?.toString() ?? DateTime.now().toIso8601String()),
      location: json['location'],
      category: json['category'] ?? 'General',
      organizer: json['organizer'] ?? '',
      imagePath: json['imagePath'],
      imageBase64: json['imageBase64'],
      participants: List<String>.from(json['participants']),
      feedback: Map<String, String>.from(json['feedback']),
      activityPreferences: (json['activityPreferences'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, List<String>.from(value ?? [])),
      ) ?? {},
      isUnplanned: json['isUnplanned'],
      city: json['city'],
      timeZone: json['timeZone'],
      department: json['department'],
      performances: List<String>.from(json['performances'] ?? []),
      duration: json['duration'],
      notes: json['notes'],
      createdBy: json['createdBy'] ?? '',
      eventType: json['eventType'] ?? 'General',
      eventDetails: Map<String, dynamic>.from(json['eventDetails'] ?? {}),
    );
  }

  // Factory method for Firestore
  factory Event.fromFirestore(DocumentSnapshot<Object?> doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Event(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      date: DateTime.parse(data['date']?.toString() ?? DateTime.now().toIso8601String()),
      location: data['location'] ?? '',
      category: data['category'] ?? 'General',
      organizer: data['organizer'] ?? '',
      imagePath: data['imagePath'],
      imageBase64: data['imageBase64'],
      participants: List<String>.from(data['participants'] ?? []),
      feedback: Map<String, String>.from(data['feedback'] ?? {}),
      activityPreferences: (data['activityPreferences'] as Map<String, dynamic>?)?.map(
        (key, value) => MapEntry(key, List<String>.from(value ?? [])),
      ) ?? {},
      isUnplanned: data['isUnplanned'] ?? false,
      city: data['city'],
      timeZone: data['timeZone'],
      department: data['department'],
      performances: List<String>.from(data['performances'] ?? []),
      duration: data['duration'],
      notes: data['notes'],
      createdBy: data['createdBy'] ?? '',
      eventType: data['eventType'] ?? 'General',
      eventDetails: Map<String, dynamic>.from(data['eventDetails'] ?? {}),
    );
  }

  // Copy with method for updating id after Firestore add
  Event copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? date,
    String? location,
    String? category,
    String? organizer,
    String? imagePath,
    String? imageBase64,
    List<String>? participants,
    Map<String, String>? feedback,
    Map<String, List<String>>? activityPreferences,
    bool? isUnplanned,
    String? city,
    String? timeZone,
    String? department,
    List<String>? performances,
    String? duration,
    String? notes,
    String? createdBy,
  }) {
    return Event(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      date: date ?? this.date,
      location: location ?? this.location,
      category: category ?? this.category,
      organizer: organizer ?? this.organizer,
      imagePath: imagePath ?? this.imagePath,
      imageBase64: imageBase64 ?? this.imageBase64,
      participants: participants ?? this.participants,
      feedback: feedback ?? this.feedback,
      activityPreferences: activityPreferences ?? this.activityPreferences,
      isUnplanned: isUnplanned ?? this.isUnplanned,
      city: city ?? this.city,
      timeZone: timeZone ?? this.timeZone,
      department: department ?? this.department,
      performances: performances ?? this.performances,
      duration: duration ?? this.duration,
      notes: notes ?? this.notes,
      createdBy: createdBy ?? this.createdBy,
      eventType: eventType ?? this.eventType,
      eventDetails: eventDetails ?? this.eventDetails,
    );
  }
}
