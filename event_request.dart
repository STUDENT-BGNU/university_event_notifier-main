import 'package:cloud_firestore/cloud_firestore.dart';

class EventRequest {
  final String id;
  final String userName;
  final String userEmail;
  final String department;
  final String registrationNumber;
  final String mobileNumber;
  final String message;
  final String status; // 'pending', 'approved', 'rejected'
  final DateTime timestamp;
  final bool isRead;

  EventRequest({
    required this.id,
    required this.userName,
    required this.userEmail,
    required this.department,
    required this.registrationNumber,
    required this.mobileNumber,
    required this.message,
    this.status = 'pending',
    required this.timestamp,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'userName': userName,
      'userEmail': userEmail,
      'department': department,
      'registrationNumber': registrationNumber,
      'mobileNumber': mobileNumber,
      'message': message,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }

  factory EventRequest.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return EventRequest.fromJson({
      ...data,
      'id': doc.id,
    });
  }

  factory EventRequest.fromJson(Map<String, dynamic> json) {
    DateTime parsedTimestamp;
    var rawTimestamp = json['timestamp'];
    if (rawTimestamp is Timestamp) {
      parsedTimestamp = rawTimestamp.toDate();
    } else if (rawTimestamp is String) {
      parsedTimestamp = DateTime.parse(rawTimestamp);
    } else {
      parsedTimestamp = DateTime.now();
    }

    return EventRequest(
      id: json['id']?.toString() ?? '',
      userName: json['userName'] ?? '',
      userEmail: json['userEmail'] ?? '',
      department: json['department'] ?? '',
      registrationNumber: json['registrationNumber'] ?? '',
      mobileNumber: json['mobileNumber'] ?? '',
      message: json['message'] ?? '',
      status: json['status'] ?? 'pending',
      timestamp: parsedTimestamp,
      isRead: json['isRead'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userName': userName,
      'userEmail': userEmail,
      'department': department,
      'registrationNumber': registrationNumber,
      'mobileNumber': mobileNumber,
      'message': message,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }

  Map<String, dynamic> toFirestore() {
    var map = toMap();
    map['timestamp'] = FieldValue.serverTimestamp();
    return map;
  }
}
