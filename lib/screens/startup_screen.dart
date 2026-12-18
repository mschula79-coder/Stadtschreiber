import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stadtschreiber/widgets/app_root.dart';

import 'welcome_screen.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  bool _loading = true;
  // TODO umstellen auf false?
  bool _showWelcome = true;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();

    final hasSeenWelcome = prefs.getBool('has_seen_welcome') ?? false;

    if (!mounted) {
      return;
    }

    setState(() {
      _showWelcome = !hasSeenWelcome;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_showWelcome) {
      return const WelcomeScreen();
    }

    return const AppRoot();
  }
}
