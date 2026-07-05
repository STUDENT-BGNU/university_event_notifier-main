import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../services/location_service.dart';
import '../providers/theme_provider.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/notification_service.dart';

class GeoFenceScreen extends StatefulWidget {
  const GeoFenceScreen({super.key});

  @override
  State<GeoFenceScreen> createState() => _GeoFenceScreenState();
}

class _GeoFenceScreenState extends State<GeoFenceScreen> {
  final LocationService _locationService = LocationService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final MapController _mapController = MapController();
  
  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;
  double? _distance;
  bool _isLoading = true;
  bool _isSaving = false;
  
  // Geofence settings
  double? _targetLat;
  double? _targetLng;
  double _radius = 100.0;

  bool _geofenceEnabled = false;

  // Map Layer Settings
  String _currentMapUrl = '';
  List<String> _currentSubdomains = [];
  String _currentMapName = 'Default';
  double _maxNativeZoom = 19.0;
  List<LatLng> _breadcrumbTrail = [];
  LatLng? _friendLocation;
  String _friendStatus = '';
  Map<String, dynamic>? _friendData;
  bool _friendArrivedNotified = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _searchController.dispose();
    _nameController.dispose();
    _mapController.dispose(); 
    super.dispose();
  }

  Future<void> _initializeData() async {
    await _locationService.init();
    
    // Load saved geofence settings immediately
    if (mounted) {
      setState(() {
        _targetLat = _locationService.targetLat;
        _targetLng = _locationService.targetLng;
        _radius = _locationService.radius;
        _geofenceEnabled = _locationService.isEnabled;
        _nameController.text = _locationService.placeName;
        // Don't wait for GPS to show the screen
        _isLoading = false; 
      });
    }
    
    // Zoom to target if exists immediately
    if (_targetLat != null && _targetLng != null) {
       Future.delayed(const Duration(milliseconds: 100), () {
         if (mounted) _mapController.move(LatLng(_targetLat!, _targetLng!), 15);
       });
    }
    
    // Try to get cached location for faster marker placement
    final cachedPos = await _locationService.getLastKnownPosition();
    if (cachedPos != null && mounted) {
      setState(() {
        _currentPosition = cachedPos;
        if (_targetLat != null && _targetLng != null) {
          _distance = _locationService.calculateDistance(
            cachedPos.latitude,
            cachedPos.longitude,
            _targetLat!,
            _targetLng!,
          );
        }
      });
      // Zoom to current if no target
      if (_targetLat == null) {
        _mapController.move(LatLng(cachedPos.latitude, cachedPos.longitude), 15);
      }
    }

    // Get fresh location in background (non-blocking)
    _startLocationStream();
  }

  void _startLocationStream() {
    _positionSubscription?.cancel();
    
    // Use professional-grade accuracy and frequency for instant detection
    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0, // Catch every subtle movement
        intervalDuration: const Duration(milliseconds: 500), // Update multiple times per second
      ),
    ).listen((Position position) {
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _breadcrumbTrail = List.from(_locationService.pathHistory);
          if (_targetLat != null && _targetLng != null) {
            _distance = _locationService.calculateDistance(
              position.latitude,
              position.longitude,
              _targetLat!,
              _targetLng!,
            );
          }
        });
        
        // Update service check
        _locationService.checkGeofence(position.latitude, position.longitude);
        
        // If sharing, update cloud
        if (_locationService.isSharing) {
           // We can call this via a debouncer if needed, but for now simple sync
        }
      }
    });
  }

  Future<void> _onMapTap(TapPosition tapPosition, LatLng point) async {
    setState(() {
      _targetLat = point.latitude;
      _targetLng = point.longitude;
      _geofenceEnabled = true;
      _nameController.text = "Selected Point"; // Instant name feedback
      
      // Instant distance calculation
      if (_currentPosition != null) {
        _distance = _locationService.calculateDistance(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
          point.latitude,
          point.longitude,
        );
      }
    });

    // Instant Map Pan
    _mapController.move(point, 16);
    
    // Proactive Service Update (trigger alerts immediately)
    await _locationService.saveGeofence(
      point.latitude,
      point.longitude,
      _radius,
      true,
      name: "Selected Point",
    );
    
    // Try to reverse geocode to get a better name in background
    try {
      final response = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/reverse?format=json&lat=${point.latitude}&lon=${point.longitude}&zoom=18&addressdetails=1'),
        headers: {'User-Agent': 'FitnessApp/1.0'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? road = data['address']?['road'];
        final String? amenity = data['address']?['amenity'];
        final String? building = data['address']?['building'];
        
        final String autoName = amenity ?? building ?? road ?? 'Point on Map';
        
        if (mounted) {
          setState(() {
            _nameController.text = autoName;
          });
        }
        
        // Update service with final name
        await _locationService.saveGeofence(
          point.latitude,
          point.longitude,
          _radius,
          true,
          name: autoName,
        );
      }
    } catch (e) {
      debugPrint('Reverse geocode error: $e');
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Destination set! 📍'),
          backgroundColor: Colors.indigo,
          duration: Duration(seconds: 1),
        ),
      );
    }
  }
  
  Future<void> _setTargetToCurrent() async {
      if (_currentPosition == null) return;
      
      // Animate map
      _mapController.move(LatLng(_currentPosition!.latitude, _currentPosition!.longitude), 16);
      
      // Update state logic
      await _onMapTap(
          TapPosition(Offset.zero, Offset.zero), // Mock tap
          LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
      );
  }

  Future<void> _toggleGeofence(bool value) async {
    if (_targetLat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set a location on the map first.')),
      );
      return;
    }

    setState(() => _geofenceEnabled = value);
    await _locationService.saveGeofence(_targetLat!, _targetLng!, _radius, value, name: _nameController.text);
  }

  Future<void> _searchPlaces(String query) async {
    if (query.isEmpty) return;
    
    // Nominatim Search API
    final url = Uri.parse('https://nominatim.openstreetmap.org/search?q=$query&format=json&limit=1');
    
    try {
      final response = await http.get(
        url,
        headers: {'User-Agent': 'com.example.fitness'}, // Required by Nominatim
      );

      if (response.statusCode == 200) {
        final List data = json.decode(response.body);
        if (data.isNotEmpty) {
          final lat = double.parse(data[0]['lat']);
          final lon = double.parse(data[0]['lon']);
          final String fullName = data[0]['display_name'] ?? '';
          final String shortName = fullName.split(',')[0];
          
          setState(() {
            _nameController.text = shortName;
            _targetLat = lat;
            _targetLng = lon;
            _geofenceEnabled = true;
          });

          _mapController.move(LatLng(lat, lon), 15);
          
          await _locationService.saveGeofence(
            lat,
            lon,
            _radius,
            true,
            name: shortName,
          );

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Destination set to: $shortName 📍')),
            );
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
             const SnackBar(content: Text('Place not found')),
          );
        }
      }
    } catch (e) {
      debugPrint('Search error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(content: Text('Error searching place')),
      );
    }
  }
  
  Future<void> _openExternalMap() async {
    if (_targetLat == null || _targetLng == null) return;
    
    // Create query string
    final Uri googleMapsUrl = Uri.parse('https://www.google.com/maps/search/?api=1&query=$_targetLat,$_targetLng');

    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
      } else {
         ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text('Could not open maps.')),
         );
      }
    } catch (e) {
      debugPrint('Error launching map: $e');
    }
  }

  void _showLayerSwitcher() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final isDark = themeProvider.isDarkMode;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: themeProvider.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Map Layers", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.map, color: Colors.blue),
                title: const Text("Standard"),
                trailing: _currentMapName == 'Standard' ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () {
                  setState(() {
                    _currentMapUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
                    _currentSubdomains = ['a', 'b', 'c'];
                    _currentMapName = 'Standard';
                    _maxNativeZoom = 19.0;
                  });
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.dark_mode, color: Colors.indigo),
                title: Text("Dark Mode Tiles", style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
                trailing: _currentMapName == 'Dark' ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () {
                  setState(() {
                    _currentMapUrl = 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png';
                    _currentSubdomains = ['a', 'b', 'c', 'd'];
                    _currentMapName = 'Dark';
                    _maxNativeZoom = 20.0;
                  });
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.landscape, color: Colors.green),
                title: const Text("Topography (Google)"),
                trailing: _currentMapName == 'Topography' ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () {
                   setState(() {
                     _currentMapUrl = 'https://{s}.google.com/vt/lyrs=p&x={x}&y={y}&z={z}';
                     _currentSubdomains = ['mt0', 'mt1', 'mt2', 'mt3'];
                     _currentMapName = 'Topography';
                     _maxNativeZoom = 20.0;
                   });
                   Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.satellite_alt, color: Colors.orange),
                title: Text("Satellite (ESRI)", style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
                trailing: _currentMapName == 'Satellite' ? const Icon(Icons.check, color: Colors.green) : null,
                onTap: () {
                    setState(() {
                      _currentMapUrl = 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
                      _currentSubdomains = [];
                      _currentMapName = 'Satellite';
                      _maxNativeZoom = 18.0;
                    });
                    Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;

    // Set map tiles based on theme if not manually overridden
    if (_currentMapName == 'Default') {
      if (isDark) {
        _currentMapUrl = 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png';
        _currentSubdomains = ['a', 'b', 'c', 'd'];
        _maxNativeZoom = 20.0;
      } else {
        _currentMapUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
        _currentSubdomains = ['a', 'b', 'c'];
        _maxNativeZoom = 19.0;
      }
    }

    bool isSafe = _distance == null || (_distance != null && _distance! <= _radius);
    // If geofence is disabled, or no target set, show neutral state
    if (!_geofenceEnabled || _targetLat == null) isSafe = false;

    // Center point for map
    final LatLng center = _currentPosition != null 
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : const LatLng(0, 0);

    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      resizeToAvoidBottomInset: false, // Prevent map resize on keyboard
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text('Live Geo Fence', style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
        backgroundColor: themeProvider.cardColor.withOpacity(0.9),
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_location, color: Colors.blue),
            tooltip: "Share Geofence",
            onPressed: _showShareDialog,
          ),
          if (_targetLat != null)
            IconButton(
              icon: const Icon(Icons.directions, color: Colors.blue),
              onPressed: _openExternalMap,
            )
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : Stack(
            children: [
              // Map Layer
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _targetLat != null ? LatLng(_targetLat!, _targetLng!) : center,
                  initialZoom: 15.0,
                  onTap: _onMapTap,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: _currentMapUrl,
                    userAgentPackageName: 'com.example.fitness',
                    subdomains: _currentSubdomains,
                    maxNativeZoom: _maxNativeZoom.toInt(),
                    maxZoom: 22, // Allow zooming in deeply (it will stretch tiles)
                  ),
                  
                  // Breadcrumb Trail (Polyline)
                  if (_breadcrumbTrail.isNotEmpty)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _breadcrumbTrail,
                          strokeWidth: 4.0,
                          color: Colors.blue.withOpacity(0.5),
                        ),
                      ],
                    ),

                  // Radius Circle
                  if (_targetLat != null && _targetLng != null && _geofenceEnabled)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: LatLng(_targetLat!, _targetLng!),
                          radius: _radius,
                          useRadiusInMeter: true,
                          color: Colors.indigo.withOpacity(0.1),
                          borderColor: Colors.indigo.withOpacity(0.3),
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  
                  MarkerLayer(
                    markers: [
                      // User Current Location
                      if (_currentPosition != null)
                        Marker(
                          point: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                          width: 60,
                          height: 60,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                               Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Transform.rotate(
                                angle: (_currentPosition?.heading ?? 0) * (3.14159 / 180),
                                child: const Icon(Icons.navigation, color: Colors.blue, size: 30),
                              ),
                            ],
                          ),
                        ),
                      
                      // Friend Location
                      if (_friendLocation != null)
                        Marker(
                          point: _friendLocation!,
                          width: 60,
                          height: 60,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text("Friend", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                              const Icon(Icons.person_pin_circle, color: Colors.orange, size: 40),
                            ],
                          ),
                        ),
                        
                      // Target Geofence Center
                      if (_targetLat != null && _targetLng != null)
                        Marker(
                          point: LatLng(_targetLat!, _targetLng!),
                          width: 100,
                          height: 100,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                                ),
                                child: Text(
                                  _nameController.text.isNotEmpty ? _nameController.text : 'Target',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Icon(Icons.flag_rounded, color: Colors.redAccent, size: 45),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              
              // Search Bar (Top Overlay)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: themeProvider.cardColor.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.white.withOpacity(0.5)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: TextField(
                         controller: _searchController,
                         textInputAction: TextInputAction.search,
                         onSubmitted: _searchPlaces,
                          decoration: InputDecoration(
                            hintText: "Search location...",
                            hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.indigo.withOpacity(0.4)),
                            prefixIcon: Icon(Icons.search_rounded, color: isDark ? Colors.blueAccent : Colors.indigo),
                            suffixIcon: _searchController.text.isNotEmpty 
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, color: Colors.grey),
                                  onPressed: () => setState(() => _searchController.clear()),
                                )
                              : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                          ),
                          style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                      ),
                    ),
                  ),
                ),
              ),

              // Status Badge (Below Search Bar)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 80), // Pushed down below search bar
                    child: _targetLat != null && _geofenceEnabled
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            decoration: BoxDecoration(
                              color: isSafe ? Colors.green.withOpacity(0.95) : Colors.orange.withOpacity(0.95),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(isSafe ? Icons.check_circle : Icons.directions_run, color: Colors.white),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isSafe ? "Reached ${_nameController.text}!" : "${_distance?.toStringAsFixed(0) ?? '?'}m to ${_nameController.text}",
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                    ),
                                    if (!isSafe && _distance != null)
                                      Text(
                                        "~${(_distance! / 0.75).round()} steps remaining",
                                        style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),


              SafeArea(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FloatingActionButton.small(
                          heroTag: "layers_btn",
                          backgroundColor: themeProvider.cardColor,
                          onPressed: _showLayerSwitcher,
                          child: Icon(Icons.layers, color: isDark ? Colors.white : Colors.black87),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: "gps_btn",
                          backgroundColor: themeProvider.cardColor,
                          onPressed: _setTargetToCurrent,
                          child: const Icon(Icons.my_location, color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Friend Tracking Status Card (Middle Overlay)
              if (_friendLocation != null && _friendData != null)
                Positioned(
                  top: 100,
                  left: 20,
                  right: 20,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        )
                      ],
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Colors.white24,
                          child: Icon(Icons.person_pin_circle_rounded, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text("TRACKING FRIEND LIVE", style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                              Text(_friendStatus, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                              if (_friendData!['stepsRemaining'] != null)
                                Text("~${_friendData!['stepsRemaining']} steps remaining", 
                                  style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                          child: const Text("LIVE", style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                ),

              // Bottom Control Panel
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: themeProvider.cardColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: isDark ? Colors.white12 : Colors.white.withOpacity(0.5)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.3 : 0.1),
                        blurRadius: 20,
                        spreadRadius: 5,
                        offset: const Offset(0, 10),
                      )
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_locationService.isSharing)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.wifi_tethering, color: Colors.green, size: 16),
                                const SizedBox(width: 4),
                                Text("Live Sharing: ${_locationService.shareCode}", 
                                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
                              ],
                            ),
                          ),
                        // Target Name and Toggle
                        Row(
                          children: [
                             Expanded(
                               child: TextField(
                                 controller: _nameController,
                                 style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                                 decoration: InputDecoration(
                                   hintText: 'Target Name (e.g. Work)',
                                   hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey),
                                   prefixIcon: const Icon(Icons.place_rounded, color: Colors.indigo),
                                   border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                                   filled: true,
                                   fillColor: isDark ? Colors.white10 : Colors.grey[100]?.withOpacity(0.5),
                                   contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                                 ),
                                 onChanged: (val) {
                                    if (_targetLat != null) {
                                       _locationService.saveGeofence(_targetLat!, _targetLng!, _radius, _geofenceEnabled, name: val);
                                    }
                                 },
                               ),
                             ),
                             const SizedBox(width: 8),
                             Column(
                               children: [
                                 Text(_geofenceEnabled ? "ACTIVE" : "OFF", 
                                   style: TextStyle(fontSize: 10, color: _geofenceEnabled ? Colors.green : (isDark ? Colors.white38 : Colors.grey), fontWeight: FontWeight.bold)),
                                 Transform.scale(
                                   scale: 0.9,
                                   child: Switch(
                                     value: _geofenceEnabled,
                                     onChanged: _toggleGeofence,
                                     activeColor: Colors.indigo,
                                   ),
                                 ),
                               ],
                             )
                          ],
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Radius Slider
                        Row(
                          children: [
                            const Icon(Icons.expand_circle_down_outlined, color: Colors.grey, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: Colors.indigo,
                                  thumbColor: Colors.indigo,
                                  overlayColor: Colors.indigo.withOpacity(0.2),
                                ),
                                child: Slider(
                                  value: _radius,
                                  min: 50,
                                  max: 2000,
                                  divisions: 39,
                                  label: '${_radius.round()}m',
                                   onChanged: (val) {
                                    setState(() => _radius = val);
                                  },
                                  onChangeEnd: (val) {
                                    if (_targetLat != null) {
                                       _locationService.saveGeofence(_targetLat!, _targetLng!, val, _geofenceEnabled, name: _nameController.text);
                                    }
                                  },
                                ),
                              ),
                            ),
                            Text("${_radius.round()}m", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
                          ],
                        ),
                        
                        const Divider(height: 24),
                        
                        // Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                onPressed: _saveCurrentPlace,
                                icon: const Icon(Icons.bookmark_add_outlined, color: Colors.indigo),
                                label: const Text("Save Place", style: TextStyle(color: Colors.indigo)),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                            const VerticalDivider(width: 1),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _showSavedPlaces,
                                icon: const Icon(Icons.map_rounded, color: Colors.white),
                                label: const Text("My Places", style: TextStyle(color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.indigo,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
    );
  }
  
  Future<void> _saveCurrentPlace() async {
    if (_targetLat == null || _targetLng == null) return;
    String name = _nameController.text.isNotEmpty ? _nameController.text : 'Saved Place';
    await _locationService.addSavedLocation(name, _targetLat!, _targetLng!, _radius);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved "$name" to your places!')),
      );
    }
  }

  void _showSavedPlaces() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final isDark = themeProvider.isDarkMode;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: themeProvider.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("My Places", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              const SizedBox(height: 10),
              // DEBUG BUTTON
              ElevatedButton.icon(
                icon: const Icon(Icons.notifications_active),
                label: const Text("Test Notification Now"),
                onPressed: () {
                   NotificationService().showNotification("Test", "This is a test notification");
                },
              ),
              if (_locationService.savedLocations.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text("No saved places yet."),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _locationService.savedLocations.length,
                    itemBuilder: (context, index) {
                      final item = _locationService.savedLocations[index];
                      return ListTile(
                        leading: const Icon(Icons.place, color: Colors.red),
                        title: Text(item.name, style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
                        subtitle: Text("Radius: ${item.radius.round()}m", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.grey),
                          onPressed: () async {
                            await _locationService.deleteSavedLocation(index);
                            Navigator.pop(context); // Close/Reopen to refresh (simple way)
                            _showSavedPlaces();
                          },
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _loadSavedPlace(item);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _loadSavedPlace(SavedLocation item) {
    setState(() {
      _targetLat = item.latitude;
      _targetLng = item.longitude;
      _radius = item.radius;
      _nameController.text = item.name;
      _geofenceEnabled = true;
    });
    
    // Save as active
    _locationService.saveGeofence(item.latitude, item.longitude, item.radius, true, name: item.name);
    _mapController.move(LatLng(item.latitude, item.longitude), 15);
  }

  void _showShareDialog() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final isDark = themeProvider.isDarkMode;
    
    final TextEditingController shareCodeController = TextEditingController();
    final TextEditingController joinCodeController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) {
        return DefaultTabController(
          length: 2,
          child: Dialog(
            backgroundColor: themeProvider.cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Container(
              padding: const EdgeInsets.all(16),
              height: 480,
              child: Column(
                children: [
                   TabBar(
                     tabs: const [
                       Tab(icon: Icon(Icons.send), text: "Share My Trip"),
                       Tab(icon: Icon(Icons.security), text: "Track Friend"),
                     ],
                     labelColor: Colors.blue,
                     unselectedLabelColor: isDark ? Colors.white38 : Colors.grey,
                   ),
                   Expanded(
                     child: TabBarView(
                       children: [
                         // SENDER TAB
                         StatefulBuilder(
                           builder: (context, setDialogState) {
                             bool isSharing = _locationService.isSharing;
                             return Padding(
                               padding: const EdgeInsets.all(16.0),
                               child: Column(
                                 mainAxisAlignment: MainAxisAlignment.center,
                                 children: [
                                   const Icon(Icons.wifi_tethering, size: 50, color: Colors.blue),
                                   const SizedBox(height: 10),
                                   Text(
                                     "Create a Code for your friend",
                                     textAlign: TextAlign.center,
                                     style: TextStyle(fontSize: 14, color: isDark ? Colors.white70 : Colors.black87),
                                   ),
                                   const SizedBox(height: 15),
                                   TextField(
                                     controller: shareCodeController,
                                     style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                                     decoration: InputDecoration(
                                       labelText: "Enter Secret Code (e.g. TRIP1)",
                                       labelStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey),
                                       border: const OutlineInputBorder(),
                                       contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                     ),
                                   ),
                                   const SizedBox(height: 15),
                                   ToggleButtons(
                                     isSelected: [isSharing],
                                     onPressed: (index) async {
                                        if (isSharing) {
                                          await _locationService.stopSharing();
                                        } else {
                                          if (shareCodeController.text.trim().isEmpty) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Please enter a secret code first!')),
                                            );
                                            return;
                                          }
                                          if (_targetLat == null) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Set a destination on the map first!')),
                                            );
                                            return;
                                          }
                                          await _locationService.startSharing(shareCodeController.text.trim());
                                        }
                                        // Update dialog UI instantly
                                        setDialogState(() {});
                                        // Update main screen if needed
                                        if (mounted) setState(() {});
                                     },
                                     borderRadius: BorderRadius.circular(10),
                                     children: [
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 20),
                                          child: Text(isSharing ? "Stop Sharing" : "Start Sharing"),
                                        ),
                                     ],
                                   ),
                                   if (isSharing)
                                     Padding(
                                       padding: const EdgeInsets.only(top: 10),
                                       child: Text("Sharing Active: ${_locationService.shareCode}", 
                                         style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                     ),
                                 ],
                               ),
                             );
                           },
                         ),
                         
                         // RECEIVER TAB
                         Padding(
                           padding: const EdgeInsets.all(16.0),
                           child: Column(
                             mainAxisAlignment: MainAxisAlignment.center,
                             children: [
                               const Icon(Icons.radar, size: 50, color: Colors.orange),
                               const SizedBox(height: 10),
                               Text(
                                 "Enter Friend's Code to Track",
                                 textAlign: TextAlign.center,
                                 style: TextStyle(fontSize: 16, color: isDark ? Colors.white : Colors.black87),
                               ),
                               const SizedBox(height: 20),
                               TextField(
                                 controller: joinCodeController,
                                 style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                                 decoration: InputDecoration(
                                   labelText: "Enter Friend Code",
                                   labelStyle: TextStyle(color: isDark ? Colors.white38 : Colors.grey),
                                   border: const OutlineInputBorder(),
                                 ),
                               ),
                               const SizedBox(height: 20),
                               ElevatedButton(
                                 onPressed: () {
                                   if (joinCodeController.text.isNotEmpty) {
                                      Navigator.pop(context);
                                      _locationService.listenToCode(joinCodeController.text, (data) {
                                         if (data.isNotEmpty && mounted) {
                                           setState(() {
                                              _friendData = data;
                                              bool isArrived = data['isArrived'] ?? false;
                                              String place = data['targetName'] ?? 'Unknown Place';
                                              _friendStatus = isArrived ? "Arrived at $place" : "On the way to $place";
                                              
                                              if (data['currentLat'] != null && data['currentLng'] != null) {
                                                _friendLocation = LatLng(data['currentLat'], data['currentLng']);
                                              }
                                              
                                              // Trigger notification for friend arrival
                                              if (isArrived) {
                                                // Using a static/global tracker to avoid spamming the notification every update
                                                // Ideally this state should be managed more robustly, but this works for the session
                                                if (!_friendArrivedNotified) {
                                                  _friendArrivedNotified = true;
                                                  NotificationService().showNotification(
                                                    "Friend Arrived", 
                                                    "Your friend reached at the point on the map"
                                                  );
                                                }
                                              } else {
                                                // Reset if they leave (optional, but good for testing)
                                                _friendArrivedNotified = false;
                                              }
                                           });
                                         }
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                         const SnackBar(content: Text("Listening for friend's updates...")),
                                      );
                                   }
                                 },
                                 child: const Text("Start Listening"),
                               ),
                             ],
                           ),
                         ),
                       ],
                     ),
                   ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
