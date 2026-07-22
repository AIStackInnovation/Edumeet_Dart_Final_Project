import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../theme/responsive.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';

/// Signup — JodeTX glass-card design. All auth/role logic preserved.
class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  Role _role = Role.student;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _password.text.isEmpty) {
      toast.error('Please fill in all fields');
      return;
    }
    setState(() => _loading = true);
    try {
      await context.read<AuthProvider>().signup(
            _name.text.trim(),
            _email.text.trim(),
            _password.text,
            _role,
          );
      if (!mounted) return;
      toast.success('Account created!');
      final state = GoRouterState.of(context);
      final redirect = state.uri.queryParameters['redirect'] ?? state.uri.queryParameters['from'];
      final auth = context.read<AuthProvider>();
      final isTeacher = auth.user?.role == Role.teacher || auth.user?.role == Role.admin;
      if (redirect != null && redirect.isNotEmpty) {
        context.go(redirect);
      } else if (isTeacher) {
        context.go('/teach');
      } else {
        context.go('/catalog');
      }
    } on ApiError catch (e) {
      toast.error(e.message);
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('Connection refused') ||
          msg.contains('SocketException')) {
        toast.error('Cannot reach server. Check your connection.');
      } else {
        toast.error('Could not sign up: $msg');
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
      body: AuroraBackground(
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
                      // ── Header ───────────────────────────────────────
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
                                'Create your account',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : AppColors.primaryNavy,
                                ),
                              ),
                              Text(
                                'Start learning or teaching today.',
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
                        label: 'Full name',
                        controller: _name,
                        hint: 'Jane Smith',
                        prefix: const Icon(Icons.person_outline_rounded,
                            size: 18, color: AppColors.ink400),
                      ),
                      const SizedBox(height: 16),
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
                      const SizedBox(height: 20),

                      // ── Role toggle ──────────────────────────────────
                      Text(
                        'I want to',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white70
                              : AppColors.ink700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _RoleOption(
                              label: 'Learn',
                              icon: Icons.school_rounded,
                              selected: _role == Role.student,
                              onTap: () =>
                                  setState(() => _role = Role.student),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _RoleOption(
                              label: 'Teach',
                              icon: Icons.cast_for_education_rounded,
                              selected: _role == Role.teacher,
                              onTap: () =>
                                  setState(() => _role = Role.teacher),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      AppButton(
                        fullWidth: true,
                        loading: _loading,
                        onPressed: _submit,
                        size: ButtonSize.lg,
                        child: const Text('Create account'),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          Text('Already have an account? ',
                              style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : AppColors.ink500)),
                          GestureDetector(
                            onTap: () => context.go('/login'),
                            child: const Text(
                              'Log in',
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
    );
  }
}

class _RoleOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0x332E9AD3) : AppColors.brand50)
              : (isDark ? AppColors.darkSurface : AppColors.surface),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : (isDark ? AppColors.darkLine : AppColors.line),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected
                  ? (isDark ? Colors.white : AppColors.primaryNavy)
                  : (isDark ? Colors.white30 : AppColors.ink400),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected
                    ? (isDark ? Colors.white : AppColors.primaryNavy)
                    : (isDark ? Colors.white70 : AppColors.ink600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
