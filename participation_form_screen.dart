import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/event.dart';
import '../models/participation_request.dart';
import '../providers/auth_provider.dart';
import '../services/admin_service.dart';
import '../services/notification_service.dart';

class ParticipationFormScreen extends StatefulWidget {
  final Event event;

  const ParticipationFormScreen({super.key, required this.event});

  @override
  State<ParticipationFormScreen> createState() => _ParticipationFormScreenState();
}

class _ParticipationFormScreenState extends State<ParticipationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;

  // Common Fields
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _departmentController = TextEditingController();

  // Workshop Fields
  final _laptopController = TextEditingController();
  final _skillLevelController = TextEditingController();
  final _expectationsController = TextEditingController();

  // Seminar Fields
  final _interestController = TextEditingController();
  final _knowledgeController = TextEditingController();
  bool _needCertificate = false;

  // Cultural Fields
  String _culturalGroupType = 'Solo';
  String _performanceCategory = 'Dance';
  final _membersController = TextEditingController();
  final _durationController = TextEditingController();
  final _equipmentController = TextEditingController();

  // Travel Fields
  final _travelModeController = TextEditingController();
  bool _overnightStay = false;
  final _foodPreferenceController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  bool _agreeToRules = false;

  // Sports Fields
  final _sportSelectionController = TextEditingController();
  final _experienceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user != null) {
      _nameController.text = user.displayName ?? '';
      _emailController.text = user.email ?? '';
    }
  }

  void _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    
    if (widget.event.eventType == 'Travel' && !_agreeToRules) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please agree to rules')));
      return;
    }

    setState(() => _loading = true);

    try {
      final details = _collectDetails();
      
      final request = ParticipationRequest(
        id: '', // Will be set by Firestore
        eventId: widget.event.id,
        eventTitle: widget.event.title,
        userEmail: _emailController.text,
        userName: _nameController.text,
        userPhone: _phoneController.text,
        department: _departmentController.text,
        status: 'Pending',
        timestamp: DateTime.now(),
        eventType: widget.event.eventType,
        participantDetails: details,
      );

      // 1. Await successful submission for "ek bar" send
      await AdminService.submitParticipationRequest(request);

      // 2. Notification & Feedback
      NotificationService().showNotification(
        'Request Sent',
        'YOUR REQUEST HAS BEEN SEND TOO ADMIN',
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request submitted successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Map<String, dynamic> _collectDetails() {
    switch (widget.event.eventType) {
      case 'Workshop':
        return {
          'laptop': _laptopController.text,
          'skill': _skillLevelController.text,
          'expectations': _expectationsController.text,
        };
      case 'Seminar':
        return {
          'interest': _interestController.text,
          'knowledge': _knowledgeController.text,
          'certificate': _needCertificate,
        };
      case 'Cultural':
        return {
          'groupType': _culturalGroupType,
          'category': _performanceCategory,
          'members': _membersController.text,
          'duration': _durationController.text,
          'equipment': _equipmentController.text,
        };
      case 'Travel':
        return {
          'mode': _travelModeController.text,
          'overnight': _overnightStay,
          'food': _foodPreferenceController.text,
          'emergency': _emergencyContactController.text,
        };
      case 'Sports':
        return {
          'sport': _sportSelectionController.text,
          'experience': _experienceController.text,
        };
      default:
        return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Text(
                        'Participation Form',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Event: ${widget.event.title}',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 20),
                            _buildBasicInfo(),
                            const Divider(height: 40),
                            _buildTypeSpecificFields(),
                            const SizedBox(height: 30),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: _loading
                                  ? const Center(child: CircularProgressIndicator())
                                  : ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF5F2C82),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      ),
                                      onPressed: _submit,
                                      child: const Text('Submit Participation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBasicInfo() {
    return Column(
      children: [
        _buildTextField(_nameController, 'Your Name', Icons.person_outline),
        const SizedBox(height: 16),
        _buildTextField(_emailController, 'Your Email', Icons.email_outlined),
        const SizedBox(height: 16),
        _buildTextField(_phoneController, 'Mobile Number', Icons.phone_android_outlined),
        const SizedBox(height: 16),
        _buildTextField(_departmentController, 'Department', Icons.school_outlined),
      ],
    );
  }

  Widget _buildTypeSpecificFields() {
    switch (widget.event.eventType) {
      case 'Workshop':
        return Column(
          children: [
            _buildTextField(_laptopController, 'Laptop Availability', Icons.laptop),
            const SizedBox(height: 16),
            _buildTextField(_skillLevelController, 'Current Skill Level', Icons.trending_up),
            const SizedBox(height: 16),
            _buildTextField(_expectationsController, 'Learning Expectations', Icons.lightbulb_outline, maxLines: 3),
          ],
        );
      case 'Seminar':
        return Column(
          children: [
            _buildTextField(_interestController, 'Area of Interest', Icons.interests_outlined),
            const SizedBox(height: 16),
            _buildTextField(_knowledgeController, 'Knowledge Level', Icons.school_outlined),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Certificate Required?'),
              value: _needCertificate,
              onChanged: (v) => setState(() => _needCertificate = v),
            ),
          ],
        );
      case 'Cultural':
        return Column(
          children: [
            DropdownButtonFormField<String>(
              value: _culturalGroupType,
              decoration: const InputDecoration(labelText: 'Participation Type', border: OutlineInputBorder()),
              items: ['Solo', 'Group'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setState(() => _culturalGroupType = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _performanceCategory,
              decoration: const InputDecoration(labelText: 'Performance Category', border: OutlineInputBorder()),
              items: ['Dance', 'Singing', 'Drama', 'Art'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setState(() => _performanceCategory = v!),
            ),
            const SizedBox(height: 16),
            if (_culturalGroupType == 'Group') ...[
              _buildTextField(_membersController, 'Number of Group Members', Icons.groups_outlined),
              const SizedBox(height: 16),
            ],
            _buildTextField(_durationController, 'Performance Duration', Icons.timer_outlined),
            const SizedBox(height: 16),
            _buildTextField(_equipmentController, 'Required Equipment', Icons.build_outlined),
          ],
        );
      case 'Travel':
        return Column(
          children: [
            _buildTextField(_travelModeController, 'Mode of Travel', Icons.directions_bus_outlined),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Overnight Stay?'),
              value: _overnightStay,
              onChanged: (v) => setState(() => _overnightStay = v),
            ),
            const SizedBox(height: 16),
            _buildTextField(_foodPreferenceController, 'Food Preference', Icons.restaurant_outlined),
            const SizedBox(height: 16),
            _buildTextField(_emergencyContactController, 'Emergency Contact', Icons.emergency_outlined),
            const SizedBox(height: 16),
            CheckboxListTile(
              title: const Text('I agree to trip rules and charges'),
              value: _agreeToRules,
              onChanged: (v) => setState(() => _agreeToRules = v!),
            ),
          ],
        );
      case 'Sports':
        return Column(
          children: [
            _buildTextField(_sportSelectionController, 'Selected Sport', Icons.sports_basketball_outlined),
            const SizedBox(height: 16),
            _buildTextField(_experienceController, 'Sports Experience/Relevant Info', Icons.history_outlined, maxLines: 3),
          ],
        );
      default:
        return const Text('General participation - no extra details required.');
    }
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
    );
  }
}
