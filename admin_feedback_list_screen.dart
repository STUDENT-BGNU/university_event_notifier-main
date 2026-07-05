import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/feedback_request.dart';
import '../services/admin_service.dart';

class AdminFeedbackListScreen extends StatelessWidget {
  const AdminFeedbackListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Feedbacks'),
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
      body: StreamBuilder<List<FeedbackRequest>>(
        stream: AdminService.getFeedbackStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No feedbacks received yet.'));
          }

          // Group by Event Title
          final Map<String, List<FeedbackRequest>> grouped = {};
          for (var f in snapshot.data!) {
            if (!grouped.containsKey(f.eventTitle)) {
              grouped[f.eventTitle] = [];
            }
            grouped[f.eventTitle]!.add(f);
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: grouped.length,
            itemBuilder: (context, index) {
              String eventTitle = grouped.keys.elementAt(index);
              List<FeedbackRequest> feedbacks = grouped[eventTitle]!;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                elevation: 4,
                child: ExpansionTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF5F2C82),
                    child: Icon(Icons.feedback, color: Colors.white),
                  ),
                  title: Text(
                    eventTitle,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  subtitle: Text('${feedbacks.length} Feedbacks'),
                  children: feedbacks.map((f) => _buildFeedbackItem(f)).toList(),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFeedbackItem(FeedbackRequest f) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
        color: Colors.grey.shade50,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(f.mobileNumber, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
              DateFormat('MMM d, h:mm a').format(f.timestamp),
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(f.feedbackText, style: const TextStyle(color: Colors.black87)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Text('${f.studentName} (${f.department})', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
