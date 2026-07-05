import 'package:cloud_firestore/cloud_firestore.dart';

class FeedbackRequest {
  final String id;
  final String eventId;
  final String eventTitle;
  final String studentName;
  final String mobileNumber;
  final String department;
  final String feedbackText;
  final DateTime timestamp;
  final bool isRead;

  FeedbackRequest({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.studentName,
    required this.mobileNumber,
    required this.department,
    required this.feedbackText,
    required this.timestamp,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'eventId': eventId,
      'eventTitle': eventTitle,
      'studentName': studentName,
      'mobileNumber': mobileNumber,
      'department': department,
      'feedbackText': feedbackText,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }

  factory FeedbackRequest.fromMap(Map<String, dynamic> map) {
    return FeedbackRequest(
      id: map['id'] ?? '',
      eventId: map['eventId'] ?? '',
      eventTitle: map['eventTitle'] ?? '',
      studentName: map['studentName'] ?? '',
      mobileNumber: map['mobileNumber'] ?? '',
      department: map['department'] ?? '',
      feedbackText: map['feedbackText'] ?? '',
      timestamp: DateTime.parse(map['timestamp']),
      isRead: map['isRead'] ?? false,
    );
  }

  factory FeedbackRequest.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FeedbackRequest(
      id: doc.id,
      eventId: data['eventId'] ?? '',
      eventTitle: data['eventTitle'] ?? '',
      studentName: data['studentName'] ?? '',
      mobileNumber: data['mobileNumber'] ?? '',
      department: data['department'] ?? '',
      feedbackText: data['feedbackText'] ?? '',
      timestamp: DateTime.tryParse(data['timestamp'] ?? '') ?? DateTime.now(),
      isRead: data['isRead'] ?? false,
    );
  }
}
