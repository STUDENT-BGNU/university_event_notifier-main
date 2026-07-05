import 'package:flutter/material.dart';
import '../models/participation_request.dart';
import '../services/admin_service.dart';
import '../services/domain_api_service.dart';
import 'participation_detail_screen.dart';

class AdminParticipationRequestsScreen extends StatefulWidget {
  const AdminParticipationRequestsScreen({super.key});

  @override
  State<AdminParticipationRequestsScreen> createState() => _AdminParticipationRequestsScreenState();
}

class _AdminParticipationRequestsScreenState extends State<AdminParticipationRequestsScreen> {
  List<ParticipationRequest> _localRequests = [];

  @override
  void initState() {
    super.initState();
    _loadLocalData();
  }

  Future<void> _loadLocalData() async {
    final locals = await AdminService.getLocalParticipationRequests();
    setState(() {
      _localRequests = locals.map((e) => ParticipationRequest.fromJson(e)).toList();
    });
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Participation Requests'),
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
      body: StreamBuilder<List<ParticipationRequest>>(
        stream: AdminService.getMergedParticipationRequests(),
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
                  const Text('No participation requests found.'),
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

  Widget _buildRequestList(List<ParticipationRequest> requests) {
    // Removed side-effect _syncToLocal to prevent list jumping

    if (requests.isEmpty) {
      return const Center(child: Text("No Requests Found"));
    }

    // Group requests by Event Title
    Map<String, List<ParticipationRequest>> groupedRequests = {};
    for (var req in requests) {
      if (!groupedRequests.containsKey(req.eventTitle)) {
        groupedRequests[req.eventTitle] = [];
      }
      groupedRequests[req.eventTitle]!.add(req);
    }

    return ListView.builder(
      itemCount: groupedRequests.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        String eventTitle = groupedRequests.keys.elementAt(index);
        List<ParticipationRequest> eventRequests = groupedRequests[eventTitle]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event Header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              margin: const EdgeInsets.only(top: 16, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF5F2C82).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF5F2C82).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_note, color: Color(0xFF5F2C82), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      eventTitle,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5F2C82),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5F2C82),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${eventRequests.length}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            
            // List of Requests for this Event
            ...eventRequests.map((request) {
              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: CircleAvatar(
                    backgroundColor: _getStatusColor(request.status),
                    radius: 20,
                    child: Icon(
                      request.status.toLowerCase() == 'accepted' ? Icons.check : 
                      request.status.toLowerCase() == 'rejected' ? Icons.close : Icons.access_time,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    request.userName.isNotEmpty ? request.userName : request.userEmail,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  subtitle: Text(
                    '${request.department} • ${request.userPhone}',
                    style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(request.status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _getStatusColor(request.status).withOpacity(0.5)),
                    ),
                    child: Text(
                      request.status,
                      style: TextStyle(
                        color: _getStatusColor(request.status),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ParticipationDetailScreen(request: request),
                      ),
                    );
                  },
                ),
              );
            }),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  void _syncToLocal(ParticipationRequest request) async {
    final locals = await AdminService.getLocalParticipationRequests();
    if (!locals.any((r) => r['id'] == request.id || (r['userEmail'] == request.userEmail && r['eventId'] == request.eventId))) {
        await AdminService.saveParticipationRequestToLocal(request);
        _loadLocalData();
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Accepted':
        return Colors.green;
      case 'Rejected':
        return Colors.red;
      case 'Pending':
      default:
        return Colors.orange;
    }
  }
}
