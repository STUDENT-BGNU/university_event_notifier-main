import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';
import '../models/event_request.dart';
import '../models/chat_request.dart';
import '../models/participation_request.dart';

class RequestStatusWatcher extends StatefulWidget {
  final Widget child;
  const RequestStatusWatcher({super.key, required this.child});

  @override
  State<RequestStatusWatcher> createState() => _RequestStatusWatcherState();
}

class _RequestStatusWatcherState extends State<RequestStatusWatcher> {
  StreamSubscription? _eventSub;
  StreamSubscription? _chatSub;
  StreamSubscription? _participationSub;
  
  // Track known statuses to notify only on changes
  final Map<String, String> _lastStatuses = {};
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _indexInitialStats();
      _setupListeners();
    });
  }

  void _indexInitialStats() async {
    // We don't want to notify for existing statuses when the app first starts.
    // We only notify for CHANGES that happen while the app is running.
    // BUT the user said "foran notification jaye", so if it was pending and became approved, we notify.
    // To handle "it became approved while app was closed", we might need local persistent state, 
    // but for now, we'll focus on real-time while app is open as a first step.
    _isFirstLoad = true;
  }

  void _setupListeners() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isLoggedIn || auth.user == null) return;
    
    final email = auth.user!.email;

    _eventSub = AdminService.getMergedUserEventRequests(email).listen((list) {
      for (var req in list) {
        // Use content key to track status across ID changes (Local -> Remote)
        String key = "event_${req.registrationNumber}_${req.message.trim().toLowerCase()}";
        _checkAndNotify(key, req.status, 'Event Request', 'Event Request');
      }
      _isFirstLoad = false;
    });

    _chatSub = AdminService.getMergedUserChatRequests(email).listen((list) {
      for (var req in list) {
        String key = "chat"; // User usually only has one active chat request flow
        _checkAndNotify(key, req.status, 'Chat Request', 'Chat Access');
      }
      _isFirstLoad = false;
    });

    _participationSub = AdminService.getMergedUserParticipationRequests(email).listen((list) {
      for (var req in list) {
        String key = "part_${req.eventId}";
        _checkAndNotify(key, req.status, 'Participation Request', req.eventTitle);
      }
      _isFirstLoad = false;
    });
  }

  void _checkAndNotify(String key, String currentStatus, String type, String title) {
    final oldStatus = _lastStatuses[key];
    
    // Only notify if:
    // 1. It's not the first load
    // 2. The status changed
    // 3. The new status is NOT 'pending'
    if (!_isFirstLoad && oldStatus != null && oldStatus != currentStatus) {
      if (currentStatus.toLowerCase() == 'approved' || 
          currentStatus.toLowerCase() == 'accepted' || 
          currentStatus.toLowerCase() == 'rejected') {
        
        NotificationService().showNotification(
          'Request $currentStatus',
          'Your $type for "$title" has been ${currentStatus.toLowerCase()}.'
        );
      }
    }
    
    _lastStatuses[key] = currentStatus;
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _chatSub?.cancel();
    _participationSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
