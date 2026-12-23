import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/views/views.dart';

/// Sends visitors who cannot sign up from their country to the login screen.
class SignupGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (FlavorConfig.signupAllowed) return null;
    return RouteSettings(name: VIEWS.login.path);
  }
}
