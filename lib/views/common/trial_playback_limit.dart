import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Closes an open video, note, or exam when the trial uptime deadline passes.
class TrialPlaybackLimit extends StatefulWidget {
  final Duration? remaining;
  final Widget child;

  const TrialPlaybackLimit({super.key, required this.remaining, required this.child});

  @override
  State<TrialPlaybackLimit> createState() => _TrialPlaybackLimitState();
}

class _TrialPlaybackLimitState extends State<TrialPlaybackLimit> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final remaining = widget.remaining;
    if (remaining == null) return;
    _timer = Timer(remaining, _close);
  }

  void _close() {
    if (!mounted) return;
    Get.snackbar(
      'Trial ended',
      'The 24-hour unlock has ended.',
      backgroundColor: Colors.orange,
      colorText: Colors.white,
    );
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
