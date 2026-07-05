import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/event_request.dart';
import '../models/chat_request.dart';
import '../models/participation_request.dart';
import '../services/admin_service.dart';
import '../providers/auth_provider.dart';

class UserStatusScreen extends StatefulWidget {
  const UserStatusScreen({super.key});

  @override
  State<UserStatusScreen> createState() => _UserStatusScreenState();
}

class _UserStatusScreenState extends State<UserStatusScreen> {
  List<EventRequest>? _initialEvents;
  List<ChatRequest>? _initialChats;
  List<ParticipationRequest>? _initialParticipation;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final email = Provider.of<AuthProvider>(context, listen: false).user?.email ?? '';
    if (email.isEmpty) return;

    final events = await AdminService.getLocalEventRequests();
    final chats = await AdminService.getLocalChatRequests();
    final participationRaw = await AdminService.getLocalParticipationRequests();
    
    if (mounted) {
    if (mounted) {
      setState(() {
        final lowerEmail = email.toLowerCase().trim();
        
        // Deduplicate initial events by Email + Extreme Normalized Message (alphanumeric only)
        Map<String, EventRequest> deduplicated = {};
        for (var r in events) {
          if (r.userEmail.toLowerCase().trim() == lowerEmail) {
            final normMsg = r.message.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
            final key = "${r.userEmail.trim().toLowerCase()}_$normMsg";
            
            if (!deduplicated.containsKey(key) || 
                ['approved', 'accepted'].contains(r.status.toLowerCase())) {
              deduplicated[key] = r;
            }
          }
        }
        _initialEvents = deduplicated.values.toList();

        _initialChats = chats.where((r) => r.userEmail.toLowerCase().trim() == lowerEmail).toList();
        _initialParticipation = participationRaw
            .where((m) => (m['userEmail'] ?? '').toString().toLowerCase().trim() == lowerEmail)
            .map((m) => ParticipationRequest.fromJson(m))
            .toList();
      });
    }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userEmail = Provider.of<AuthProvider>(context).user?.email?.toLowerCase().trim() ?? '';

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Request Status'),
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.event_note), text: 'Events'),
              Tab(icon: Icon(Icons.chat), text: 'Chat'),
              Tab(icon: Icon(Icons.people_outline), text: 'Participate'),
            ],
          ),
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: TabBarView(
            children: [
              _buildEventStatusList(userEmail),
              _buildChatStatusList(userEmail),
              _buildParticipationStatusList(userEmail),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventStatusList(String email) {
    return StreamBuilder<List<EventRequest>>(
      stream: AdminService.getMergedUserEventRequests(email),
      initialData: _initialEvents,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];
        
        if (requests.isEmpty) {
          // No spinner here, just empty or local data as it arrives
          if (snapshot.connectionState == ConnectionState.waiting && _initialEvents == null) {
             return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          return const Center(child: Text('No event requests found.', style: TextStyle(color: Colors.white)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final req = requests[index];
            return _buildStatusCard(
              title: 'Event: ${req.message.split('\n')[0]}',
              date: req.timestamp,
              status: req.status,
              icon: Icons.event_available,
            );
          },
        );
      },
    );
  }

  Widget _buildChatStatusList(String email) {
    return StreamBuilder<List<ChatRequest>>(
      stream: AdminService.getMergedUserChatRequests(email),
      initialData: _initialChats,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];

        if (requests.isEmpty) {
          if (snapshot.connectionState == ConnectionState.waiting && _initialChats == null) {
             return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          return const Center(child: Text('No chat requests found.', style: TextStyle(color: Colors.white)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final req = requests[index];
            return _buildStatusCard(
              title: 'Chat with Admin',
              date: req.timestamp,
              status: req.status,
              icon: Icons.chat_bubble_outline,
            );
          },
        );
      },
    );
  }

  Widget _buildParticipationStatusList(String email) {
    return StreamBuilder<List<ParticipationRequest>>(
      stream: AdminService.getMergedUserParticipationRequests(email),
      initialData: _initialParticipation,
      builder: (context, snapshot) {
        final requests = snapshot.data ?? [];

        if (requests.isEmpty) {
          if (snapshot.connectionState == ConnectionState.waiting && _initialParticipation == null) {
             return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          return const Center(child: Text('No participation requests found.', style: TextStyle(color: Colors.white)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final req = requests[index];
            return _buildStatusCard(
              title: 'Participate: ${req.eventTitle}',
              date: req.timestamp,
              status: req.status,
              icon: Icons.people_outline,
            );
          },
        );
      },
    );
  }

  Widget _buildStatusCard({
    required String title,
    required DateTime date,
    required String status,
    required IconData icon,
  }) {
    Color statusColor;
    switch (status.toLowerCase()) {
      case 'approved':
      case 'accepted':
        statusColor = Colors.greenAccent;
        break;
      case 'rejected':
        statusColor = Colors.redAccent;
        break;
      default:
        statusColor = Colors.orangeAccent;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      color: Colors.white.withOpacity(0.15),
      elevation: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white.withOpacity(0.2),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sent: ${DateFormat('MMM d, yyyy').format(date)}',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor, width: 1),
              ),
              child: Text(
                status.toUpperCase(),
                style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
