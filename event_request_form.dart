import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/event_request.dart';
import '../services/admin_service.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';

class EventRequestForm extends StatefulWidget {
  const EventRequestForm({super.key});

  @override
  State<EventRequestForm> createState() => _EventRequestFormState();
}

class _EventRequestFormState extends State<EventRequestForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _deptController = TextEditingController();
  final _regController = TextEditingController();
  final _phoneController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user != null) {
      _nameController.text = user.name ?? '';
      _emailController.text = user.email;
      _phoneController.text = user.phone ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Request Form'),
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
                    _buildTextField(_emailController, 'Email', Icons.email),
                    const SizedBox(height: 16),
                    _buildTextField(_deptController, 'Department Name', Icons.account_balance),
                    const SizedBox(height: 16),
                    _buildTextField(_regController, 'Registration Number', Icons.app_registration),
                    const SizedBox(height: 16),
                    _buildTextField(_phoneController, 'Mobile Number', Icons.phone),
                    const SizedBox(height: 16),
                    _buildTextField(_messageController, 'Enter your message', Icons.message, maxLines: 4),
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
                        onPressed: _isLoading ? null : _submitForm,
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

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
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

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate() && !_isLoading) {
      setState(() => _isLoading = true);
      
      final request = EventRequest(
        id: '',
        userName: _nameController.text,
        userEmail: _emailController.text,
        department: _deptController.text,
        registrationNumber: _regController.text,
        mobileNumber: _phoneController.text,
        message: _messageController.text,
        timestamp: DateTime.now(),
      );

      try {
        // Submit and await for "ek bar" (once) send
        await AdminService.submitEventRequest(request);
        
        // Immediate Push notification
        NotificationService().showNotification(
          'Request Sent',
          'Your event request has been sent to the admin successfully!',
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
