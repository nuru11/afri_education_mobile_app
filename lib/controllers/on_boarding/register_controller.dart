import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/models/models.dart';
import 'package:vector_academy/services/services.dart';
import 'package:vector_academy/services/api/exceptions.dart';
import 'package:vector_academy/utils/utils.dart';
import 'package:vector_academy/services/api/device.dart';
import 'package:vector_academy/views/views.dart';

class RegisterController extends GetxController {
  GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final otpController = TextEditingController();

  Grade? _selectedGrade;
  Grade? get selectedGrade => _selectedGrade;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isPasswordVisible = false;
  bool get isPasswordVisible => _isPasswordVisible;

  bool _isConfirmPasswordVisible = false;
  bool get isConfirmPasswordVisible => _isConfirmPasswordVisible;

  bool _allowStreamSelection = false;
  bool get allowStreamSelection => _allowStreamSelection;

  bool _hasAcceptedPrivacyPolicy = false;
  bool get hasAcceptedPrivacyPolicy => _hasAcceptedPrivacyPolicy;
  Map<String, dynamic>? _redirectArgs;

  // Grade and Stream properties

  String? _selectedStream;
  String? get selectedStream => _selectedStream;

  // Grade options
  List<Grade> gradeOptions = [];

  void setSelectedGrade(Grade? grade) {
    _selectedGrade = grade;
    changeAllowStreamSelection();
    update();
  }

  void setSelectedStream(String? stream) {
    _selectedStream = stream;
    update();
  }

  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    update();
  }

  void changeAllowStreamSelection() {
    if (_selectedGrade?.name == 'Grade 9' ||
        _selectedGrade?.name == 'Grade 10') {
      _allowStreamSelection = false;
    } else {
      _allowStreamSelection = true;
    }
    update();
  }

  void loadGrades() async {
    try {
      gradeOptions = await GradeService().getGrades(backendAppPackage);
      gradeOptions.sort((a, b) => a.name.compareTo(b.name));
      update();
    } catch (e) {
      AppSnackbar.showError(
        'Error',
        ApiErrorMessage.from(e, fallback: 'Failed to load grades'),
      );
    }
  }

  void toggleConfirmPasswordVisibility() {
    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
    update();
  }

  void togglePrivacyPolicyAcceptance(bool? value) {
    _hasAcceptedPrivacyPolicy = value ?? false;
    update();
  }

  void register() async {
    if (!_hasAcceptedPrivacyPolicy) {
      AppSnackbar.showWarning(
        'Privacy Policy Required',
        'Please accept the Privacy Policy and Terms & Conditions to continue',
      );
      return;
    }

    if (formKey.currentState!.validate()) {
      _setLoading(true);

      try {
        final response = await UserService().registerUser(
          nameController.text,
          phoneController.text,
          passwordController.text,
          selectedGrade?.id ?? 0,
        );

        logger.i(response);

        final authService = Get.find<AuthService>();
        await authService.saveAuthToken(response.tokens);
        final user = await UserService().getUser();
        await authService.saveUser(user);

        BaseApiClient.setTokens(
          response.tokens.access,
          response.tokens.refresh,
        );

        try {
          await DeviceService().registerDevice(user.phoneNumber);
        } catch (e) {
          logger.w('Device registration failed after register: $e');
        }

        navigateAfterAuth(captureAuthRedirectArgs() ?? _redirectArgs);
        AppSnackbar.showSuccessAfterNav(
          'Success',
          'Registration successful! Please verify your phone number.',
        );
      } on ApiException catch (e) {
        AppSnackbar.showError('Registration Failed', e.message);
      } on DioException catch (e) {
        AppSnackbar.showError(
          'Registration Failed',
          ApiErrorMessage.from(
            e,
            fallback: 'Registration failed. Please try again.',
          ),
        );
      } catch (e) {
        logger.e(e.toString());
        AppSnackbar.showError(
          'Error',
          ApiErrorMessage.from(
            e,
            fallback: 'Registration failed. Please try again.',
          ),
        );
      } finally {
        _setLoading(false);
      }
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    update();
  }

  @override
  void onInit() {
    super.onInit();
    _redirectArgs = captureAuthRedirectArgs();
    // Recreate formKey to avoid GlobalKey conflicts when widget rebuilds
    formKey = GlobalKey<FormState>();
    loadGrades();
    _recheckSignupAllowed();
  }

  /// The value loaded at startup can be stale, so confirm it on every visit.
  Future<void> _recheckSignupAllowed() async {
    await FeatureFlagsService().refreshSignupAllowed(backendAppPackage);
    if (isClosed || FlavorConfig.signupAllowed) return;
    if (Get.currentRoute != VIEWS.register.path) return;

    if (Get.previousRoute == VIEWS.login.path) {
      // Return to the open login screen; its form key allows only one instance.
      Get.until((route) => route.settings.name == VIEWS.login.path);
    } else {
      Get.until((route) => route.settings.name == VIEWS.register.path);
      Get.offNamed(VIEWS.login.path, arguments: _redirectArgs);
    }
    AppSnackbar.showWarning(
      'Sign up unavailable',
      'Sign up is only available in Ethiopia.',
    );
  }

  @override
  void onClose() {
    nameController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }
}
