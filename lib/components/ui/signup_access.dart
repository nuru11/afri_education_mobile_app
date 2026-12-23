import 'package:flutter/material.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/services/api/feature_flags.dart';

/// Rebuilds its content whenever [FlavorConfig.signupAllowed] changes.
///
/// The visitor's country can change while the app is running (a VPN, travel),
/// so it is rechecked when this appears and when the app returns to the front.
class SignupAccess extends StatefulWidget {
  const SignupAccess({super.key, required this.builder});

  final WidgetBuilder builder;

  @visibleForTesting
  static Future<void> Function() refresh = _refreshFromServer;

  static Future<void> _refreshFromServer() => FeatureFlagsService()
      .refreshSignupAllowed(FlavorConfig.backendAppPackage);

  static Future<void>? _pending;

  /// Several of these can be on screen at once; they share one request.
  static void _recheck() {
    _pending ??= refresh().whenComplete(() => _pending = null);
  }

  @override
  State<SignupAccess> createState() => _SignupAccessState();
}

class _SignupAccessState extends State<SignupAccess> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: SignupAccess._recheck);
    SignupAccess._recheck();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: FlavorConfig.signupAllowedNotifier,
      builder: (context, _, _) => widget.builder(context),
    );
  }
}
