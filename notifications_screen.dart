import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/event_provider.dart';
import '../models/notification.dart' as notification_model;
import '../models/event.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<notification_model.Notification> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  void _loadNotifications() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final eventProvider = Provider.of<EventProvider>(context, listen: false);
    final userId = authProvider.user?.uid;

    if (userId != null) {
      _generateNotifications(userId, eventProvider.events);
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _generateNotifications(String userId, List<Event> events) {
    final now = DateTime.now();
    _notifications = [];

    for (final event in events) {
      // Only generate notifications for events the user is participating in
      if (!event.participants.contains(userId)) continue;

      final timeUntilEvent = event.date.difference(now);

      // Generate notifications based on time remaining
      if (timeUntilEvent.inHours == 24) {
        _notifications.add(notification_model.Notification.upcomingEvent(
          id: '${event.id}_24h',
          userId: userId,
          eventId: event.id,
          eventTitle: event.title,
          eventDate: event.date,
          type: notification_model.NotificationType.reminder24h,
        ));
      } else if (timeUntilEvent.inHours == 1) {
        _notifications.add(notification_model.Notification.upcomingEvent(
          id: '${event.id}_1h',
          userId: userId,
          eventId: event.id,
          eventTitle: event.title,
          eventDate: event.date,
          type: notification_model.NotificationType.reminder1h,
        ));
      } else if (timeUntilEvent.inMinutes <= 30 && timeUntilEvent.inMinutes > 0) {
        _notifications.add(notification_model.Notification.upcomingEvent(
          id: '${event.id}_30min',
          userId: userId,
          eventId: event.id,
          eventTitle: event.title,
          eventDate: event.date,
          type: notification_model.NotificationType.reminder30min,
        ));
      }
    }

    // Sort notifications by creation time (newest first)
    _notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _markAsRead(String notificationId) {
    setState(() {
      final index = _notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _notifications[index] = notification_model.Notification(
          id: _notifications[index].id,
          userId: _notifications[index].userId,
          eventId: _notifications[index].eventId,
          eventTitle: _notifications[index].eventTitle,
          message: _notifications[index].message,
          eventDate: _notifications[index].eventDate,
          createdAt: _notifications[index].createdAt,
          isRead: true,
          type: _notifications[index].type,
        );
      }
    });
  }

  IconData _getNotificationIcon(notification_model.NotificationType type) {
    switch (type) {
      case notification_model.NotificationType.reminder24h:
        return Icons.schedule;
      case notification_model.NotificationType.reminder1h:
        return Icons.access_time;
      case notification_model.NotificationType.reminder30min:
        return Icons.timer;
      case notification_model.NotificationType.eventCreated:
        return Icons.event;
      default:
        throw UnimplementedError();
    }
  }

  Color _getNotificationColor(notification_model.NotificationType type) {
    switch (type) {
      case notification_model.NotificationType.reminder24h:
        return Colors.blue;
      case notification_model.NotificationType.reminder1h:
        return Colors.orange;
      case notification_model.NotificationType.reminder30min:
        return Colors.red;
      case notification_model.NotificationType.eventCreated:
        return Colors.green;
      default:
        throw UnimplementedError();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: const Color(0xFF5F2C82),
        actions: [
          if (_notifications.where((n) => !n.isRead).isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 16, top: 8),
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: Text(
                _notifications.where((n) => !n.isRead).length.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 80,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No notifications yet',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You\'ll receive reminders for events you\'re participating in',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    return Dismissible(
                      key: Key(notification.id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (direction) {
                        _markAsRead(notification.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              notification.isRead
                                  ? 'Notification already read'
                                  : 'Marked as read',
                            ),
                          ),
                        );
                      },
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: Colors.green,
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                        ),
                      ),
                      child: Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _getNotificationColor(notification.type).withOpacity(0.2),
                            child: Icon(
                              _getNotificationIcon(notification.type),
                              color: _getNotificationColor(notification.type),
                            ),
                          ),
                          title: Text(
                            notification.eventTitle,
                            style: TextStyle(
                              fontWeight: notification.isRead ? FontWeight.normal : FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(notification.message),
                              const SizedBox(height: 4),
                              Text(
                                'Event: ${notification.eventDate.toLocal().toString().split(' ')[0]} at ${notification.eventDate.toLocal().toString().split(' ')[1].substring(0, 5)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                          trailing: notification.isRead
                              ? null
                              : Container(
                                  width: 12,
                                  height: 12,
                                  decoration: const BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                          onTap: () {
                            if (!notification.isRead) {
                              _markAsRead(notification.id);
                            }
                            // Navigate to event details
                            Navigator.pushNamed(
                              context,
                              '/event_details',
                              arguments: notification.eventId,
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
