import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'firebase_options.dart';

import 'providers/auth_provider.dart';
import 'providers/event_provider.dart';
import 'providers/theme_provider.dart';
import 'services/notification_service.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/home_screen.dart';
import 'widgets/request_status_watcher.dart';
import 'screens/admin_panel.dart';
import 'screens/event_details_screen.dart';
import 'screens/user_profile_screen.dart';
import 'screens/add_event_screen.dart';
import 'screens/feedback_poll_screen.dart';
import 'screens/user_status_screen.dart';
import 'models/event.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await NotificationService().init();
  
  // Enable offline persistence only for mobile platforms
  if (!kIsWeb) {
    try {
      FirebaseDatabase.instance.setPersistenceEnabled(true);
      FirebaseDatabase.instance.setPersistenceCacheSizeBytes(10000000); // 10MB cache
    } catch (e) {
      debugPrint('Firebase persistence not available on this platform: $e');
    }
  }
  
  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProxyProvider<AuthProvider, EventProvider>(
          create: (context) => EventProvider(authProvider: Provider.of<AuthProvider>(context, listen: false)),
          update: (context, authProvider, previous) => previous ?? EventProvider(authProvider: authProvider),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Consumer<AuthProvider>(
          builder: (context, auth, _) {
            if (!auth.isInitialized) {
              return const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF5F2C82),
                  ),
                ),
              );
            }
            if (auth.isLoggedIn) {
              return const RequestStatusWatcher(child: HomeScreen());
            }
            // If they have an account, show Login. Otherwise, show Signup.
            return auth.hasAccount ? const LoginScreen() : const SignupScreen();
          },
        ),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/signup': (context) => const SignupScreen(),
          '/home': (context) => const HomeScreen(),
          '/admin': (context) => const AdminPanel(),
          '/add_event': (context) => const AddEventScreen(),
          '/event_details': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            if (args is String) {
              return EventDetailsScreen(eventId: args);
            } else {
              return const Scaffold(body: Center(child: Text('Error: Invalid event ID')));
            }
          },
          '/profile': (context) => const UserProfileScreen(),
          '/status': (context) => const UserStatusScreen(),
          '/feedback_poll': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            if (args is String) {
              return FeedbackPollScreen(eventId: args);
            } else {
              return const Scaffold(body: Center(child: Text('Error: Invalid event ID')));
            }
          },

        },
      ),
    );
  }
}
