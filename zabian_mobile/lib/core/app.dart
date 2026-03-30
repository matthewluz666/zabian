import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screens/dashboard/dashboard_screen.dart';
import 'theme.dart';

class ZabianApp extends ConsumerWidget {
  const ZabianApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ZABIAN',
      debugShowCheckedModeBanner: false,
      theme: ZabianTheme.dark,
      home: const DashboardScreen(),
    );
  }
}
