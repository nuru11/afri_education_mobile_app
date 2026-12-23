import 'dart:async';

import 'package:flutter/material.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/services/api/feature_flags.dart';

/// Rebuilds its content whenever [FlavorConfig.signupAllowed] changes, which
/// also decides whether parent mode is available.
///
/// The visitor's country can change while the app is running (a VPN, travel),
/// so it is rechecked when this appears and when the app returns to the front.
/// Failed checks are retried while this stays on screen.
class SignupAccess extends StatefulWidget {
  const SignupAccess({super.key, required this.builder});

  final WidgetBuilder builder;

  static const retryDelay = Duration(seconds: 5);

  /// Completes with false when the check failed and should be retried.
  @visibleForTesting
  static Future<bool> Function() refresh = _refreshFromServer;

  static Future<bool> _refreshFromServer() => FeatureFlagsService()
      .refreshSignupAllowed(FlavorConfig.backendAppPackage);

  @override
  State<SignupAccess> createState() => _SignupAccessState();
}

class _SignupAccessState extends State<SignupAccess> {
  late final AppLifecycleListener _lifecycle;
  Timer? _retry;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _recheck);
    _recheck();
  }

  Future<void> _recheck() async {
    _retry?.cancel();
    final succeeded = await SignupAccess.refresh();
    if (succeeded || !mounted) return;
    _retry?.cancel();
    _retry = Timer(SignupAccess.retryDelay, _recheck);
  }

  @override
  void dispose() {
    _retry?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool?>(
      valueListenable: FlavorConfig.signupAllowedNotifier,
      builder: (context, _, _) => widget.builder(context),
    );
  }
}
