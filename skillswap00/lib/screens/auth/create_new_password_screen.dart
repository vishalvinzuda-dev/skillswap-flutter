import 'package:flutter/material.dart';
import '../../data/data.dart';
import 'auth_widgets.dart';
import 'email_verified_screen.dart';

class CreateNewPasswordScreen extends StatefulWidget {
  final String email;
  const CreateNewPasswordScreen({super.key, this.email = ''});

  @override
  State<CreateNewPasswordScreen> createState() => _CreateNewPasswordScreenState();
}

class _CreateNewPasswordScreenState extends State<CreateNewPasswordScreen> {
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final np = _newController.text;
    final cp = _confirmController.text;
    if (np.length < 6) {
      _showError('Password must be at least 6 characters.');
      return;
    }
    if (np != cp) {
      _showError('Passwords do not match.');
      return;
    }
    if (widget.email.isEmpty) {
      _showError('Missing email context.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await AppState.instance.auth.resetPassword(email: widget.email, newPassword: np);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EmailVerifiedScreen()),
      );
    } on ApiException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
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
                      const SizedBox(height: 12),
                      buildBackButton(context),
                      const SizedBox(height: 24),
                      buildIconBubble(Icons.key_rounded),
                      const SizedBox(height: 24),
                      const Text(
                        'Create New\nPassword',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF141A28),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your new password must be\ndifferent from previous used\npasswords.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF737A8C),
                        ),
                      ),
                      const SizedBox(height: 32),
                      buildField(
                        'New Password',
                        '••••••••',
                        isPassword: true,
                        controller: _newController,
                      ),
                      const SizedBox(height: 16),
                      buildField(
                        'Confirm Password',
                        '••••••••',
                        isPassword: true,
                        controller: _confirmController,
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      buildButton(
                        'Set Password',
                        _isSaving ? null : _submit,
                        isLoading: _isSaving,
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
