import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      final isLoggedIn = ref.read(authProvider).isAuthenticated;
      context.go(isLoggedIn ? '/home' : '/login');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFD6D6D6),
      body: Center(
        child: Container(
          width: 112,
          height: 112,
          decoration: const BoxDecoration(
            color: Color(0xFFE06D6D),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.directions_run,
            size: 56,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}