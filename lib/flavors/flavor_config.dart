import 'package:flutter/foundation.dart';

/// Per-app branding and backend identity. Add a new entry here for each flavor.
class FlavorValues {
  const FlavorValues({
    required this.appTitle,
    required this.backendAppPackage,
    required this.logoAsset,
    required this.supportTelegramHandle,
    required this.supportTelegramUrl,
    required this.supportPhoneNumber,
    required this.supportEmail,
  });

  final String appTitle;
  final String backendAppPackage;
  final String logoAsset;
  final String supportTelegramHandle;
  final String supportTelegramUrl;
  final String supportPhoneNumber;
  final String supportEmail;
}

const _flavorName = String.fromEnvironment(
  'FLAVOR',
  defaultValue: 'vector_academy',
);

const _flavors = <String, FlavorValues>{
  'vector_academy': FlavorValues(
    appTitle: 'Entrance Tricks',
    backendAppPackage: 'com.vector_academy.app',
    logoAsset: 'assets/images/logo.png',
    supportTelegramHandle: '@entrance_tricks_admin',
    supportTelegramUrl: 'https://t.me/entrance_tricks_admin',
    supportPhoneNumber: '0920308061',
    supportEmail: 'entrancetricks@gmail.com',
  ),
  'exitexam': FlavorValues(
    appTitle: 'Ethio Exit Exam',
    backendAppPackage: 'com.ethioexitexam.app',
    logoAsset: 'assets/images/logo_exitexam.png',
    supportTelegramHandle: '@Ethio_ExitExam',
    supportTelegramUrl: 'https://t.me/Ethio_ExitExam',
    supportPhoneNumber: '0994311719',
    supportEmail: 'Ethioexitexamhub@gmail.com',
  ),
  'remedial': FlavorValues(
    appTitle: 'Remedial Tricks',
    backendAppPackage: 'com.remedial_tricks.app',
    logoAsset: 'assets/images/logo_remedial.png',
    supportTelegramHandle: '@remedial_tricks',
    supportTelegramUrl: 'https://t.me/remedial_tricks_admin',
    supportPhoneNumber: '0927052140',
    supportEmail: 'remedialtricks@gmail.com',
  ),
  'ministry': FlavorValues(
    appTitle: 'Ministry Tricks',
    backendAppPackage: 'com.ministry_tricks.app',
    logoAsset: 'assets/images/logo_ministry.png',
    supportTelegramHandle: '@Ministry_tricks',
    supportTelegramUrl: 'https://t.me/Ministry_tricks',
    supportPhoneNumber: '0950478932',
    supportEmail: 'Ministrytricks@gmail.com',
  ),
};

/// Active flavor configuration for the current build.
class FlavorConfig {
  FlavorConfig._();

  static final FlavorValues current =
      _flavors[_flavorName] ?? _flavors['vector_academy']!;

  static String get flavorName => _flavorName;

  static String get appTitle => current.appTitle;

  static String get backendAppPackage => current.backendAppPackage;

  static String get logoAsset => current.logoAsset;

  static String get supportTelegramHandle => current.supportTelegramHandle;

  static String get supportTelegramUrl => current.supportTelegramUrl;

  static String get supportPhoneNumber => current.supportPhoneNumber;

  static String get supportEmail => current.supportEmail;

  static const _parentModeFlavors = {'vector_academy', 'ministry'};
  static const _parentModePackages = {
    'com.vector_academy.app',
    'com.ministry_tricks.app',
  };

  /// Last admin value for this platform. Null until a successful response
  /// or a saved value from a previous launch.
  static bool? remoteParentModeEnabled;

  /// When true, Study hub premium features are free for logged-in users
  /// on this platform. Defaults to paid until the admin flag is loaded.
  static bool remotePlannerFree = false;

  /// True only after the server confirms this visitor's country can sign up.
  /// Never saved between launches, because the country can change.
  static bool get signupAllowed => signupAllowedNotifier.value == true;
  static set signupAllowed(bool value) => signupAllowedNotifier.value = value;

  /// Null until the server answers for the first time in this launch.
  static final signupAllowedNotifier = ValueNotifier<bool?>(null);

  static bool get _flavorAllowsParentMode =>
      _parentModeFlavors.contains(flavorName) ||
      _parentModePackages.contains(backendAppPackage);

  /// Entrance and Ministry only, and only when the admin switch for this
  /// platform is on. A missing saved value stays shown so a failed first
  /// request does not skip parent mode. An explicit false hides it.
  /// Hidden once the server says the visitor is outside Ethiopia. While the
  /// country is unknown it stays on, so linked parents keep it when offline.
  static bool get supportsParentMode =>
      _flavorAllowsParentMode &&
      (remoteParentModeEnabled ?? true) &&
      signupAllowedNotifier.value != false;

  /// Controls the buttons that lead into parent mode. Unlike
  /// [supportsParentMode], this waits for the country to be confirmed.
  static bool get canStartParentMode => supportsParentMode && signupAllowed;
}
