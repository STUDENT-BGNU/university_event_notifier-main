import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/event_provider.dart';
import '../models/event.dart';
import 'participation_form_screen.dart';

class ActivityPollDialog extends StatefulWidget {
  final Event event;
  final AuthProvider authProvider;
  final EventProvider eventProvider;

  const ActivityPollDialog({
    super.key,
    required this.event,
    required this.authProvider,
    required this.eventProvider,
  });

  @override
  State<ActivityPollDialog> createState() => _ActivityPollDialogState();
}

class _ActivityPollDialogState extends State<ActivityPollDialog> {
  late List<String> selectedActivities;
  late bool _isInitialized;

  @override
  void initState() {
    super.initState();
    widget.authProvider.addListener(_onAuthChanged);
    selectedActivities = List.from(widget.event.activityPreferences[widget.authProvider.user!.uid] ?? []);
    _isInitialized = false;
  }

  void _onAuthChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    widget.authProvider.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EventProvider>(
      builder: (context, eventProvider, child) {
        final currentEvent = eventProvider.getEventById(widget.event.id);
        if (currentEvent == null) {
          return const Dialog(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Event not found'),
            ),
          );
        }

        if (!_isInitialized) {
          selectedActivities = List.from(currentEvent.activityPreferences[widget.authProvider.user!.uid] ?? []);
          _isInitialized = true;
        }

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    currentEvent.title,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  
                  // Information Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Event Information:', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text('Type: ${currentEvent.eventType}', style: const TextStyle(color: Colors.white)),
                        Text('Location: ${currentEvent.location}', style: const TextStyle(color: Colors.white)),
                        Text('Date: ${currentEvent.date.toString().split(' ')[0]}', style: const TextStyle(color: Colors.white)),
                        const Divider(color: Colors.white24),
                        Text(currentEvent.description, style: const TextStyle(color: Colors.white)),
                        
                        // Dynamic Details From Admin
                        if (currentEvent.eventDetails.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ...currentEvent.eventDetails.entries.map((e) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('${e.key.toUpperCase()}: ${e.value}', style: const TextStyle(color: Colors.yellowAccent, fontWeight: FontWeight.w500)),
                          )),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  const Text(
                    'Do you want to participate?',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('I am not want to\nparticipate', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF5F2C82),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ParticipationFormScreen(event: currentEvent)),
                            );
                          },
                          child: const Text('Yes, I want to\nparticipate', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
