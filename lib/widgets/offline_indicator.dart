import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/connectivity_service.dart';

/// A banner that slides in at the top of the screen when the device is offline.
///
/// Uses [ConnectivityService] to react to connectivity state changes.
/// Displays "You are offline" with an icon, and auto-hides when connectivity
/// is restored.
class OfflineIndicator extends StatelessWidget {
  const OfflineIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectivityService>(
      builder: (context, connectivity, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: connectivity.isOffline
              ? const _OfflineBanner(key: ValueKey('offline-banner'))
              : const SizedBox.shrink(key: ValueKey('online')),
        );
      },
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.grey[800],
      child: SafeArea(
        bottom: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(
              'You are offline',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
