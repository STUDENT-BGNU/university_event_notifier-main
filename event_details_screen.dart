import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'dart:io';
import '../models/event.dart';
import '../providers/auth_provider.dart';
import '../providers/event_provider.dart';
import 'activity_poll_dialog.dart';

class EventDetailsScreen extends StatelessWidget {
  final String eventId;

  const EventDetailsScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context) {
    return Consumer2<AuthProvider, EventProvider>(
      builder: (context, authProvider, eventProvider, child) {
        final event = eventProvider.getEventById(eventId);
        if (event == null) {
          return const Scaffold(

            body: Center(child: CircularProgressIndicator()),
          );
        }

        final userId = authProvider.user!.uid;

        // Check if user has already participated
        final hasParticipated = event.participants.contains(userId);

        // Check if user has given feedback
        final userFeedback = event.feedback[userId];

        return Scaffold(
          appBar: AppBar(
            title: Text(event.title),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Event Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: event.imageBase64 != null
                      ? Image.memory(
                          base64Decode(event.imageBase64!),
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                        )
                      : (!kIsWeb && event.imagePath != null)
                          ? Image.file(
                              File(event.imagePath!),
                              width: double.infinity,
                              height: 200,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Image.asset(
                                'assets/images/1.jpg',
                                width: double.infinity,
                                height: 200,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Image.asset(
                              'assets/images/1.jpg',
                              width: double.infinity,
                              height: 200,
                              fit: BoxFit.cover,
                            ),
                ),
                const SizedBox(height: 16),
                Text(
                  event.description,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 10),
                Text('Location: ${event.location}'),
                Text('Date: ${event.date.toLocal()}'.split(' ')[0]),
                const SizedBox(height: 10),
                Text('Participants: ${event.participants.length}'),
                if (event.participants.isNotEmpty)
                  Text('Feedback: ${(event.feedback.length / event.participants.length * 100).toStringAsFixed(1)}% of participants gave feedback'),
                const SizedBox(height: 20),
                // Participation Button
                ElevatedButton(
                  onPressed: hasParticipated
                      ? null
                      : () {
                          eventProvider.participateInEvent(event.id, userId);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('You are now participating!')),
                          );
                        },
                  child: Text(hasParticipated ? 'Already Participating' : 'Participate'),
                ),
                const SizedBox(height: 20),
                // Activity Poll Icon
                IconButton(
                  icon: const Icon(Icons.poll),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => ActivityPollDialog(
                        event: event,
                        authProvider: authProvider,
                        eventProvider: eventProvider,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                // Feedback Section
                Text(
                  'Feedback:',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Column(
                  children: [
                    FeedbackButton(
                      label: 'Event well organized',
                      selected: userFeedback == 'Event well organized',
                      onTap: userFeedback == null
                          ? () {
                              eventProvider.submitFeedback(event.id, userId, 'Event well organized');
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Feedback submitted successfully!')),
                              );
                            }
                          : null,
                    ),
                    FeedbackButton(
                      label: 'Some mistakes happened',
                      selected: userFeedback == 'Some mistakes happened',
                      onTap: userFeedback == null
                          ? () {
                              eventProvider.submitFeedback(event.id, userId, 'Some mistakes happened');
                            }
                          : null,
                    ),
                    FeedbackButton(
                      label: 'We are satisfied',
                      selected: userFeedback == 'We are satisfied',
                      onTap: userFeedback == null
                          ? () {
                              eventProvider.submitFeedback(event.id, userId, 'We are satisfied');
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Feedback submitted successfully!')),
                              );
                            }
                          : null,
                    ),
                    FeedbackButton(
                      label: 'We are not satisfied',
                      selected: userFeedback == 'We are not satisfied',
                      onTap: userFeedback == null
                          ? () {
                              eventProvider.submitFeedback(event.id, userId, 'We are not satisfied');
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Feedback submitted successfully!')),
                              );
                            }
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Custom Feedback Button Widget
class FeedbackButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const FeedbackButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: selected ? Colors.green : null,
        ),
        onPressed: onTap,
        child: Text(label),
      ),
    );
  }
}
