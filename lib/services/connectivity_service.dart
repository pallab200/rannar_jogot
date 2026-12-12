import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Service that monitors network connectivity state using connectivity_plus.
///
/// Exposes a stream-based API so listeners (providers, widgets) can react
/// to connectivity changes. When offline, the app shows an indicator and
/// keeps showing the cached videos.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<ConnectivityResult>? _subscription;

  bool _isOffline = false;

  /// Whether the device currently has no network connectivity.
  bool get isOffline => _isOffline;

  /// Initialize the service: check current state and subscribe to changes.
  Future<void> initialize() async {
    try {
      _updateStatus(await _connectivity.checkConnectivity());
    } catch (e) {
      debugPrint('ConnectivityService: Failed to check initial status: $e');
    }

    _subscription = _connectivity.onConnectivityChanged.listen(
      _updateStatus,
      onError: (Object error) {
        debugPrint('ConnectivityService: Stream error: $error');
      },
    );
  }

  void _updateStatus(ConnectivityResult result) {
    final offline = result == ConnectivityResult.none;

    if (offline != _isOffline) {
      _isOffline = offline;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
