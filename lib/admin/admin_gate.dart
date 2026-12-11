import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/admin_auth_provider.dart';
import 'admin_repository.dart';
import 'admin_shell.dart';
import 'screens/admin_sign_in_screen.dart';

/// Entry point to the admin area (long press on the version in About).
/// Shows sign-in, a "not an admin" notice, or the admin panel.
class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AdminAuthProvider>(
      builder: (context, auth, _) {
        if (!auth.isAvailable) {
          return const _AdminMessageScreen(
            title: 'Admin panel is off',
            message:
                'Firebase is not set up in this build yet. Follow '
                'docs/ADMIN_PANEL_SETUP.md, then build the app again.',
          );
        }
        final user = auth.user;
        if (user == null) {
          return const AdminSignInScreen();
        }
        if (!auth.isAdmin) {
          return _NotAdminScreen(uid: user.uid, email: user.email ?? '');
        }
        return Provider<AdminRepository>(
          key: ValueKey(user.uid),
          create: (_) => AdminRepository(uid: user.uid),
          child: const AdminShell(),
        );
      },
    );
  }
}

class _AdminMessageScreen extends StatelessWidget {
  const _AdminMessageScreen({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
      ),
    );
  }
}

/// Shown to a signed-in account that isn't the admin. Shows the uid, which
/// is what the admin copies into AppConstants.adminUid and the rules.
class _NotAdminScreen extends StatelessWidget {
  const _NotAdminScreen({required this.uid, required this.email});

  final String uid;
  final String email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            "This account isn't an admin.",
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (email.isNotEmpty) Text('Signed in as $email'),
          const SizedBox(height: 16),
          Text('Account uid', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          SelectableText(uid, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy uid'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: uid));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('uid copied')),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'If this is your account, put this uid in AppConstants.adminUid '
            'and in firestore.rules, deploy the rules, and build again.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton.tonal(
            onPressed: () => context.read<AdminAuthProvider>().signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
