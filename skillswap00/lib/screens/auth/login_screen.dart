import 'package:flutter/material.dart';
import '../../data/data.dart';
import '../admin/admin_panel_screen.dart';
import '../dashboard/dashboard_screen.dart';
import 'auth_widgets.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController(text: 'sarah.j@uxdesign.com');
  final _passwordController = TextEditingController(text: '123456');
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin({bool asAdmin = false}) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showError('Please enter your email and password.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (!asAdmin) {
        try {
          final settings = await AppState.instance.admin.getSettings();
          if (settings.maintenanceMode) {
            final users = await AppState.instance.users.getUsers(query: email);
            final isAdminUser = users.any(
              (u) =>
                  u.email.trim().toLowerCase() == email.toLowerCase() &&
                  u.isAdmin,
            );
            if (!isAdminUser) {
              throw Exception(
                'Platform is currently under maintenance. Please try again later.',
              );
            }
          }
        } catch (e) {
          if (e.toString().contains('under maintenance')) rethrow;
        }
      }
      final user = await AppState.instance.login(
        email: email,
        password: password,
        requireAdmin: asAdmin,
      );
      if (!mounted) return;
      final target = (asAdmin || user.isAdmin)
          ? const AdminPanelScreen()
          : const SkillSwapDashboard();
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => target));
    } catch (e) {
      if (mounted) {
        _showError(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  void _fillDemo(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 24),
                      buildIconBubble(Icons.badge_outlined),
                      const SizedBox(height: 24),
                      const Text(
                        'Welcome',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF141A28),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sign in to continue your learning\njourney.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF737A8C),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _DemoPill(
                            label: 'Sarah (Mentor)',
                            onTap: () =>
                                _fillDemo('sarah.j@uxdesign.com', '123456'),
                          ),
                          _DemoPill(
                            label: 'Admin',
                            onTap: () =>
                                _fillDemo('john@skillswap.com', 'admin123'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      buildField(
                        'Email Address',
                        'name@example.com',
                        icon: Icons.mail_outline,
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 16),
                      buildField(
                        'Password',
                        '••••••••',
                        icon: Icons.lock_outline,
                        isPassword: true,
                        controller: _passwordController,
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ForgotPasswordScreen(),
                              ),
                            );
                          },
                          child: const Text(
                            'Forgot Password?',
                            style: TextStyle(
                              color: Color(0xFF7555F6),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      buildButton(
                        'Login',
                        _isLoading ? null : () => _handleLogin(),
                        isLoading: _isLoading,
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: _isLoading
                              ? null
                              : () async {
                                  if (_emailController.text.trim() !=
                                          'john@skillswap.com' ||
                                      _passwordController.text == '123456' ||
                                      _passwordController.text.isEmpty) {
                                    _fillDemo('john@skillswap.com', 'admin123');
                                  }
                                  await _handleLogin(asAdmin: true);
                                },
                          icon: const Icon(
                            Icons.admin_panel_settings_rounded,
                            color: Color(0xFF141A28),
                            size: 18,
                          ),
                          label: const Text(
                            'Login as Admin',
                            style: TextStyle(
                              color: Color(0xFF141A28),
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Color(0xFFE2E8F0),
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              "Don't have an account? ",
                              style: TextStyle(
                                color: Color(0xFF8C8D9E),
                                fontSize: 13,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SignUpScreen(),
                                  ),
                                );
                              },
                              child: const Text(
                                "Sign Up",
                                style: TextStyle(
                                  color: Color(0xFF7555F6),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _DemoPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}
