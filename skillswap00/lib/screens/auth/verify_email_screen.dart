import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/data.dart';
import 'auth_widgets.dart';
import 'create_new_password_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final String? demoCode;

  const VerifyEmailScreen({
    super.key,
    this.email = '',
    this.demoCode,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _codeController = TextEditingController();
  final _focusNode = FocusNode();
  bool _isVerifying = false;
  bool _isResending = false;
  String? _activeDemoCode;

  @override
  void initState() {
    super.initState();
    _activeDemoCode = widget.demoCode;
    _codeController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the 6-digit verification code.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isVerifying = true);
    try {
      final valid = await AppState.instance.auth.verifyPasswordResetCode(
        email: widget.email,
        code: code,
      );
      if (!mounted) return;
      if (!valid) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid verification code. Please try again.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CreateNewPasswordScreen(email: widget.email),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    if (widget.email.isEmpty || _isResending) return;
    setState(() => _isResending = true);
    try {
      final newCode = await AppState.instance.auth.requestPasswordReset(
        email: widget.email,
      );
      if (!mounted) return;
      setState(() => _activeDemoCode = newCode);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('New verification code generated: $newCode'),
          backgroundColor: const Color(0xFF7555F6),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codeText = _codeController.text;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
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
                        'Verify Email',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF141A28),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.email.isEmpty
                            ? 'We\'ve sent a 6-digit code to\nyour email address. Please\nenter it below to continue.'
                            : 'We\'ve sent a 6-digit code to\n${widget.email}. Please\nenter it below to continue.',
                        style: const TextStyle(fontSize: 14, color: Color(0xFF737A8C)),
                      ),
                      if (_activeDemoCode != null) ...[
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () {
                            _codeController.text = _activeDemoCode!;
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F0FF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Firebase Verification Code: $_activeDemoCode (tap to fill)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7555F6),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const Text(
                        'Verification Code',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF141A28),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _focusNode.requestFocus(),
                        child: Stack(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: List.generate(6, (index) {
                                final char =
                                    index < codeText.length ? codeText[index] : '';
                                final isCurrent = index == codeText.length &&
                                    _focusNode.hasFocus;
                                return Container(
                                  width: 45,
                                  height: 52,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: isCurrent || char.isNotEmpty
                                          ? const Color(0xFF7555F6)
                                          : const Color(0xFFE2E4EB),
                                      width: isCurrent ? 2 : 1.2,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    char.isNotEmpty ? char : (isCurrent ? '|' : ''),
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: char.isNotEmpty
                                          ? FontWeight.bold
                                          : FontWeight.w300,
                                      color: char.isNotEmpty
                                          ? const Color(0xFF141A28)
                                          : const Color(0xFF7555F6),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            Opacity(
                              opacity: 0,
                              child: TextField(
                                controller: _codeController,
                                focusNode: _focusNode,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: const InputDecoration(
                                  counterText: '',
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      buildButton(
                        'Verify',
                        _isVerifying ? null : _verify,
                        isLoading: _isVerifying,
                      ),
                      const SizedBox(height: 16),
                      Column(
                        children: [
                          const Center(
                            child: Text(
                              "Didn't receive the code?",
                              style: TextStyle(color: Color(0xFF8C8D9E), fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: GestureDetector(
                              onTap: _resend,
                              child: Text(
                                _isResending ? 'Sending...' : 'Resend',
                                style: const TextStyle(
                                  color: Color(0xFF7555F6),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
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
