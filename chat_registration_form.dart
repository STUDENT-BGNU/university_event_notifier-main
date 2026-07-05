import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/chat_request.dart';
import '../services/admin_service.dart';
import '../providers/auth_provider.dart';
import 'chat_screen.dart';
import '../services/notification_service.dart';

class ChatRegistrationForm extends StatefulWidget {
  const ChatRegistrationForm({super.key});

  @override
  State<ChatRegistrationForm> createState() => _ChatRegistrationFormState();
}

class _ChatRegistrationFormState extends State<ChatRegistrationForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _deptController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _sessionController = TextEditingController();
  bool _isLoading = false;
  ChatRequest? _existingRequest;

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user != null) {
      _nameController.text = user.name ?? '';
      _emailController.text = user.email;
      _phoneController.text = user.phone ?? '';
      _checkExistingRequest();
    }
  }

  StreamSubscription? _statusSub;

  @override
  void dispose() {
    _statusSub?.cancel();
    _nameController.dispose();
    _deptController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingRequest() async {
    _statusSub = AdminService.getMergedUserChatRequests(_emailController.text).listen((requests) {
      if (requests.isNotEmpty && mounted) {
        final myRequest = requests.first;
        setState(() {
          _existingRequest = myRequest;
          if (myRequest.status == 'accepted') {
             // If already accepted, navigate to chat
             Navigator.pushReplacement(
               context,
               MaterialPageRoute(
                 builder: (context) => const ChatScreen(
                   otherUserId: 'noreenaslam.edu11@gmail.com',
                   otherUserName: 'Admin',
                 ),
               ),
             );
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_existingRequest != null && _existingRequest!.status == 'pending') {
      return Scaffold(
        appBar: AppBar(title: const Text('Request Pending')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.hourglass_empty, size: 80, color: Colors.orange),
              const SizedBox(height: 20),
              const Text(
                'Your chat request is pending approval.',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text('Admin will notify you once accepted.'),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Registration'),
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildTextField(_nameController, 'Your Name', Icons.person),
                    const SizedBox(height: 16),
                    _buildTextField(_deptController, 'Department Name', Icons.account_balance),
                    const SizedBox(height: 16),
                    _buildTextField(_emailController, 'Email', Icons.email),
                    const SizedBox(height: 16),
                    _buildTextField(_phoneController, 'Mobile Number', Icons.phone),
                    const SizedBox(height: 16),
                    _buildTextField(_sessionController, 'Session', Icons.calendar_today),
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5F2C82),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _isLoading ? null : _submitRequest,
                        child: _isLoading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text('Submit Request', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF5F2C82)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey[100],
      ),
      validator: (value) => value == null || value.isEmpty ? 'This field is required' : null,
    );
  }

  Future<void> _submitRequest() async {
    if (_formKey.currentState!.validate() && !_isLoading) {
      setState(() => _isLoading = true);
      
      final request = ChatRequest(
        id: '',
        userName: _nameController.text,
        userEmail: _emailController.text,
        department: _deptController.text,
        mobileNumber: _phoneController.text,
        session: _sessionController.text,
        timestamp: DateTime.now(),
      );

      try {
        // Submit and await to ensure it's done before pop
        await AdminService.submitChatRequest(request);
        
        // Immediate Push notification
        NotificationService().showNotification(
          'Chat Request Sent',
          'Your chat request has been sent to the admin successfully!',
        );

        // Immediate UI feedback
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your request has been sent to admin')),
        );

        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      }
    }
  }
}
