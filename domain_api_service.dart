import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/user.dart';
import '../models/event.dart';
import '../models/participation_request.dart';
import '../models/event_request.dart';
import '../models/chat_request.dart';

class DomainApiService {
  static const String _baseUrl = 'https://noreen.ahmeii.online/documents/sync_data.php';

  static Future<void> syncUser(AppUser user) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'type': 'users',
          ...user.toJson(),
        }),
      );
      if (response.statusCode != 200) {
        print('Failed to sync user to domain: ${response.body}');
      }
    } catch (e) {
      print('Error syncing user to domain: $e');
    }
  }

  static Future<void> syncEvent(Event event) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'type': 'events',
          ...event.toJson(),
        }),
      );
      if (response.statusCode != 200) {
        print('Failed to sync event to domain: ${response.body}');
      }
    } catch (e) {
      print('Error syncing event to domain: $e');
    }
  }

  static Future<void> deleteEvent(String eventId) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'type': 'delete_event',
          'id': eventId,
        }),
      );
      if (response.statusCode != 200) {
        print('Failed to delete event from domain: ${response.body}');
      }
    } catch (e) {
      print('Error deleting event from domain: $e');
    }
  }

  static Future<void> syncGeofence(Map<String, dynamic> geofenceData) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'type': 'geofences',
          ...geofenceData,
        }),
      );
      if (response.statusCode != 200) {
        print('Failed to sync geofence to domain: ${response.body}');
      }
    } catch (e) {
      print('Error syncing geofence to domain: $e');
    }
  }

  static Future<void> syncChatRequest(Map<String, dynamic> data) async {
    await _syncToDomain(data, 'chat_requests');
  }

  static Future<void> syncEventRequest(Map<String, dynamic> data) async {
    await _syncToDomain(data, 'event_requests');
  }

  static Future<void> syncParticipationRequest(Map<String, dynamic> data) async {
    await _syncToDomain(data, 'participation_requests');
  }

  static Future<void> syncFeedback(Map<String, dynamic> data) async {
    await _syncToDomain(data, 'feedbacks');
  }

  static Future<void> _syncToDomain(Map<String, dynamic> data, String type) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'type': type,
          ...data,
        }),
      ).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        print('Failed to sync $type to domain: ${response.body}');
      }
    } catch (e) {
      print('Error syncing $type to domain: $e');
    }
  }

  // ===== FETCH METHODS (Reading from Domain) =====

  static Future<List<Event>> fetchEvents() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl?type=events')).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => Event.fromJson(json)).toList();
      }
    } catch (e) {
      print('Error fetching events from domain: $e');
    }
    return [];
  }

  static Future<List<ParticipationRequest>> fetchParticipationRequests() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl?type=participation_requests')).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => ParticipationRequest.fromJson(json)).toList();
      }
    } catch (e) {
      print('Error fetching participations from domain: $e');
    }
    return [];
  }

  static Future<List<EventRequest>> fetchEventRequests() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl?type=event_requests')).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => EventRequest.fromJson(json)).toList();
      }
    } catch (e) {
      print('Error fetching event requests from domain: $e');
    }
    return [];
  }

  static Future<List<ChatRequest>> fetchChatRequests() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl?type=chat_requests')).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((json) => ChatRequest.fromJson(json)).toList();
      }
    } catch (e) {
      print('Error fetching chat requests from domain: $e');
    }
    return [];
  }
}
