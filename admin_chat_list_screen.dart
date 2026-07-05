import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/chat_request.dart';
import '../services/admin_service.dart';
import 'chat_screen.dart';
import '../services/domain_api_service.dart';
import '../services/notification_service.dart';

class AdminChatListScreen extends StatefulWidget {
  const AdminChatListScreen({super.key});

  @override
  State<AdminChatListScreen> createState() => _AdminChatListScreenState();
}

class _AdminChatListScreenState extends State<AdminChatListScreen> {
  List<ChatRequest> _localRequests = [];

  @override
  void initState() {
    super.initState();
    _loadLocalData();
  }

  Future<void> _loadLocalData() async {
    final locals = await AdminService.getLocalChatRequests();
    setState(() {
      _localRequests = locals;
    });
  }

  Future<void> _sendSMS(String phoneNumber, String message) async {
    final Uri smsLaunchUri = Uri(
      scheme: 'sms',
      path: phoneNumber,
      queryParameters: <String, String>{
        'body': message,
      },
    );
    if (await canLaunchUrl(smsLaunchUri)) {
      await launchUrl(smsLaunchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Requests'),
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
      body: StreamBuilder<List<ChatRequest>>(
        stream: AdminService.getMergedChatRequests(),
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
                  const Icon(Icons.info_outline, size: 48, color: Colors.blue),
                  const SizedBox(height: 16),
                  const Text('No chat requests found.'),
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

  Widget _buildRequestList(List<ChatRequest> displayRequests) {
    // Removed side-effect _syncToLocal from build method to prevent jank/loops
    // Data is already being synced by AdminService streams and background pollers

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
              child: Icon(Icons.chat, color: Colors.white),
            ),
            title: Row(
              children: [
                Expanded(child: Text('${index + 1}. ${request.userEmail}', style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                if (request.adminUnreadMessages > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${request.adminUnreadMessages}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Text('Status: ${request.status.toUpperCase()}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (request.status == 'pending') ...[
                  IconButton(
                    icon: const Icon(Icons.check_circle, color: Colors.green),
                    onPressed: () async {
                      await AdminService.updateChatRequestStatus(request.id, 'accepted');
                      
                      // Push Notifications
                      await NotificationService().showNotification(
                        'Chat Accepted',
                        'AP NAY REQUEST KO ACCEPT KAR LIYA HN'
                      );
                      
                      await _sendSMS(request.mobileNumber, 'ap ke request accept ho ghiye hn ab ap admin say chat kar sakty hn');

                      // Auto-navigate to chat
                      if (context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              otherUserId: request.userEmail.toLowerCase(),
                              otherUserName: request.userName,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.cancel, color: Colors.red),
                    onPressed: () async {
                      await AdminService.updateChatRequestStatus(request.id, 'rejected');
                      
                       // Push Notifications
                      await NotificationService().showNotification(
                        'Chat Rejected',
                        'AP NAY REQUEST KO REJECT KAR LIYA HN'
                      );
                      
                      await _sendSMS(request.mobileNumber, 'Your chat request has been rejected');
                    },
                  ),
                ] else if (request.status == 'accepted') ...[
                  IconButton(
                    icon: const Icon(Icons.chat, color: Colors.blue),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(
                            otherUserId: request.userEmail.toLowerCase(),
                            otherUserName: request.userName,
                          ),
                        ),
                      );
                    },
                  ),
                ]
              ],
            ),
            onTap: () {
              if (context.mounted) _showDetailsDialog(context, request);
            },
          ),
        );
      },
    );
  }

  void _syncToLocal(ChatRequest request) async {
    final locals = await AdminService.getLocalChatRequests();
    if (!locals.any((r) => r.id == request.id || (r.userEmail == request.userEmail && r.timestamp.isAtSameMomentAs(request.timestamp)))) {
      await AdminService.saveChatRequestToLocal(request);
      _loadLocalData();
    }
  }

  void _showDetailsDialog(BuildContext context, ChatRequest request) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chat Request Info'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Name: ${request.userName}'),
            Text('Dept: ${request.department}'),
            Text('Email: ${request.userEmail}'),
            Text('Mobile: ${request.mobileNumber}'),
            Text('Session: ${request.session}'),
          ],
        ),
        actions: [
          if (request.status == 'accepted')
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ChatScreen(
                        otherUserId: request.userEmail,
                        otherUserName: request.userName,
                      ),
                    ),
                  );
                }
              },
              child: const Text('Open Chat'),
            ),
          TextButton(onPressed: () { if (context.mounted) Navigator.pop(context); }, child: const Text('Close')),
        ],
      ),
    );
  }
}
