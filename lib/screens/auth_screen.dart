import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:nextcolor/config/app_mode.dart';
import 'package:nextcolor/screens/crash_reports_screen.dart';
import 'package:nextcolor/screens/start_page_screen.dart';
import 'package:nextcolor/widgets/logo_widget.dart';
import 'package:url_launcher/url_launcher.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;
  bool _agreedToTerms = false;
  bool _passwordVisible = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isRegister) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_emailController.text.trim().isEmpty) {
      setState(
          () => _error = 'Enter your email address to reset your password.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset email sent')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _useWithoutAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use without account?'),
        content: const Text(
            'Your sessions stay on this phone and are not synced. They are '
            'only backed up if Android backup is turned on in your phone\'s '
            'settings. You can\'t share activities or locations. Nextcolor '
            'sends no crash reports. Google Maps may collect technical data '
            'when you open a map.\n\n'
            'You can sign in later from the menu and move your data with '
            '"Export your data" and "Import your data".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await switchMode(context, localOnly: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Local mode has no accounts.
    if (!accountMode) return const StartPageScreen();

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          if (crashReportsChoice == null) {
            return CrashReportsScreen(onChoice: (allowed) async {
              await setCrashReportsChoice(allowed);
              if (mounted) setState(() {});
            });
          }
          return const StartPageScreen();
        }

        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const NextColorLogo(size: 160, animate: false),
                    const SizedBox(height: 32),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _isRegister ? 'Create account' : 'Sign in',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              obscureText: !_passwordVisible,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  icon: Icon(_passwordVisible
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded),
                                  tooltip: _passwordVisible
                                      ? 'Hide password'
                                      : 'Show password',
                                  onPressed: () => setState(() =>
                                      _passwordVisible = !_passwordVisible),
                                ),
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                            if (_isRegister) ...[
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Checkbox(
                                    value: _agreedToTerms,
                                    onChanged: (v) => setState(
                                        () => _agreedToTerms = v ?? false),
                                  ),
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          const TextSpan(
                                              text: 'I agree to the '),
                                          TextSpan(
                                            text: 'Terms of Service',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                            recognizer: TapGestureRecognizer()
                                              ..onTap = () => launchUrl(Uri.parse(
                                                  'https://nextcolor.app/terms-of-service.html')),
                                          ),
                                          const TextSpan(text: ' and '),
                                          TextSpan(
                                            text: 'Privacy Policy',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                            recognizer: TapGestureRecognizer()
                                              ..onTap = () => launchUrl(Uri.parse(
                                                  'https://nextcolor.app/privacy-policy.html')),
                                          ),
                                        ],
                                      ),
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed:
                                  _loading || (_isRegister && !_agreedToTerms)
                                      ? null
                                      : _submit,
                              child: _loading
                                  ? NextColorLoader(
                                      size: 20,
                                      label: _isRegister
                                          ? "Creating account..."
                                          : "Signing in...")
                                  : Text(_isRegister
                                      ? 'Create account'
                                      : 'Sign in'),
                            ),
                            if (!_isRegister) ...[
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: _resetPassword,
                                child: const Text('Forgot password?'),
                              ),
                            ],
                            const Divider(height: 24),
                            TextButton(
                              onPressed: () => setState(() {
                                _isRegister = !_isRegister;
                                _agreedToTerms = false;
                                _error = null;
                              }),
                              child: Text(
                                _isRegister
                                    ? 'Already have an account? Sign in'
                                    : 'No account? Register',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.phone_android_rounded),
                      label: const Text('Use without account'),
                      onPressed: _useWithoutAccount,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => launchUrl(
                          Uri.parse('https://nextcolor.app/impressum.html')),
                      child: const Text(
                        'Impressum',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
