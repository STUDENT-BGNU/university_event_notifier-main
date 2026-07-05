import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/event.dart';
import '../providers/auth_provider.dart';
import '../providers/event_provider.dart';

class FeedbackPollScreen extends StatefulWidget {
  final String eventId;

  const FeedbackPollScreen({super.key, required this.eventId});

  @override
  State<FeedbackPollScreen> createState() => _FeedbackPollScreenState();
}

class _FeedbackPollScreenState extends State<FeedbackPollScreen> {
  String? _selectedFeedback;
  bool _hasVoted = false;

  @override
  void initState() {
    super.initState();
    // Will be handled in build method with Consumer
  }

  Map<String, int> _getFeedbackCounts(Event event) {
    Map<String, int> counts = {
      '20%': 0,
      '40%': 0,
      '60%': 0,
      '80%': 0,
      '100%': 0,
    };
    event.feedback.forEach((userId, feedback) {
      if (counts.containsKey(feedback)) {
        counts[feedback] = counts[feedback]! + 1;
      }
    });
    return counts;
  }

  double _getPercentage(String option, Event event) {
    int totalVotes = event.feedback.length;
    if (totalVotes == 0) return 0.0;
    return (_getFeedbackCounts(event)[option]! / totalVotes) * 100;
  }

  void _submitFeedback(String feedback, Event event) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final eventProvider = Provider.of<EventProvider>(context, listen: false);
    final userId = authProvider.user!.uid;

    try {
      await eventProvider.submitFeedback(event.id, userId, feedback);
      setState(() {
        _selectedFeedback = feedback;
        _hasVoted = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Feedback submitted!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EventProvider>(
      builder: (context, eventProvider, child) {
        final event = eventProvider.getEventById(widget.eventId);
        if (event == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final authProvider = Provider.of<AuthProvider>(context);
        final userId = authProvider.user?.uid;
        if (userId != null && event.feedback.containsKey(userId) && !_hasVoted) {
          _selectedFeedback = event.feedback[userId];
          _hasVoted = true;
        }

        final feedbackCounts = _getFeedbackCounts(event);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Event Feedback Poll'),
            backgroundColor: const Color(0xFF5F2C82),
            elevation: 0,
          ),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8360C3), Color(0xFF2EBF91)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Event Title with Icon and Animation
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.event,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            event.title,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Question with better styling
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.poll,
                          color: Colors.white,
                          size: 24,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'How well organized was this event?',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Feedback Options with Progress Bars
                  Expanded(
                    child: ListView.builder(
                      itemCount: ['20%', '40%', '60%', '80%', '100%'].length,
                      itemBuilder: (context, index) {
                        final option = ['20%', '40%', '60%', '80%', '100%'][index];
                        double percentage = _getPercentage(option, event);
                        bool isSelected = _selectedFeedback == option;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? Colors.green.shade400 : Colors.transparent,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: InkWell(
                            onTap: !_hasVoted ? () => _submitFeedback(option, event) : null,
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Well organized $option',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                            color: isSelected ? Colors.green.shade700 : Colors.black87,
                                          ),
                                        ),
                                      ),
                                      if (_hasVoted)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.shade100,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '${feedbackCounts[option]} votes',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.blue.shade700,
                                            ),
                                          ),
                                        )
                                      else
                                        IconButton(
                                          icon: Icon(
                                            isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                            color: isSelected ? Colors.green : Colors.grey,
                                            size: 28,
                                          ),
                                          onPressed: () => _submitFeedback(option, event),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // Progress Bar
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: percentage / 100,
                                      backgroundColor: Colors.grey.shade200,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        isSelected ? Colors.green.shade400 : Colors.blue.shade400,
                                      ),
                                      minHeight: 8,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${percentage.toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Thank you message with animation
                  if (_hasVoted)
                    AnimatedOpacity(
                      opacity: 1.0,
                      duration: const Duration(milliseconds: 500),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(top: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.green.shade300,
                            width: 2,
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 24,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Thank you for your feedback!',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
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
