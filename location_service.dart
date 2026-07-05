import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import 'notification_service.dart';
import 'domain_api_service.dart';

class SavedLocation {
  final String name;
  final double latitude;
  final double longitude;
  final double radius;

  SavedLocation({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radius,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'radius': radius,
  };

  factory SavedLocation.fromJson(Map<String, dynamic> json) {
    return SavedLocation(
      name: json['name'],
      latitude: json['latitude'],
      longitude: json['longitude'],
      radius: json['radius'],
    );
  }
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  double? targetLat;
  double? targetLng;
  double radius = 100.0;
  bool isEnabled = false;
  String placeName = '';
  List<LatLng> pathHistory = [];
  List<SavedLocation> savedLocations = [];
  
  bool isSharing = false;
  String? shareCode;
  StreamSubscription<Position>? _trackingSubscription;
  
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> init() async {
    await NotificationService().init();
    await _loadSettings();
    await _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    targetLat = prefs.getDouble('targetLat');
    targetLng = prefs.getDouble('targetLng');
    radius = prefs.getDouble('radius') ?? 100.0;
    isEnabled = prefs.getBool('geofenceEnabled') ?? false;
    placeName = prefs.getString('placeName') ?? '';
    
    // Load saved locations
    final String? savedLocsJson = prefs.getString('savedLocations');
    if (savedLocsJson != null) {
      try {
        final List<dynamic> decoded = json.decode(savedLocsJson);
        savedLocations = decoded.map((e) => SavedLocation.fromJson(e)).toList();
      } catch (e) {
        debugPrint('Error loading saved locations: $e');
      }
    }
  }

  Future<Position?> getLastKnownPosition() async {
    return await Geolocator.getLastKnownPosition();
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  Future<void> saveGeofence(double lat, double lng, double rad, bool enabled, {String name = ''}) async {
    targetLat = lat;
    targetLng = lng;
    radius = rad;
    isEnabled = enabled;
    placeName = name;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('targetLat', lat);
    await prefs.setDouble('targetLng', lng);
    await prefs.setDouble('radius', rad);
    await prefs.setBool('geofenceEnabled', enabled);
    await prefs.setString('placeName', name);

    // Sync to domain
    DomainApiService.syncGeofence({
      'name': name,
      'latitude': lat,
      'longitude': lng,
      'radius': rad,
      'enabled': enabled,
    });
  }

  void checkGeofence(double lat, double lng) {
    pathHistory.add(LatLng(lat, lng));
    if (pathHistory.length > 500) pathHistory.removeAt(0);

    if (targetLat != null && targetLng != null && isEnabled) {
      double dist = calculateDistance(lat, lng, targetLat!, targetLng!);
      if (dist <= radius) {
         _triggerArrivalNotification();
      }
    }

    if (isSharing && shareCode != null) {
      _updateCloudLocation(lat, lng);
    }
  }

  bool _alreadyNotified = false;
  
  void _triggerArrivalNotification() {
    if (_alreadyNotified) return;
    _alreadyNotified = true;
    
    NotificationService().showNotification(
      "Reached Destination", 
      "You reached at the point on the map"
    );
    
    // Reset notification flag after some time so we can notify again next time
    Future.delayed(const Duration(minutes: 5), () {
      _alreadyNotified = false;
    });
  }

  Future<void> addSavedLocation(String name, double lat, double lng, double rad) async {
    final newLoc = SavedLocation(name: name, latitude: lat, longitude: lng, radius: rad);
    savedLocations.add(newLoc);
    await _saveLocationsToPrefs();
    
    // Sync to domain
    DomainApiService.syncGeofence({
      ...newLoc.toJson(),
      'enabled': true,
    });
  }
  
  Future<void> deleteSavedLocation(int index) async {
    savedLocations.removeAt(index);
    await _saveLocationsToPrefs();
  }

  Future<void> _saveLocationsToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = json.encode(savedLocations.map((e) => e.toJson()).toList());
    await prefs.setString('savedLocations', encoded);
  }

  // --- Sharing / Live Tracking ---

  Future<void> startSharing(String code) async {
    isSharing = true;
    shareCode = code;
    // Initial write
    final pos = await Geolocator.getCurrentPosition();
    await _updateCloudLocation(pos.latitude, pos.longitude);
  }

  Future<void> stopSharing() async {
    if (shareCode != null) {
       await _firestore.collection('geofence_shares').doc(shareCode).delete();
    }
    isSharing = false;
    shareCode = null;
  }

  Future<void> _updateCloudLocation(double lat, double lng) async {
    if (shareCode == null) return;
    
    bool isArrived = false;
    double? stepsRemaining;
    
    if (targetLat != null && targetLng != null) {
      double dist = calculateDistance(lat, lng, targetLat!, targetLng!);
      if (dist <= radius) isArrived = true;
      stepsRemaining = dist / 0.75; // Approx step length
    }

    await _firestore.collection('geofence_shares').doc(shareCode).set({
      'currentLat': lat,
      'currentLng': lng,
      'timestamp': FieldValue.serverTimestamp(),
      'targetName': placeName,
      'isArrived': isArrived,
      'stepsRemaining': stepsRemaining?.toInt(),
    });
  }

  void listenToCode(String code, Function(Map<String, dynamic>) onUpdate) {
    _firestore.collection('geofence_shares').doc(code).snapshots().listen((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        onUpdate(snapshot.data()!);
      }
    });
  }
}
