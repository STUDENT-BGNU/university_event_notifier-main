enum NotificationType {
  reminder24h,
  reminder1h,
  reminder30min,
  eventCreated,
}

class Notification {
  final String id;
  final String userId;
  final String eventId;
  final String eventTitle;
  final String message;
  final DateTime eventDate;
  final DateTime createdAt;
  final bool isRead;
  final NotificationType type;

  Notification({
    required this.id,
    required this.userId,
    required this.eventId,
    required this.eventTitle,
    required this.message,
    required this.eventDate,
    required this.createdAt,
    this.isRead = false,
    required this.type,
  });

  factory Notification.upcomingEvent({
    required String id,
    required String userId,
    required String eventId,
    required String eventTitle,
    required DateTime eventDate,
    required NotificationType type,
  }) {
    String message;
    switch (type) {
      case NotificationType.reminder24h:
        message = '⏰ Reminder: Your event "$eventTitle" is starting in 24 hours!';
        break;
      case NotificationType.reminder1h:
        message = '⏰ Reminder: Your event "$eventTitle" is starting in 1 hour!';
        break;
      case NotificationType.reminder30min:
        message = '⏰ Reminder: Your event "$eventTitle" is starting in 30 minutes!';
        break;
      case NotificationType.eventCreated:
        message = '🎉 New event created: "$eventTitle"';
        break;
    }

    return Notification(
      id: id,
      userId: userId,
      eventId: eventId,
      eventTitle: eventTitle,
      message: message,
      eventDate: eventDate,
      createdAt: DateTime.now(),
      isRead: false,
      type: type,
    );
  }
}
