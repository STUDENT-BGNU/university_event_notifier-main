import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/event.dart';
import '../models/feedback_request.dart';
import '../providers/auth_provider.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';

class FeedbackInputScreen extends StatefulWidget {
  final Event event;
  const FeedbackInputScreen({super.key, required this.event});

  @override
  State<FeedbackInputScreen> createState() => _FeedbackInputScreenState();
}

class _FeedbackInputScreenState extends State<FeedbackInputScreen> {
  final PageController _pageController = PageController();
  final _feedbackController = TextEditingController();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _deptController = TextEditingController();
  
  int _currentStep = 0;
  bool _isLoading = false;


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Your Feedback'),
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
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _buildStep1(),
          _buildStep2(),
        ],
      ),
    );
  }

  Widget _buildStep1() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Share your review',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF5F2C82)),
          ),
          const SizedBox(height: 8),
          const Text('Limit 50 words', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 24),
          TextField(
            controller: _feedbackController,
            maxLines: 6,
            maxLength: 300, 
            decoration: InputDecoration(
              hintText: 'Write your thoughts about "${widget.event.title}"...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: Colors.grey[100],
            ),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () {
              if (_feedbackController.text.split(' ').length > 50) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please limit review to 50 words.')));
                return;
              }
              if (_feedbackController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please write a review.')));
                return;
              }
              
              _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
              setState(() => _currentStep = 1);
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: const Color(0xFF5F2C82),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Next', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
           const Text(
            'Your Details',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF5F2C82)),
          ),
          const SizedBox(height: 24),
          _buildTextField(_nameController, 'Enter your Name', Icons.person),
          const SizedBox(height: 16),
          _buildTextField(_mobileController, 'Enter your Mobile Number', Icons.phone, TextInputType.phone),
          const SizedBox(height: 16),
          _buildTextField(_deptController, 'Enter your Department', Icons.school),
          const Spacer(),
          ElevatedButton(
            onPressed: _submitFeedback,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: const Color(0xFF49A09D),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Submit Feedback', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, IconData icon, [TextInputType? type]) {
    return TextField(
      controller: controller,
      keyboardType: type,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: const Color(0xFF5F2C82)),
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey[100],
      ),
    );
  }

  void _submitFeedback() async {
    if (_nameController.text.isEmpty || _mobileController.text.isEmpty || _deptController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all details.')));
      return;
    }

    setState(() => _isLoading = true);

    final feedback = FeedbackRequest(
      id: const Uuid().v4(),
      eventId: widget.event.id,
      eventTitle: widget.event.title,
      studentName: _nameController.text,
      mobileNumber: _mobileController.text,
      department: _deptController.text,
      feedbackText: _feedbackController.text,
      timestamp: DateTime.now(),
    );

    try {
      // Submit feedback to admin
      await AdminService.submitFeedback(feedback);
      
      // Show notification to student
      try {
        await NotificationService().showNotification(
          'Feedback Sent',
          'Your feedback has been sent to admin successfully!'
        );
      } catch (notifError) {
        print('Notification error (non-critical): $notifError');
      }

      if (mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Feedback submitted successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          )
        );
        
        // Close screen after short delay
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      print('Error submitting feedback: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting feedback: $e'),
            backgroundColor: Colors.red,
          )
        );
      }
    }
  }
}
