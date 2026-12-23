import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/services/api/api.dart';
import 'package:vector_academy/utils/storages/config.dart';
import 'package:vector_academy/utils/utils.dart';

/// Query params the Study hub APIs need so the backend can honor the
/// Android/iOS planner-free checkboxes.
Map<String, dynamic> plannerAccessQueryParameters() {
  return {
    'app_package': backendAppPackage,
    'platform': is_ios ? 'ios' : 'android',
  };
}

class FeatureFlagsService {
  final ApiClient _apiClient = ApiClient();

  /// Loads the admin parent-mode switch before the first route is chosen.
  /// A failed request keeps the last saved value. With no saved value, parent
  /// mode stays available on Entrance and Ministry.
  /// Also caches the planner-free switch for this platform.
  Future<void> loadParentMode(String appPackage) async {
    FlavorConfig.remoteParentModeEnabled =
        ConfigPreference.getCachedShowParentMode();
    FlavorConfig.remotePlannerFree =
        ConfigPreference.getCachedPlannerFree() ?? false;
    try {
      final response = await _apiClient.get(
        '/app/feature-flags/',
        authenticated: false,
        queryParameters: {
          'app_package': appPackage,
          'platform': is_ios ? 'ios' : 'android',
        },
      );
      final data = response.data;
      if (response.statusCode == 200 && data is Map) {
        if (data.containsKey('show_parent_mode')) {
          final show = data['show_parent_mode'] == true;
          FlavorConfig.remoteParentModeEnabled = show;
          await ConfigPreference.setCachedShowParentMode(show);
        }
        if (data.containsKey('planner_free')) {
          final plannerFree = data['planner_free'] == true;
          FlavorConfig.remotePlannerFree = plannerFree;
          await ConfigPreference.setCachedPlannerFree(plannerFree);
        }
        FlavorConfig.signupAllowed = data['signup_allowed'] == true;
      }
    } catch (_) {}
  }

  static int _latestSignupCheck = 0;

  /// Rechecks only the signup switch. A failed request keeps the current value
  /// and returns false so the caller can retry.
  Future<bool> refreshSignupAllowed(String appPackage) async {
    final check = ++_latestSignupCheck;
    try {
      final response = await _apiClient.get(
        '/app/feature-flags/',
        authenticated: false,
        queryParameters: {
          'app_package': appPackage,
          'platform': is_ios ? 'ios' : 'android',
        },
      );
      // A slow answer from before a network change must not win.
      if (check != _latestSignupCheck) return true;
      final data = response.data;
      if (response.statusCode == 200 && data is Map) {
        FlavorConfig.signupAllowed = data['signup_allowed'] == true;
        return true;
      }
      logger.w('Signup check failed: HTTP ${response.statusCode}');
    } catch (e) {
      logger.w('Signup check failed: $e');
    }
    return check != _latestSignupCheck;
  }

  /// Missing row, unknown package, and request failures all hide the button.
  /// Platform follows the compile-time [is_ios] switch, not the device OS.
  Future<bool> showAgentButton(String appPackage) async {
    try {
      final response = await _apiClient.get(
        '/app/feature-flags/',
        authenticated: false,
        queryParameters: {
          'app_package': appPackage,
          'platform': is_ios ? 'ios' : 'android',
        },
      );
      if (response.statusCode == 200 && response.data is Map) {
        return response.data['show_agent_button'] == true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }
}
