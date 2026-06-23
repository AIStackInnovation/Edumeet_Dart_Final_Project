import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';

/// Signup — ported from pages/SignupPage.tsx.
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
      context.go('/catalog');
    } on ApiError catch (e) {
      toast.error(e.message);
    } catch (_) {
      toast.error('Could not sign up. Try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: AuroraBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: 440,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl2),
                border: Border.all(color: AppColors.line),
                boxShadow: AppShadows.cardHover,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Create your account',
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Start learning or teaching today.',
                      style: TextStyle(color: AppColors.ink500)),
                  const SizedBox(height: 22),
                  AppInput(label: 'Full name', controller: _name),
                  const SizedBox(height: 14),
                  AppInput(
                    label: 'Email',
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),
                  AppInput(
                    label: 'Password',
                    controller: _password,
                    obscureText: true,
                  ),
                  const SizedBox(height: 16),
                  const Text('I want to',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink700)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _RoleOption(
                          label: 'Learn',
                          icon: Icons.school_rounded,
                          selected: _role == Role.student,
                          onTap: () => setState(() => _role = Role.student),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RoleOption(
                          label: 'Teach',
                          icon: Icons.cast_for_education_rounded,
                          selected: _role == Role.teacher,
                          onTap: () => setState(() => _role = Role.teacher),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    fullWidth: true,
                    loading: _loading,
                    onPressed: _submit,
                    child: const Text('Sign up'),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Already have an account? ',
                          style: TextStyle(color: AppColors.ink500)),
                      GestureDetector(
                        onTap: () => context.go('/login'),
                        child: const Text('Log in',
                            style: TextStyle(
                                color: AppColors.brand600,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected ? AppColors.brand50 : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? AppColors.brand500 : AppColors.line,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon,
                color: selected ? AppColors.brand600 : AppColors.ink400),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color:
                        selected ? AppColors.brand700 : AppColors.ink600)),
          ],
        ),
      ),
    );
  }
}
