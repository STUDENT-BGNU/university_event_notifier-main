import 'package:flutter/material.dart';
import '../models/event_request.dart';
import '../services/admin_service.dart';
import '../services/domain_api_service.dart';
import 'request_detail_screen.dart';

class AdminNotificationScreen extends StatefulWidget {
  const AdminNotificationScreen({super.key});

  @override
  State<AdminNotificationScreen> createState() => _AdminNotificationScreenState();
}

class _AdminNotificationScreenState extends State<AdminNotificationScreen> {
  List<EventRequest> _localRequests = [];

  @override
  void initState() {
    super.initState();
    _loadLocalData();
  }

  Future<void> _loadLocalData() async {
    final locals = await AdminService.getLocalEventRequests();
    setState(() {
      _localRequests = locals;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Requests'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<EventRequest>>(
        stream: AdminService.getMergedEventRequests(),
        initialData: _localRequests,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final requests = snapshot.data ?? [];

          if (requests.isEmpty && snapshot.connectionState == ConnectionState.active) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.info_outline, size: 48, color: Colors.orange),
                  const SizedBox(height: 16),
                  const Text('No event requests found.'),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {});
            },
            child: _buildRequestList(requests),
          );
        },
      ),
    );
  }

  Widget _buildRequestList(List<EventRequest> displayRequests) {
    // Removed side-effect _syncToLocal to prevent list jumping/rebuild loops

    return ListView.builder(
      itemCount: displayRequests.length,
      itemBuilder: (context, index) {
        final request = displayRequests[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF5F2C82),
              child: Icon(Icons.person, color: Colors.white),
            ),
            title: Text('${index + 1}. ${request.userEmail}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('Status: ${request.status.toUpperCase()}'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RequestDetailScreen(request: request),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _syncToLocal(EventRequest request) async {
    final locals = await AdminService.getLocalEventRequests();
    if (!locals.any((r) => r.id == request.id || (r.userEmail == request.userEmail && r.timestamp.isAtSameMomentAs(request.timestamp)))) {
      await AdminService.saveEventRequestToLocal(request);
      _loadLocalData(); // Refresh local list
    }
  }
}
