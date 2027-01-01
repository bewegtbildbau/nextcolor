import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Asks once, after signing in, whether crash reports may be sent. Both
/// answers look the same on purpose: the choice has to be free.
class CrashReportsScreen extends StatefulWidget {
  final Future<void> Function(bool allowed) onChoice;

  const CrashReportsScreen({super.key, required this.onChoice});

  @override
  State<CrashReportsScreen> createState() => _CrashReportsScreenState();
}

class _CrashReportsScreenState extends State<CrashReportsScreen> {
  bool _saving = false;

  Future<void> _choose(bool allowed) async {
    setState(() => _saving = true);
    await widget.onChoice(allowed);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.bug_report_outlined, size: 48),
                const SizedBox(height: 16),
                Text('Send crash reports?',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall),
                const SizedBox(height: 16),
                const Text(
                    'If you agree, the app sends a report to Google (Firebase '
                    'Crashlytics) when something goes wrong. It contains the '
                    'error, your device model, the Android and app version '
                    'and a random installation ID. It helps to find and fix '
                    'bugs.\n\n'
                    'This is optional. You can change it at any time in the '
                    'menu under "Send crash reports".'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => launchUrl(
                      Uri.parse('https://nextcolor.app/privacy-policy.html')),
                  child: const Text('Privacy Policy'),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _saving ? null : () => _choose(true),
                  child: const Text('Send crash reports'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _saving ? null : () => _choose(false),
                  child: const Text('Don\'t send'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
