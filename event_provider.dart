import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import '../models/event.dart';
import '../services/domain_api_service.dart';
import '../services/notification_service.dart'; // Import NotificationService
import 'auth_provider.dart';

class EventProvider with ChangeNotifier {
  final DatabaseReference _database = FirebaseDatabase.instance.ref('events');
  final AuthProvider authProvider;
  List<Event> _events = [];
  final Set<String> _knownEventIds = {}; // Track known events for notifications
  bool _useFirebase = true; // Flag to switch between Firebase and local storage
  StreamSubscription<DatabaseEvent>? _eventsSubscription;
  Timer? _domainPollingTimer; // Timer for domain polling

  List<Event> get events => _events;

  EventProvider({required this.authProvider}) {
    _setupAuthListener();
  }

  void _setupAuthListener() {
    authProvider.addListener(_onAuthChanged);
    _onAuthChanged(); // Check initial state
  }

  Future<void> _onAuthChanged() async {
    if (authProvider.user != null) {
      // Load from local storage FIRST for instant UI
      await _loadEventsFromLocalStorage();
      notifyListeners(); 
      
      // Then sync with Firebase
      _loadEventsFromRealtimeDatabase();
    } else {
      _eventsSubscription?.cancel();
      _eventsSubscription = null;
      await _loadEventsFromLocalStorage();
      notifyListeners();
    }
  }

