import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/event_request.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';

class RequestDetailScreen extends StatelessWidget {
  final EventRequest request;

  const RequestDetailScreen({super.key, required this.request});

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
    } else {
      debugPrint('Could not launch $smsLaunchUri');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Details'),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailCard(),
            const SizedBox(height: 30),
            if (request.status == 'pending')
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await AdminService.updateEventRequestStatus(request.id, 'approved');
                        
                        // Push Notifications
                        await NotificationService().showNotification(
                          'Success',
                          'AP NAY REQUEST KO ACCEPT KAR LIYA HN'
                        );
                        
                        // Note: In a real app, you'd use FCM to notify the user.
                        // For now, we simulate with local notification or SMS.
                        await _sendSMS(request.mobileNumber, 'APP KE REQUECT ACCEPT HO GHIYE HN');
                        
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('APPROVE', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await AdminService.updateEventRequestStatus(request.id, 'rejected');
                        
                        // Push Notifications
                        await NotificationService().showNotification(
                          'Rejected',
                          'AP NAY REQUEST KO REJECT KAR LIYA HN'
                        );
                        
                        await _sendSMS(request.mobileNumber, 'Your request has been rejected');
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('REJECT', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('User Name', request.userName),
            const Divider(),
            _buildInfoRow('Email', request.userEmail),
            const Divider(),
            _buildInfoRow('Department', request.department),
            const Divider(),
            _buildInfoRow('Reg No', request.registrationNumber),
            const Divider(),
            _buildInfoRow('Mobile', request.mobileNumber),
            const Divider(),
            const SizedBox(height: 10),
            const Text('Message:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Text(request.message, style: const TextStyle(fontSize: 16)),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      ),
    );
  }
}
