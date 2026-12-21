import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:nextcolor/data/account_deletion.dart';
import 'package:nextcolor/providers/provider_appuser.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> _showEditNameDialog(String currentName) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController(text: currentName);
        return AlertDialog(
          title: const Text('Change name'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Enter name'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newName == null || newName.isEmpty || !mounted) return;
    try {
      await _auth.currentUser?.updateDisplayName(newName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Name updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating name: $e')),
        );
      }
    }
  }

  void _signOut() async {
    await _auth.signOut();
    if (mounted) Navigator.of(context).pop();
  }

  bool _deleting = false;

  /// Asks for the password, so deleting is confirmed and Firebase's "sign in
  /// again" requirement for deleting an account is met before any data is
  /// touched. Returns null when cancelled.
  Future<String?> _confirmDeletionDialog() {
    return showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Delete account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'This permanently deletes your account and all your data: '
                  'sessions, your activities and locations, and '
                  'notifications. It cannot be undone.\n\n'
                  'Export your data first if you want to keep it.\n\n'
                  'Enter your password to confirm.'),
              TextField(
                controller: controller,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Password'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _deleteAccount() async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) return;

    final password = await _confirmDeletionDialog();
    if (password == null || password.isEmpty || !mounted) return;

    setState(() => _deleting = true);
    try {
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password));
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _deleting = false);
      _showMessage(e.code == 'wrong-password' || e.code == 'invalid-credential'
          ? 'Wrong password. Nothing was deleted.'
          : 'Could not confirm your password (${e.code}). Nothing was deleted.');
      return;
    }

    try {
      // Data first: once the sign-in is gone, the rules no longer let anyone
      // but an admin delete it.
      await deleteUserData(user.uid);
      await user.delete();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(
          content: Text('Your account and data were deleted.')));
    } catch (e) {
      if (mounted) setState(() => _deleting = false);
      _showMessage('Deleting your account failed: $e\n'
          'Check your connection and try again.');
    }
  }

  Widget _infoBlock(String label, String value, {VoidCallback? onEdit}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (onEdit != null)
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity:
                      const VisualDensity(horizontal: -4, vertical: -4),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onEdit,
                child: const Text('edit'),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value.isEmpty ? '—' : value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appUser = context.watch<AppUser>();
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('User Profile'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _signOut,
        icon: const Icon(Icons.logout_rounded),
        label: const Text('Sign out'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoBlock('Email', appUser.emailAddress),
                const SizedBox(height: 12),
                _infoBlock(
                  'Name',
                  appUser.name,
                  onEdit: () => _showEditNameDialog(appUser.name),
                ),
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Theme.of(context).colorScheme.error, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Deleting your account is permanent and cannot be undone. All your data will be lost.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  icon: _deleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.delete_forever_rounded),
                  style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error),
                  onPressed: _deleting ? null : _deleteAccount,
                  label: Text(_deleting ? 'Deleting…' : 'Delete account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