  Future<void> _loadEventsFromLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final eventsData = prefs.getString('events_data');
      if (eventsData != null) {
        final eventsList = json.decode(eventsData) as List;
        _events = eventsList.map((eventMap) => Event.fromJson(eventMap)).toList();
        
        // Populate known IDs from local storage to avoid re-notifying
        for (var e in _events) {
          _knownEventIds.add(e.id);
        }

        _events.sort((a, b) => b.id.compareTo(a.id)); // Sort by ID descending (most recent first)
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _saveEventsToLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final eventsData = json.encode(_events.map((event) => event.toJson()).toList());
      await prefs.setString('events_data', eventsData);
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _loadEventsFromRealtimeDatabase() async {
    try {
      _eventsSubscription?.cancel(); // Cancel any existing subscription
      _eventsSubscription = _database.onValue.listen((event) async {
        if (event.snapshot.value != null) {
          Map<dynamic, dynamic> data = event.snapshot.value as Map<dynamic, dynamic>;
          
          // Create a temporary map for easier ID lookup and merging
          Map<String, Event> incomingEvents = {};
          
          data.forEach((key, value) {
             incomingEvents[key.toString()] = Event.fromMap(key.toString(), Map<String, dynamic>.from(value));
          });

          // Check for new events and notify
          for (var event in incomingEvents.values) {
            if (!_knownEventIds.contains(event.id)) {
              // Only notify if we already have some known events (prevent first-load spam)
              // OR if local storage was empty (first install/clear data) we might not want to spam.
              // Logic: If _knownEventIds is NOT empty, this is a *new* update.
              if (_knownEventIds.isNotEmpty) {
                 NotificationService().showNotification(
                   'New Event Added',
                   'New event "${event.title}" has been added!',
                 );
              }
              _knownEventIds.add(event.id);
            }
          }

          // Trust Firebase data for the list of events to handle deletions correctly
          _events = incomingEvents.values.toList();
        } else {
          // Fallback to domain API if Firebase is empty
          final domainEvents = await DomainApiService.fetchEvents();
          if (domainEvents.isNotEmpty) {
            _events = domainEvents;
          }
        }
        
        _events.sort((a, b) => b.id.compareTo(a.id)); // Sort: Most recent first
        _saveEventsToLocalStorage();
        notifyListeners();
      }, onError: (error) {
         // Error handled by domain polling below
      });

      // Start Domain Polling (1 second interval) as backup/primary
      _domainPollingTimer?.cancel();
      _domainPollingTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
         try {
           final domainEvents = await DomainApiService.fetchEvents();
           if (domainEvents.isNotEmpty) {
             bool hasChanges = false;
             
             // 1. Sync additions and updates
             for (var event in domainEvents) {
               // Security check: If we are using Firebase, we trust Firebase more.
               // If an event exists in Domain but not in Firebase (and we are connected),
               // it might be a deleted event not yet removed from Domain.
               
               if (!_knownEventIds.contains(event.id)) {
                 if (_knownEventIds.isNotEmpty) {
                    NotificationService().showNotification(
                      'New Event Added',
                      'New event "${event.title}" has been added!',
                    );
                 }
                 _knownEventIds.add(event.id);
                 _events.add(event);
                 hasChanges = true;
               } else {
                 // Check if it's an update
                 final index = _events.indexWhere((e) => e.id == event.id);
                 if (index != -1) {
                    // Update if it's different (simplified check: any field change)
                    // For now, we trust the domain list if it refreshed.
                 }
               }
             }

             // 2. Optional: Sync deletions FROM domain (if event is in _events but not in domainEvents)
             // We only do this if domainEvents is a full list.
             // _events.removeWhere((local) => !domainEvents.any((remote) => remote.id == local.id));

             if (hasChanges) {
               _events.sort((a, b) => b.id.compareTo(a.id));
               _saveEventsToLocalStorage();
               notifyListeners();
             }
           }
         } catch (e) {
           // debugPrint('Domain Event Poll Error: $e');
         }
      });
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> addEvent(Event event) async {
    if (_useFirebase) {
      try {
        DatabaseReference newEventRef = _database.push();
        String uniqueId = newEventRef.key!;
        Event newEvent = event.copyWith(id: uniqueId);
        await newEventRef.set(newEvent.toMap());
        
        // Sync to personal domain
        DomainApiService.syncEvent(newEvent);
        
        // Optimistic UI update: Only add if not already present (listener might be faster)
        if (!_events.any((e) => e.id == uniqueId)) {
          _events.insert(0, newEvent); // Add to TOP
          notifyListeners();
        }
        // Let the StreamSubscription handle any further synchronization
      } catch (e) {
        // Fallback to local storage if Firebase fails
        String uniqueId = DateTime.now().millisecondsSinceEpoch.toString();
        Event newEvent = event.copyWith(id: uniqueId);
        _events.add(newEvent);
        _saveEventsToLocalStorage();
        notifyListeners();
      }
    } else {
      // Generate a unique ID for local storage
      String uniqueId = DateTime.now().millisecondsSinceEpoch.toString();
      Event newEvent = event.copyWith(id: uniqueId);
      _events.add(newEvent);
      _saveEventsToLocalStorage();
      notifyListeners();
    }
  }

  Future<void> updateEvent(Event updatedEvent) async {
    // Optimistic UI update
    final index = _events.indexWhere((event) => event.id == updatedEvent.id);
    if (index != -1) {
      _events[index] = updatedEvent;
      notifyListeners();
    }

    try {
      if (_useFirebase) {
        await _database.child(updatedEvent.id).update(updatedEvent.toMap());
        DomainApiService.syncEvent(updatedEvent); // Sync to domain
      } else {
        _saveEventsToLocalStorage();
      }
    } catch (e) {
      // Revert if needed? Or just let the stream sync it back
      _saveEventsToLocalStorage(); 
      throw Exception('Failed to update event');
    }
  }

  Future<void> deleteEvent(String eventId) async {
    // Optimistic UI update
    _events.removeWhere((event) => event.id == eventId);
    _saveEventsToLocalStorage();
    notifyListeners();

    try {
      if (_useFirebase) {
        await _database.child(eventId).remove();
        DomainApiService.deleteEvent(eventId); // Sync deletion to domain
      }
    } catch (e) {
      // Handle error silently, local is already updated
    }
  }

  Event? getEventById(String eventId) {
    return _events.firstWhere((event) => event.id == eventId);
  }

  List<Event> getEventsByCategory(String category) {
    return _events.where((event) => event.category == category).toList();
  }

  List<Event> getUpcomingEvents() {
    final now = DateTime.now();
    return _events.where((event) => event.date.isAfter(now)).toList();
  }

  Future<void> participateInEvent(String eventId, String userId) async {
    try {
      if (_useFirebase) {
        // Get current data from Realtime Database
        DataSnapshot snapshot = await _database.child(eventId).get();
        if (snapshot.exists) {
          Map<String, dynamic> data = Map<String, dynamic>.from(snapshot.value as Map);
          List<String> participants = List<String>.from(data['participants'] ?? []);
          if (!participants.contains(userId)) {
            participants.add(userId);
            data['participants'] = participants;
            await _database.child(eventId).update(data);
            // Immediately update local list for instant UI update
            final index = _events.indexWhere((event) => event.id == eventId);
            if (index != -1) {
              _events[index].participants.add(userId);
              notifyListeners();
            }
            // Let the StreamSubscription handle any further synchronization
          }
        }
      } else {
        final index = _events.indexWhere((event) => event.id == eventId);
        if (index != -1) {
          if (!_events[index].participants.contains(userId)) {
            _events[index].participants.add(userId);
            notifyListeners();
            _saveEventsToLocalStorage();
          }
        }
      }
    } catch (e) {
      // Fallback to local storage if Firebase fails
      final index = _events.indexWhere((event) => event.id == eventId);
      if (index != -1) {
        if (!_events[index].participants.contains(userId)) {
          _events[index].participants.add(userId);
          notifyListeners();
          _saveEventsToLocalStorage();
        }
      }
      // Do not throw exception to avoid UI errors
    }
  }

  Future<void> submitFeedback(String eventId, String userId, String rating) async {
    try {
      if (_useFirebase) {
        // Get current data from Realtime Database
        DataSnapshot snapshot = await _database.child(eventId).get();
        if (snapshot.exists) {
          Map<String, dynamic> data = Map<String, dynamic>.from(snapshot.value as Map);
          Map<String, String> feedback = Map<String, String>.from(data['feedback'] ?? {});
          feedback[userId] = rating;
          data['feedback'] = feedback;
          await _database.child(eventId).update(data);
          // Immediately update local list for instant UI update
          final index = _events.indexWhere((event) => event.id == eventId);
          if (index != -1) {
            _events[index].feedback[userId] = rating;
            notifyListeners();
          }
          // Let the StreamSubscription handle any further synchronization
        }
      } else {
        final index = _events.indexWhere((event) => event.id == eventId);
        if (index != -1) {
          _events[index].feedback[userId] = rating;
          notifyListeners();
        }
      }
    } catch (e) {
      throw Exception('Failed to submit feedback');
    }
  }

  Future<void> submitActivityPreference(String eventId, String userId, List<String> activities) async {
    try {
      if (_useFirebase) {
        // Get current data from Realtime Database
        DataSnapshot snapshot = await _database.child(eventId).get();
        if (snapshot.exists) {
          Map<String, dynamic> data = Map<String, dynamic>.from(snapshot.value as Map);
          List<String> participants = List<String>.from(data['participants'] ?? []);
          Map<String, List<String>> activityPreferences = (data['activityPreferences'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(key, List<String>.from(value ?? [])),
          ) ?? {};
          if (activities.isNotEmpty) {
            if (!participants.contains(userId)) {
              participants.add(userId);
            }
          } else {
            participants.remove(userId);
          }
          activityPreferences[userId] = activities;
          data['participants'] = participants;
          data['activityPreferences'] = activityPreferences;
          await _database.child(eventId).update(data);
          // Immediately update local list for instant UI update
          final index = _events.indexWhere((event) => event.id == eventId);
          if (index != -1) {
            if (activities.isNotEmpty) {
              if (!_events[index].participants.contains(userId)) {
                _events[index].participants.add(userId);
              }
            } else {
              _events[index].participants.remove(userId);
            }
            _events[index].activityPreferences[userId] = activities;
            notifyListeners();
            _saveEventsToLocalStorage(); // Save to local storage for persistence
          }
          // Let the StreamSubscription handle any further synchronization
        }
      } else {
        final index = _events.indexWhere((event) => event.id == eventId);
        if (index != -1) {
          if (activities.isNotEmpty) {
            if (!_events[index].participants.contains(userId)) {
              _events[index].participants.add(userId);
            }
          } else {
            _events[index].participants.remove(userId);
          }
          _events[index].activityPreferences[userId] = activities;
          notifyListeners();
        }
      }
    } catch (e) {
      // Update local storage even if Firebase fails
      final index = _events.indexWhere((event) => event.id == eventId);
      if (index != -1) {
        if (activities.isNotEmpty) {
          if (!_events[index].participants.contains(userId)) {
            _events[index].participants.add(userId);
          }
        } else {
          _events[index].participants.remove(userId);
        }
        _events[index].activityPreferences[userId] = activities;
        notifyListeners();
        _saveEventsToLocalStorage();
      }
      // Do not throw exception to avoid UI errors
    }
  }

  Future<void> checkAndSendNotifications() async {
    // Placeholder for notification logic
    notifyListeners();
  }

  @override
  void dispose() {
    _eventsSubscription?.cancel();
    _domainPollingTimer?.cancel();
    authProvider.removeListener(_onAuthChanged);
    super.dispose();
  }
}
