import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'dart:convert';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:intl/intl.dart';

import '../providers/auth_provider.dart';
import '../providers/event_provider.dart';
import '../models/event.dart';
import '../models/event_request.dart';
import '../models/chat_request.dart';
import '../models/participation_request.dart';
import 'add_event_screen.dart';
import 'login_dialog.dart';
import 'feedback_poll_screen.dart';
import 'activity_poll_dialog.dart';
import 'geo_fence_screen.dart';
import 'event_request_form.dart';
import 'chat_registration_form.dart';
import 'admin_notification_screen.dart';
import 'admin_chat_list_screen.dart';
import 'admin_participation_requests_screen.dart';
import 'chat_screen.dart';
import 'user_status_screen.dart';
import 'admin_feedback_list_screen.dart';
import 'feedback_input_screen.dart';
import '../services/admin_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _showAdminActionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Admin Options',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF5F2C82),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.event_note),
                label: const Text('Event Request Form'),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const EventRequestForm()),
                  );
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF5F2C82),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.chat_bubble),
                label: const Text('Chat with Admin'),
                onPressed: () async {
                  final authProvider = Provider.of<AuthProvider>(context, listen: false);
                  final userEmail = authProvider.user?.email;
                  
                  if (userEmail != null) {
                    final status = await AdminService.getChatRequestStatus(userEmail.toLowerCase().trim());
                    if (status == 'accepted') {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(
                            otherUserId: 'noreenaslam.edu11@gmail.com',
                            otherUserName: 'Admin',
                          ),
                        ),
                      );
                      return;
                    }
                  }
                  
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ChatRegistrationForm()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final eventProvider = Provider.of<EventProvider>(context);

    return Scaffold(
      key: _scaffoldKey,
      floatingActionButton: authProvider.user != null && authProvider.user?.email != 'noreenaslam.edu11@gmail.com'
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.pushNamed(context, '/status'),
              icon: const Icon(Icons.assignment_turned_in, color: Colors.white),
              label: const Text('My Status', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              backgroundColor: const Color(0xFF49A09D),
            )
          : null,
      appBar: AppBar(
        title: const Text(
          'University Event Notifier',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
        actions: [
          if (authProvider.user != null && authProvider.user?.email != 'noreenaslam.edu11@gmail.com')
            IconButton(
              icon: const Icon(Icons.assignment_turned_in, color: Colors.white),
              tooltip: 'My Status',
              onPressed: () => Navigator.pushNamed(context, '/status'),
            ),
          
          if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com') ...[
            StreamBuilder<int>(
              stream: AdminService.getAdminChatBadgeCount(),
              builder: (context, snapshot) => _buildBadgeIcon(
                icon: Icons.chat,
                count: snapshot.data ?? 0,
                onPressed: () {
                  AdminService.markAllChatRequestsAsRead();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminChatListScreen()),
                  );
                },
              ),
            ),
            StreamBuilder<int>(
              stream: AdminService.getMergedPendingEventRequestCount(),
              builder: (context, snapshot) => _buildBadgeIcon(
                icon: Icons.notifications_active,
                count: snapshot.data ?? 0,
                onPressed: () {
                  AdminService.markAllEventRequestsAsRead();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminNotificationScreen()),
                  );
                },
              ),
            ),
            StreamBuilder<int>(
              stream: AdminService.getMergedPendingParticipationRequestCount(),
              builder: (context, snapshot) => _buildBadgeIcon(
                icon: Icons.event_available,
                count: snapshot.data ?? 0,
                onPressed: () {
                  AdminService.markAllParticipationRequestsAsRead();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminParticipationRequestsScreen()),
                  );
                },
              ),
            ),
          ],

          if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com')
            StreamBuilder<int>(
              stream: AdminService.getFeedbackCount(),
              builder: (context, snapshot) => _buildBadgeIcon(
                icon: Icons.notifications, // Bell icon
                count: snapshot.data ?? 0,
                onPressed: () {
                  AdminService.markAllFeedbacksAsRead();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminFeedbackListScreen()),
                  );
                },
              ),
            ),

          IconButton(
            icon: const Icon(Icons.person, color: Colors.white),
            onPressed: () => Navigator.pushNamed(context, '/profile'),
          ),
        ],
      ),

      drawer: Drawer(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: ListView(
            children: [
              const DrawerHeader(
                decoration: BoxDecoration(
                  color: Colors.transparent,
                ),
                child: Center(
                  child: Text(
                    'Menu',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: ListTile(
                  leading: const Icon(Icons.location_on, color: Colors.white),
                  title: const Text(
                    'Geo Fence',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context, 
                      MaterialPageRoute(builder: (context) => const GeoFenceScreen()),
                    );
                  },
                ),
              ),
              if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com') ...[
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.add, color: Colors.white),
                    title: const Text(
                      'Add Event',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (_) => const AddEventScreen(),
                      );
                    },
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: StreamBuilder<int>(
                    stream: AdminService.getMergedPendingEventRequestCount(),
                    builder: (context, snapshot) {
                      final count = snapshot.data ?? 0;
                      return ListTile(
                        leading: const Icon(Icons.notifications_active, color: Colors.white),
                        title: Row(
                          children: [
                            const Text(
                              'Notifications',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ],
                        ),
                        onTap: () {
                          AdminService.markAllEventRequestsAsRead();
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const AdminNotificationScreen()),
                          );
                        },
                      );
                    }
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: StreamBuilder<int>(
                    stream: AdminService.getAdminChatBadgeCount(),
                    builder: (context, snapshot) {
                      final count = snapshot.data ?? 0;
                      return ListTile(
                        leading: const Icon(Icons.chat, color: Colors.white),
                        title: Row(
                          children: [
                            const Text(
                              'Chat',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ],
                        ),
                        onTap: () {
                          AdminService.markAllChatRequestsAsRead();
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const AdminChatListScreen()),
                          );
                        },
                      );
                    }
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: StreamBuilder<int>(
                    stream: AdminService.getMergedPendingParticipationRequestCount(),
                    builder: (context, snapshot) {
                      final count = snapshot.data ?? 0;
                      return ListTile(
                        leading: const Icon(Icons.event_available, color: Colors.white),
                        title: Row(
                          children: [
                            const Text(
                              'Participation',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ],
                        ),
                        onTap: () {
                          AdminService.markAllParticipationRequestsAsRead();
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const AdminParticipationRequestsScreen()),
                          );
                        },
                      );
                    }
                  ),
                ),
                if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com')
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: StreamBuilder<int>(
                      stream: AdminService.getFeedbackCount(),
                      builder: (context, snapshot) {
                        final count = snapshot.data ?? 0;
                        return ListTile(
                          leading: const Icon(Icons.feedback, color: Colors.white),
                          title: Row(
                            children: [
                              const Text(
                                'Feedback',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (count > 0) ...[
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '$count',
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          onTap: () {
                            AdminService.markAllFeedbacksAsRead();
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const AdminFeedbackListScreen()),
                            );
                          },
                        );
                      }
                    ),
                  ),
              ],
            ],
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
          child: Column(
            children: [
              // ===== HIGH PRIORITY MESSAGE =====
              if (authProvider.user?.email != 'noreenaslam.edu11@gmail.com')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: GestureDetector(
                    onTap: () => _showAdminActionDialog(context),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Colors.orangeAccent, Colors.redAccent],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.star, color: Colors.white),
                              SizedBox(width: 10),
                              Text(
                                'MESSAGE ADMIN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(Icons.star, color: Colors.white),
                            ],
                          ),
                        ),
                        StreamBuilder<int>(
                          stream: AdminService.getStudentChatBadgeCount(authProvider.user?.email ?? ''),
                          builder: (context, snapshot) {
                            final count = snapshot.data ?? 0;
                            if (count == 0) return const SizedBox.shrink();
                            return Positioned(
                              right: -5,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.blue, 
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

              // ===== RECENT STATUS PREVIEW =====
              if (authProvider.user != null && authProvider.user?.email != 'noreenaslam.edu11@gmail.com')
                _buildRecentStatusPreview(authProvider.user!.email),

              // ===== UNIVERSITY LOGO =====
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/university_logo.png',
                      height: 80,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),

              // ===== SLIDER =====
              CarouselSlider(
                options: CarouselOptions(
                  height: MediaQuery.of(context).size.width > 800 ? 500 : 200,
                  autoPlay: true,
                  enlargeCenterPage: true,
                  autoPlayInterval: const Duration(seconds: 3),
                  // Fix for laptop: Show full image (1.0) on wide screens, keep peek effect (0.8) on mobile
                  viewportFraction: MediaQuery.of(context).size.width > 800 ? 1.0 : 0.8,
                ),
                items: List.generate(5, (i) {
                  return Container(
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                      image: DecorationImage(
                        image: AssetImage('assets/images/${i + 1}.jpg'),
                        fit: MediaQuery.of(context).size.width > 800 ? BoxFit.fill : BoxFit.cover,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.0),
                            Colors.black.withOpacity(0.4),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  );
                }),
              ),

              const SizedBox(height: 16),

              // ===== RECENTLY ADDED EVENTS =====
              if (eventProvider.events.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
                  child: Text(
                    'Recently Added Events',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(
                  height: 260,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: eventProvider.events.isNotEmpty ? 1 : 0,
                    itemBuilder: (context, index) {
                      final event = eventProvider.events[index];
                      return Container(
                        width: 320,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        child: _buildRecentEventCard(event, authProvider, eventProvider, context),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ===== ALL EVENTS =====
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All Events',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),

                    const SizedBox(height: 10),

                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: eventProvider.events.length,
                      itemBuilder: (context, index) {
                        final event = eventProvider.events[index];

                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.15),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.1),
                                            blurRadius: 5,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: event.imageBase64 != null
                                            ? Image.memory(
                                                base64Decode(event.imageBase64!),
                                                width: 70,
                                                height: 70,
                                                fit: BoxFit.cover,
                                              )
                                            : (!kIsWeb && event.imagePath != null && File(event.imagePath!).existsSync())
                                                ? Image.file(
                                                    File(event.imagePath!),
                                                    width: 70,
                                                    height: 70,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) => Image.asset(
                                                      'assets/images/1.jpg',
                                                      width: 70,
                                                      height: 70,
                                                      fit: BoxFit.cover,
                                                    ),
                                                  )
                                                : Image.asset(
                                                    'assets/images/1.jpg',
                                                    width: 70,
                                                    height: 70,
                                                    fit: BoxFit.cover,
                                                  ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            event.title,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.location_on,
                                                size: 16,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Venue: ${event.location}',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.calendar_today,
                                                size: 16,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Date: ${event.date.toLocal().toString().split(" ")[0]}',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8.0,
                                  runSpacing: 4.0,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                                      onPressed: () => _showAdditionalInfoDialog(context, event),
                                    ),
                                    if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com') ...[
                                      IconButton(
                                        icon: const Icon(Icons.edit, color: Colors.blue),
                                        onPressed: () => _showUpdateDialogForAll(context, event, authProvider, eventProvider),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        onPressed: () => _showDeleteDialogForAll(context, event, authProvider, eventProvider),
                                      ),
                                    ],
                                    if (authProvider.user?.email != 'noreenaslam.edu11@gmail.com')
                                      IconButton(
                                        icon: const Icon(Icons.poll, color: Colors.purple),
                                        onPressed: () => _showFeedbackDialog(context, event, authProvider, eventProvider),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentStatusPreview(String email) {
    return StreamBuilder<List<EventRequest>>(
      stream: AdminService.getMergedUserEventRequests(email),
      builder: (context, eventSnap) {
        return StreamBuilder<List<ChatRequest>>(
          stream: AdminService.getMergedUserChatRequests(email),
          builder: (context, chatSnap) {
            return StreamBuilder<List<ParticipationRequest>>(
              stream: AdminService.getMergedUserParticipationRequests(email),
              builder: (context, partSnap) {
                final events = eventSnap.data ?? [];
                final chats = chatSnap.data ?? [];
                final parts = partSnap.data ?? [];

                dynamic latestReq;
                DateTime? latestDate;
                String type = '';
                IconData icon = Icons.event_available;

                if (events.isNotEmpty) {
                  latestReq = events.first;
                  latestDate = events.first.timestamp;
                  type = 'Event';
                  icon = Icons.event_available;
                }

                if (chats.isNotEmpty) {
                  if (latestDate == null || chats.first.timestamp.isAfter(latestDate)) {
                    latestReq = chats.first;
                    latestDate = chats.first.timestamp;
                    type = 'Chat';
                    icon = Icons.chat_bubble_outline;
                  }
                }

                if (parts.isNotEmpty) {
                  if (latestDate == null || parts.first.timestamp.isAfter(latestDate)) {
                    latestReq = parts.first;
                    latestDate = parts.first.timestamp;
                    type = 'Participate';
                    icon = Icons.people_outline;
                  }
                }

                if (latestReq == null) return const SizedBox.shrink();

                return _buildSingleStatusPreview(latestReq.status, type, latestDate!, icon);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSingleStatusPreview(String status, String type, DateTime date, IconData icon) {
    Color statusColor = status.toLowerCase() == 'approved' || status.toLowerCase() == 'accepted'
        ? Colors.greenAccent
        : (status.toLowerCase() == 'rejected' ? Colors.redAccent : Colors.orangeAccent);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest $type Request Status:',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Text(
                    status.toUpperCase(),
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
            ),
            Text(
              DateFormat('MMM d').format(date),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // ================= DIALOGS =================

  Widget _buildRecentEventCard(Event event, AuthProvider authProvider, EventProvider eventProvider, BuildContext context) {
    final participated = event.participants.contains(authProvider.user?.uid);
    final participantCount = event.participants.length;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: event.imageBase64 != null
                        ? Image.memory(
                            base64Decode(event.imageBase64!),
                            width: 70,
                            height: 70,
                            fit: BoxFit.cover,
                          )
                        : (!kIsWeb && event.imagePath != null && File(event.imagePath!).existsSync())
                            ? Image.file(
                                File(event.imagePath!),
                                width: 70,
                                height: 70,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Image.asset(
                                  'assets/images/1.jpg',
                                  width: 70,
                                  height: 70,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Image.asset(
                                'assets/images/1.jpg',
                                width: 70,
                                height: 70,
                                fit: BoxFit.cover,
                                ),
                          ),
                        ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Venue: ${event.location}',
                            style: TextStyle(
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Date: ${event.date.toLocal().toString().split(" ")[0]}',
                            style: TextStyle(
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.blue,
                      width: 1,
                    ),
                  ),
                  child: StreamBuilder<int>(
                    stream: AdminService.getAcceptedParticipationCount(event.id),
                    builder: (context, snapshot) {
                      final count = snapshot.data ?? 0;
                      return Row(
                        children: [
                          const Icon(
                            Icons.group,
                            size: 12,
                            color: Colors.blue,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$count',
                            style: const TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.w500,
                              fontSize: 10,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      );
                    },
                  ),
                ),

                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 2.0,
                  runSpacing: 1.0,
                  children: [
                    if (authProvider.user?.email != 'noreenaslam.edu11@gmail.com') ...[
                      IconButton(
                        icon: const Icon(Icons.group_add, color: Colors.green),
                        onPressed: () => _showActivityPollDialog(context, event, authProvider, eventProvider),
                      ),
                    ],
                    IconButton(
                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                      onPressed: () => _showAdditionalInfoDialog(context, event),
                    ),
                    if (authProvider.user?.email != 'noreenaslam.edu11@gmail.com') ...[
                      IconButton(
                        icon: const Icon(Icons.poll, color: Colors.purple),
                        onPressed: () => _showFeedbackDialog(context, event, authProvider, eventProvider),
                      ),
                    ],
                    if (authProvider.user?.email == 'noreenaslam.edu11@gmail.com') ...[
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showUpdateDialogForRecent(context, event, authProvider, eventProvider),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _showDeleteDialogForRecent(context, event, authProvider, eventProvider),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showFeedbackDialog(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FeedbackInputScreen(event: event)),
    );
  }

  void _showActivityPollDialog(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    showDialog(
      context: context,
      builder: (_) => ActivityPollDialog(event: event, authProvider: authProvider, eventProvider: eventProvider),
    );
  }

  void _showAdditionalInfoDialog(BuildContext context, Event event) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(event.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Description: ${event.description}'),
              Text('Location: ${event.location}'),
              Text('Category: ${event.category}'),
              Text('Organizer: ${event.organizer}'),
              if (event.department != null) Text('Department: ${event.department}'),
              if (event.performances != null && event.performances!.isNotEmpty)
                Text('Performances: ${event.performances!.join(', ')}'),
              if (event.duration != null) Text('Duration: ${event.duration} days'),
              if (event.notes != null) Text('Notes: ${event.notes}'),
              Text('Date: ${event.date.toLocal().toString().split(" ")[0]}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showUpdateDialog(BuildContext context, Event event) {
    final titleController = TextEditingController(text: event.title);
    final descriptionController = TextEditingController(text: event.description);
    final locationController = TextEditingController(text: event.location);
    final categoryController = TextEditingController(text: event.category);
    final organizerController = TextEditingController(text: event.organizer);
    final departmentController = TextEditingController(text: event.department ?? '');
    final performanceController = TextEditingController(text: event.performances?.join('\n') ?? '');
    final durationController = TextEditingController(text: event.duration ?? '');
    final notesController = TextEditingController(text: event.notes ?? '');

    DateTime selectedDate = event.date;
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(event.date);

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Update Event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextFormField(
                  controller: descriptionController,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 3,
                ),
                TextFormField(
                  controller: locationController,
                  decoration: const InputDecoration(labelText: 'Venue'),
                ),
                TextFormField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                TextFormField(
                  controller: organizerController,
                  decoration: const InputDecoration(labelText: 'Organizer'),
                ),
                TextFormField(
                  controller: departmentController,
                  decoration: const InputDecoration(labelText: 'Department'),
                ),
                TextFormField(
                  controller: performanceController,
                  decoration: const InputDecoration(labelText: 'Performance'),
                  maxLines: 2,
                ),
                TextFormField(
                  controller: durationController,
                  decoration: const InputDecoration(labelText: 'Duration (days)'),
                ),
                TextFormField(
                  controller: notesController,
                  decoration: const InputDecoration(labelText: 'Notes'),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Date',
                          hintText: selectedDate.toLocal().toString().split(' ')[0],
                        ),
                        onTap: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2101),
                          );
                          if (picked != null) {
                            setState(() => selectedDate = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Time',
                          hintText: selectedTime.format(context),
                        ),
                        onTap: () async {
                          final TimeOfDay? picked = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setState(() => selectedTime = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Show login dialog first
                final verified = await showDialog<bool>(
                  context: context,
                  builder: (_) => const LoginDialog(),
                );

                if (verified == true) {
                  final updatedEvent = Event(
                    id: event.id,
                    title: titleController.text,
                    description: descriptionController.text,
                    date: DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    ),
                    location: locationController.text,
                    category: categoryController.text,
                    organizer: organizerController.text,
                    imagePath: event.imagePath,
                    imageBase64: event.imageBase64,
                    participants: event.participants,
                    feedback: event.feedback,
                    activityPreferences: event.activityPreferences,
                    isUnplanned: event.isUnplanned,
                    city: event.city,
                    timeZone: event.timeZone,
                    department: departmentController.text.isEmpty ? null : departmentController.text,
                    performances: performanceController.text.isEmpty
                        ? null
                        : performanceController.text.split('\n').where((p) => p.isNotEmpty).toList(),
                    duration: durationController.text.isEmpty ? null : durationController.text,
                    notes: notesController.text.isEmpty ? null : notesController.text,
                    createdBy: event.createdBy,
                    eventType: event.eventType,
                    eventDetails: event.eventDetails,
                  );

                  await Provider.of<EventProvider>(context, listen: false).updateEvent(updatedEvent);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Event updated successfully!')),
                  );
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, Event event) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Delete "${event.title}" ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              // Show login dialog first for verification
              final verified = await showDialog<bool>(
                context: context,
                builder: (_) => const LoginDialog(),
              );

              if (verified == true) {
                await Provider.of<EventProvider>(context, listen: false).deleteEvent(event.id);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Event deleted successfully!')),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showUpdateDialogForRecent(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Admin Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text == 'noreenaslam.edu11@gmail.com' && passwordController.text == '12345678910') {
                Navigator.pop(context);
                _showUpdateDialog(context, event);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid credentials!')),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  void _showUpdateDialogForAll(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Admin Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text == 'noreenaslam.edu11@gmail.com' && passwordController.text == '12345678910') {
                Navigator.pop(context);
                _showUpdateDialog(context, event);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid credentials!')),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialogForRecent(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Admin Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text == 'noreenaslam.edu11@gmail.com' && passwordController.text == '12345678910') {
                await eventProvider.deleteEvent(event.id);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Event deleted successfully!')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid credentials!')),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialogForAll(BuildContext context, Event event, AuthProvider authProvider, EventProvider eventProvider) {
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Admin Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailController.text == 'noreenaslam.edu11@gmail.com' && passwordController.text == '12345678910') {
                await eventProvider.deleteEvent(event.id);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Event deleted successfully!')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invalid credentials!')),
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeIcon({required IconData icon, required int count, required VoidCallback onPressed}) {
    return Stack(
      children: [
        IconButton(
          icon: Icon(icon, color: Colors.white),
          onPressed: onPressed,
        ),
        if (count > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(
                minWidth: 16,
                minHeight: 16,
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
