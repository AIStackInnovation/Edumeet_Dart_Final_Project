import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/responsive.dart';

import '../services/api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/toast.dart';

/// Login — JodeTX glass-card design. All auth logic preserved.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fillDemo(String role) {
    setState(() {
      _email.text = '$role@edumeet.dev';
      _password.text = 'password123';
    });
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      toast.error('Enter your email and password');
      return;
    }
    setState(() => _loading = true);
    try {
      await context
          .read<AuthProvider>()
          .login(_email.text.trim(), _password.text);
      if (!mounted) return;
      toast.success('Welcome back!');
      final from = GoRouterState.of(context).uri.queryParameters['from'];
      context.go(from != null && from.isNotEmpty ? from : '/catalog');
    } on ApiError catch (e) {
      toast.error(e.message);
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('Connection refused') ||
          msg.contains('SocketException')) {
        toast.error('Cannot reach server. Check your connection.');
      } else {
        toast.error('Could not log in: $msg');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = sizeOf(context) == ScreenSize.mobile;
    final hPad = isMobile ? 16.0 : 24.0;
    return AppScaffold(
      body: ParticleBackground(
        child: AuroraBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                    horizontal: hPad, vertical: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: cardMaxWidth(context)),
                child: GlassCard(
                  padding: const EdgeInsets.all(32),
                  radius: AppRadius.xl2,
                  boxShadow: AppShadows.cardHover,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── Header ────────────────────────────────────────
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: kBrandGradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.school_rounded,
                                color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome back',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : AppColors.primaryNavy,
                                ),
                              ),
                              Text(
                                'Log in to continue learning.',
                                style: TextStyle(
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white70
                                      : AppColors.ink500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // ── Form ─────────────────────────────────────────
                      AppInput(
                        label: 'Email',
                        controller: _email,
                        hint: 'you@example.com',
                        keyboardType: TextInputType.emailAddress,
                        prefix: const Icon(Icons.email_outlined,
                            size: 18, color: AppColors.ink400),
                      ),
                      const SizedBox(height: 16),
                      AppInput(
                        label: 'Password',
                        controller: _password,
                        hint: '••••••••',
                        obscureText: true,
                        prefix: const Icon(Icons.lock_outline_rounded,
                            size: 18, color: AppColors.ink400),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        fullWidth: true,
                        loading: _loading,
                        onPressed: _submit,
                        size: ButtonSize.lg,
                        child: const Text('Log in'),
                      ),

                       SizedBox(height: 20),
                       Row(children: [
                        Expanded(child: Divider(color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkLine : AppColors.line)),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'Demo accounts',
                            style: TextStyle(
                                fontSize: 12, color: AppColors.ink400),
                          ),
                        ),
                        Expanded(child: Divider(color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkLine : AppColors.line)),
                      ]),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              variant: ButtonVariant.secondary,
                              size: ButtonSize.sm,
                              onPressed: () => _fillDemo('student'),
                              child: const Text('Student'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppButton(
                              variant: ButtonVariant.secondary,
                              size: ButtonSize.sm,
                              onPressed: () => _fillDemo('teacher'),
                              child: const Text('Teacher'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          Text("Don't have an account? ",
                              style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : AppColors.ink500)),
                          GestureDetector(
                            onTap: () => context.go('/signup'),
                            child: const Text(
                              'Sign up',
                              style: TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0.95, 0.95),
                      end: const Offset(1.0, 1.0),
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                    )
                    .fadeIn(duration: const Duration(milliseconds: 400)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
