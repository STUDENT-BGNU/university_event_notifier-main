import 'package:cloud_firestore/cloud_firestore.dart';

class ParticipationRequest {
  final String id;
  final String eventId;
  final String eventTitle;
  final String userEmail;
  final String userName;
  final String userPhone;
  final String department;
  final String status; // Pending, Accepted, Rejected
  final DateTime timestamp;
  final String eventType;
  final Map<String, dynamic> participantDetails;
  final bool isRead;

  ParticipationRequest({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.userEmail,
    required this.userName,
    required this.userPhone,
    required this.department,
    required this.status,
    required this.timestamp,
    required this.eventType,
    required this.participantDetails,
    this.isRead = false,
  });

  factory ParticipationRequest.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ParticipationRequest.fromJson({
      ...data,
      'id': doc.id,
    });
  }

  factory ParticipationRequest.fromJson(Map<String, dynamic> json) {
    DateTime parsedTimestamp;
    var rawTimestamp = json['timestamp'];
    if (rawTimestamp is Timestamp) {
      parsedTimestamp = rawTimestamp.toDate();
    } else if (rawTimestamp is String) {
      parsedTimestamp = DateTime.parse(rawTimestamp);
    } else {
      parsedTimestamp = DateTime.now();
    }

    return ParticipationRequest(
      id: json['id']?.toString() ?? '',
      eventId: json['eventId']?.toString() ?? '',
      eventTitle: json['eventTitle'] ?? '',
      userEmail: json['userEmail'] ?? '',
      userName: json['userName'] ?? '',
      userPhone: json['userPhone'] ?? '',
      department: json['department'] ?? '',
      status: json['status'] ?? 'Pending',
      timestamp: parsedTimestamp,
      eventType: json['eventType'] ?? 'General',
      participantDetails: Map<String, dynamic>.from(json['participantDetails'] ?? {}),
      isRead: json['isRead'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'eventId': eventId,
      'eventTitle': eventTitle,
      'userEmail': userEmail,
      'userName': userName,
      'userPhone': userPhone,
      'department': department,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'eventType': eventType,
      'participantDetails': participantDetails,
      'isRead': isRead,
    };
  }

  Map<String, dynamic> toFirestore() {
    var map = toMap();
    map.remove('id');
    map['timestamp'] = FieldValue.serverTimestamp();
    return map;
  }
}
