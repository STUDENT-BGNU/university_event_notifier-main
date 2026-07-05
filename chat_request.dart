import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRequest {
  final String id;
  final String userName;
  final String userEmail;
  final String department;
  final String mobileNumber;
  final String session;
  final String status; // 'pending', 'accepted', 'rejected'
  final DateTime timestamp;
  final bool isRead;
  final int adminUnreadMessages;
  final int studentUnreadMessages;

  ChatRequest({
    required this.id,
    required this.userName,
    required this.userEmail,
    required this.department,
    required this.mobileNumber,
    required this.session,
    this.status = 'pending',
    required this.timestamp,
    this.isRead = false,
    this.adminUnreadMessages = 0,
    this.studentUnreadMessages = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'userName': userName,
      'userEmail': userEmail,
      'department': department,
      'mobileNumber': mobileNumber,
      'session': session,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'adminUnreadMessages': adminUnreadMessages,
      'studentUnreadMessages': studentUnreadMessages,
    };
  }

  factory ChatRequest.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ChatRequest.fromJson({
      ...data,
      'id': doc.id,
    });
  }

  factory ChatRequest.fromJson(Map<String, dynamic> json) {
    DateTime parsedTimestamp;
    var rawTimestamp = json['timestamp'];
    if (rawTimestamp is Timestamp) {
      parsedTimestamp = rawTimestamp.toDate();
    } else if (rawTimestamp is String) {
      parsedTimestamp = DateTime.parse(rawTimestamp);
    } else {
      parsedTimestamp = DateTime.now();
    }

    return ChatRequest(
      id: json['id']?.toString() ?? '',
      userName: json['userName'] ?? '',
      userEmail: json['userEmail'] ?? '',
      department: json['department'] ?? '',
      mobileNumber: json['mobileNumber'] ?? '',
      session: json['session'] ?? '',
      status: json['status'] ?? 'pending',
      timestamp: parsedTimestamp,
      isRead: json['isRead'] ?? false,
      adminUnreadMessages: json['adminUnreadMessages'] ?? 0,
      studentUnreadMessages: json['studentUnreadMessages'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userName': userName,
      'userEmail': userEmail,
      'department': department,
      'mobileNumber': mobileNumber,
      'session': session,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'adminUnreadMessages': adminUnreadMessages,
      'studentUnreadMessages': studentUnreadMessages,
    };
  }

  Map<String, dynamic> toFirestore() {
    var map = toMap();
    map['timestamp'] = FieldValue.serverTimestamp();
    return map;
  }
}
