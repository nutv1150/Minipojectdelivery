import 'package:flutter/material.dart';
import 'package:flutter_features/pages/create_shipment.dart';
import 'package:flutter_features/pages/map_picker.dart';
import 'package:flutter_features/pages/my_shipments.dart';
import 'package:flutter_features/pages/register_rider.dart';
import 'package:flutter_features/pages/register_user.dart';
import 'package:flutter_features/pages/rider_home.dart';
import 'package:flutter_features/pages/rider_job_detail.dart';
import 'package:flutter_features/pages/rider_jobs.dart';
import 'package:flutter_features/pages/sender_shipments.dart';
import 'package:flutter_features/pages/track_shipment.dart';
import 'package:flutter_features/pages/user_home.dart';
import 'firebase.dart';
import 'pages/login.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.ensureInitialized();
  // Supabase
  await Supabase.initialize(
    url: 'https://djptgjvlrvdmuqnmqoho.supabase.co', // << ใส่ของคุณ
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRqcHRnanZscnZkbXVxbm1xb2hvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjEyMjM0ODMsImV4cCI6MjA3Njc5OTQ4M30.GllgZDAAJNGB63OZb_kE9Am1P25V_3kQiJsAcKOgVkY', // << ใส่ของคุณ
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Delivery App',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      initialRoute: '/login',
      routes: {
        '/login': (_) => const LoginPage(),
        '/register_user': (_) => const RegisterUserPage(),
        '/register_rider': (_) => const RegisterRiderPage(),
        '/map_picker': (_) => const MapPickerPage(),
        '/user_home': (_) => const UserHomePage(),
        '/rider_home': (_) => const RiderHomePage(),
        '/create_shipment': (_) => const CreateShipmentPage(),
        '/sender_shipments': (_) => const SenderShipmentsPage(),
        '/track_shipment': (_) => const TrackShipmentPage(),
        '/rider_jobs': (_) => const RiderJobsPage(),
        '/rider_job_detail': (_) => const RiderJobDetailPage(),
        '/my_shipments': (_) => const MyShipmentsPage(),
      },
    );
  }
}
