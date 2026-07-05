import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/participation_request.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';

class ParticipationDetailScreen extends StatelessWidget {
  final ParticipationRequest request;

  const ParticipationDetailScreen({super.key, required this.request});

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
        title: const Text('Participation Details'),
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
            _buildDetailCard(context),
            const SizedBox(height: 30),
            if (request.status == 'Pending')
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
                        await NotificationService().showNotification(
                          'Success',
                          'ap tou have approve the requect'
                        );

                        await AdminService.updateParticipationRequestStatus(request.id, 'Accepted');
                        
                        await _sendSMS(request.userPhone, 'you are now participant');
                        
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
                        await NotificationService().showNotification(
                          'Participation Rejected',
                          'AP KI PARTICIPATION REQUEST KO REJECT KAR LIYA HN'
                        );

                        await AdminService.updateParticipationRequestStatus(request.id, 'Rejected');
                        
                        await _sendSMS(request.userPhone, 'Your participation request for ${request.eventTitle} has been rejected');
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

  Widget _buildDetailCard(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Event: ${request.eventTitle}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF5F2C82))),
            const SizedBox(height: 10),
            _buildInfoRow('User Name', request.userName),
            _buildInfoRow('Email', request.userEmail),
            _buildInfoRow('Mobile Number', request.userPhone),
            _buildInfoRow('Department', request.department),
            _buildInfoRow('Type', request.eventType),
            _buildInfoRow('Status', request.status),
            const Divider(height: 30),
            const Text('Dynamic Details:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            ...request.participantDetails.entries.map((e) => _buildDynamicRow(e.key, e.value.toString())).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ],
      ),
    );
  }

  Widget _buildDynamicRow(String key, String value) {
    // Capitalize key
    String label = key[0].toUpperCase() + key.substring(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        ],
      ),
    );
  }
}
