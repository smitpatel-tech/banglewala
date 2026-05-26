import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../auth/providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeBangle;
  late Animation<double> _fadeText;
  late Animation<double> _shimmerPosition;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );

    _fadeBangle = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.3, curve: Curves.easeIn),
      ),
    );

    _shimmerPosition = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 0.9, curve: Curves.easeInOut),
      ),
    );

    _fadeText = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.8, 1.0, curve: Curves.easeIn),
      ),
    );

    _controller.forward().then((_) {
      // Delay slightly after animation completes before checking auth
      Future.delayed(const Duration(milliseconds: 200), () {
        if (!mounted) return;
        final authState = ref.read(authProvider);
        if (authState is AuthAuthenticated) {
          context.go('/manufacturing');
        } else if (authState is AuthUnauthenticated) {
          context.go('/login');
        } else {
          // If still loading, wait for authState to change
          // We can just rely on the router's redirect to catch us once loading is done,
          // but since we bypass redirect on /splash, we need to handle it.
          // Better yet, redirect bypass logic in router should handle it.
          // Wait, if it's still loading, let's wait a bit.
          ref.listenManual(authProvider, (prev, next) {
            if (next is AuthAuthenticated) {
              context.go('/manufacturing');
            } else if (next is AuthUnauthenticated) {
              context.go('/login');
            }
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primary,
              AppColors.primaryContainer.withValues(alpha: 0.5),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Bangle Icon with Shimmer
            FadeTransition(
              opacity: _fadeBangle,
              child: AnimatedBuilder(
                animation: _shimmerPosition,
                builder: (context, child) {
                  return ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (bounds) {
                      return LinearGradient(
                        stops: const [0.0, 0.5, 1.0],
                        colors: [
                          Colors.amber.shade500,
                          Colors.white,
                          Colors.amber.shade500,
                        ],
                        begin: Alignment(
                            _shimmerPosition.value - 1, _shimmerPosition.value - 1),
                        end: Alignment(
                            _shimmerPosition.value, _shimmerPosition.value),
                      ).createShader(bounds);
                    },
                    child: child,
                  );
                },
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.amber.shade500,
                      width: 12,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            // Text
            FadeTransition(
              opacity: _fadeText,
              child: const Column(
                children: [
                  Text(
                    'BangleERP',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'બંગડી ERP',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
