import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../services/api.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_input.dart';
import '../widgets/aurora_background.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';

/// Login — ported from pages/LoginPage.tsx (incl. demo-account quick fill).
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
    } catch (_) {
      toast.error('Could not log in. Try again.');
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
              width: 420,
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
                  const Text('Welcome back',
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('Log in to continue learning.',
                      style: TextStyle(color: AppColors.ink500)),
                  const SizedBox(height: 22),
                  AppInput(
                    label: 'Email',
                    controller: _email,
                    hint: 'you@example.com',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 14),
                  AppInput(
                    label: 'Password',
                    controller: _password,
                    hint: '\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022',
                    obscureText: true,
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    fullWidth: true,
                    loading: _loading,
                    onPressed: _submit,
                    child: const Text('Log in'),
                  ),
                  const SizedBox(height: 18),
                  const Row(children: [
                    Expanded(child: Divider(color: AppColors.line)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('Demo accounts',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.ink400)),
                    ),
                    Expanded(child: Divider(color: AppColors.line)),
                  ]),
                  const SizedBox(height: 12),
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
                      const SizedBox(width: 8),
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
                      const Text("Don't have an account? ",
                          style: TextStyle(color: AppColors.ink500)),
                      GestureDetector(
                        onTap: () => context.go('/signup'),
                        child: const Text('Sign up',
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
