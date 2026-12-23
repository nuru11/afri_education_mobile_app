import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/services/api/api.dart';
import 'package:vector_academy/utils/constants/constants.dart';
import 'package:vector_academy/utils/storages/config.dart';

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
    FlavorConfig.signupAllowed =
        ConfigPreference.getCachedSignupAllowed() ?? true;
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
        await _applySignupAllowed(data);
      }
    } catch (_) {}
  }

  /// Rechecks only the signup switch. A failed request keeps the current value.
  Future<void> refreshSignupAllowed(String appPackage) async {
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
        await _applySignupAllowed(data);
      }
    } catch (_) {}
  }

  Future<void> _applySignupAllowed(Map data) async {
    final allowed = data['signup_allowed'];
    if (allowed is! bool) return;
    FlavorConfig.signupAllowed = allowed;
    await ConfigPreference.setCachedSignupAllowed(allowed);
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
        await _applySignupAllowed(response.data as Map);
        return response.data['show_agent_button'] == true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }
}
