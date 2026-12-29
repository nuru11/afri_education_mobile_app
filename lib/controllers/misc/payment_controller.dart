import 'dart:async';
import 'dart:io';
import 'package:vector_academy/utils/device/device.dart';
import 'package:vector_academy/views/views.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:vector_academy/models/models.dart';
import 'package:vector_academy/services/services.dart';
import 'package:vector_academy/services/api/device.dart';
import 'package:vector_academy/services/api/exceptions.dart';
import 'package:vector_academy/utils/utils.dart';
import 'package:vector_academy/utils/payment_notification_permission.dart';
import 'package:vector_academy/utils/storages/storages.dart';

enum ReferralValidationStatus { idle, loading, valid, invalid }

enum RecipientLookupStatus { idle, loading, found, error }

class PaymentController extends GetxController {
  final PaymentService _paymentService = PaymentService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController referralTextController = TextEditingController();
  final TextEditingController recipientPhoneController = TextEditingController();
  final TextEditingController senderNameController = TextEditingController();
  static final RegExp _recipientPhonePattern = RegExp(r'^(7|9)\d{8}$');

  List<PaymentMethod> paymentMethods = <PaymentMethod>[];
  List<Payment> userPayments = <Payment>[];
  List<Package> packages = <Package>[];
  PaymentMethod? selectedPaymentMethod;
  File? selectedReceiptImage;
  String senderName = '';
  String? referralCode;
  bool purchaseForSelf = true;
  bool lockGiftRecipient = false;
  String? _lockedGiftPhone;
  String recipientPhone = '';
  RecipientLookupStatus recipientLookupStatus = RecipientLookupStatus.idle;
  String? recipientLookupMessage;
  List<GiftRecipientDevice> recipientDevices = [];
  int? selectedRecipientDeviceId;
  int? recipientGradeId;
  String? recipientGradeName;
  bool isLoadingGiftPackages = false;
  bool _showingRecipientPackages = false;
  int _packageLoadGeneration = 0;
  Timer? _recipientDebounceTimer;

  int? checkoutPackageId;
  bool checkoutIsTrial = false;
  double? amountToPay;
  final Map<int, double> referralAmountByPackageId = {};
  ReferralValidationStatus referralValidationStatus =
      ReferralValidationStatus.idle;
  Timer? _referralDebounceTimer;

  bool isLoading = false;
  bool isLoadingPaymentMethods = false;
  int _paymentMethodLoads = 0;
  bool isLoadingPayments = false;
  bool isCreatingPayment = false;
  bool isReplacingReceipt = false;
  bool isSavingSenderName = false;
  User? _user;

  bool get _openedAsLockedGift {
    if (lockGiftRecipient) return true;
    final args = Get.arguments;
    return args is Map && args[lockRecipientArgKey] == true;
  }

  String? get _giftPhoneFromArguments {
    if (_lockedGiftPhone != null && _lockedGiftPhone!.trim().isNotEmpty) {
      return _lockedGiftPhone;
    }
    final args = Get.arguments;
    if (args is! Map) return null;
    final phone = args[giftPhoneArgKey];
    if (phone is String && phone.trim().isNotEmpty) return phone;
    return null;
  }

  void _loadPackagesForCurrentCheckout() {
    if (lockGiftRecipient && recipientGradeId != null) {
      loadPackages(gradeId: recipientGradeId, fullScreen: false);
      return;
    }
    if (lockGiftRecipient || _openedAsLockedGift) return;
    loadPackages();
  }

  void _startLockedGiftLookup() {
    final phone = _giftPhoneFromArguments;
    if (phone == null) return;
    prepareLockedGift(phone);
    final normalized = normalizeGiftPhone(phone);
    final lookupStarted =
        recipientPhone == normalized &&
        (recipientLookupStatus == RecipientLookupStatus.loading ||
            recipientLookupStatus == RecipientLookupStatus.found);
    if (lookupStarted) return;
    setRecipientPhone(phone);
  }

  @override
  void onInit() async {
    super.onInit();
    _user = await HiveUserStorage().getUser();
    loadUserPayments();
    if (_openedAsLockedGift) {
      _startLockedGiftLookup();
      loadPaymentMethods();
    } else {
      loadPackages();
    }

    logger.i('User: $_user');
    HiveUserStorage().listen((event) {
      _user = event;
      loadPaymentMethods();
      loadUserPayments();
      _loadPackagesForCurrentCheckout();
    }, 'user');
  }

  @override
  void onClose() {
    _referralDebounceTimer?.cancel();
    _recipientDebounceTimer?.cancel();
    referralTextController.dispose();
    recipientPhoneController.dispose();
    senderNameController.dispose();
    super.onClose();
  }

  void changeSelectedPaymentMethod(PaymentMethod method) {
    selectedPaymentMethod = method;
    update();
  }

  void setSenderName(String value) {
    senderName = value;
    update();
  }

  /// Null when the name can be sent. The bank messages use English letters.
  static String? senderNameError(String value) {
    final name = value.trim();
    if (name.isEmpty) return null;
    if (RegExp(r"^[A-Za-z][A-Za-z.'/-]*[A-Za-z.](\s|$)").hasMatch(name)) {
      return null;
    }
    return 'Type the sender name in English letters, as your bank shows it.';
  }

  String submittedPaymentMessage(Payment payment) {
    if (payment.successful) return 'Payment approved.';
    if (senderName.trim().isEmpty) {
      return 'Payment submitted successfully! It will be reviewed by admin!';
    }
    return 'Payment submitted. It is approved when the bank message matches.';
  }

  Package? _packageById(int packageId) {
    for (final pkg in packages) {
      if (pkg.id == packageId) return pkg;
    }
    return null;
  }

  void _clearReferralPricing() {
    referralAmountByPackageId.clear();
    referralValidationStatus = ReferralValidationStatus.idle;
  }

  String normalizeGiftPhone(String raw) {
    var phone = raw.trim().replaceAll(' ', '').replaceAll('-', '');
    if (phone.startsWith('+251')) {
      phone = phone.substring(4);
    } else if (phone.startsWith('251') && phone.length == 12) {
      phone = phone.substring(3);
    } else if (phone.startsWith('0') && phone.length == 10) {
      phone = phone.substring(1);
    }
    return phone;
  }

  void _resetGiftSelection() {
    _recipientDebounceTimer?.cancel();
    purchaseForSelf = true;
    recipientPhone = '';
    recipientLookupStatus = RecipientLookupStatus.idle;
    recipientLookupMessage = null;
    recipientDevices = [];
    selectedRecipientDeviceId = null;
    recipientGradeId = null;
    recipientGradeName = null;
    _showingRecipientPackages = false;
    isLoadingGiftPackages = false;
    recipientPhoneController.clear();
  }

  void _clearRecipientDevices() {
    recipientDevices = [];
    selectedRecipientDeviceId = null;
  }

  bool get showingRecipientGradePackages =>
      !purchaseForSelf && recipientGradeId != null;

  void _clearRecipientGrade() {
    recipientGradeId = null;
    recipientGradeName = null;
  }

  Future<void> _restoreBuyerPackagesIfNeeded() async {
    _clearRecipientGrade();
    if (!_showingRecipientPackages) {
      isLoadingGiftPackages = false;
      return;
    }
    _showingRecipientPackages = false;
    await loadPackages(buyerGrade: true, fullScreen: false);
  }

  void _withholdRecipientPackages() {
    _clearRecipientGrade();
    _showingRecipientPackages = true;
    packages = [];
    _clearReferralPricing();
    isLoadingGiftPackages = false;
  }

  GiftRecipientDevice? get selectedRecipientDevice {
    for (final device in recipientDevices) {
      if (device.id == selectedRecipientDeviceId) return device;
    }
    return null;
  }

  String get selectedRecipientDeviceLabel =>
      selectedRecipientDevice?.label ?? '';

  String get checkoutRecipientLabel {
    if (purchaseForSelf) return 'Course for: Myself';
    if (selectedRecipientDeviceLabel.isEmpty) {
      return 'Gift for: $recipientPhone';
    }
    return 'Gift for: $recipientPhone · $selectedRecipientDeviceLabel';
  }

  void selectRecipientDevice(int deviceId) {
    selectedRecipientDeviceId = deviceId;
    update();
  }

  void _showGiftError(String message) {
    Get.snackbar(
      'Gift',
      message,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
  }

  bool _ensureGiftRecipient() {
    if (purchaseForSelf) return true;
    if (recipientLookupStatus != RecipientLookupStatus.found ||
        !_recipientPhonePattern.hasMatch(recipientPhone)) {
      _showGiftError(
        recipientLookupMessage ??
            'Enter the phone number of an active account.',
      );
      return false;
    }
    if (recipientDevices.isEmpty) {
      _showGiftError(
        'This account has no registered device. The recipient must open the app on a device first.',
      );
      return false;
    }
    if (selectedRecipientDevice == null) {
      _showGiftError('Choose one device to unlock.');
      return false;
    }
    return true;
  }

  bool needsGiftLockSync({String? phone, required bool lock}) {
    if (!lock || phone == null || phone.trim().isEmpty) {
      return lockGiftRecipient;
    }
    final normalized = normalizeGiftPhone(phone);
    return !lockGiftRecipient || _lockedGiftPhone != normalized;
  }

  void prepareLockedGift(String phone) {
    final normalized = normalizeGiftPhone(phone);
    lockGiftRecipient = true;
    _lockedGiftPhone = normalized;
    purchaseForSelf = false;
    recipientPhone = normalized;
    if (recipientPhoneController.text != normalized) {
      recipientPhoneController.text = normalized;
    }
  }

  void syncLockedGift({String? phone, required bool lock}) {
    if (!lock || phone == null || phone.trim().isEmpty) {
      if (!lockGiftRecipient) return;
      lockGiftRecipient = false;
      _lockedGiftPhone = null;
      _resetGiftSelection();
      update();
      loadPackages(buyerGrade: true, fullScreen: false);
      return;
    }
    final normalized = normalizeGiftPhone(phone);
    prepareLockedGift(normalized);
    final lookupInProgress =
        recipientPhone == normalized &&
        (recipientLookupStatus == RecipientLookupStatus.loading ||
            recipientLookupStatus == RecipientLookupStatus.found);
    if (lookupInProgress) return;
    setRecipientPhone(normalized);
  }

  void setPurchaseForSelf(bool forSelf) {
    if (lockGiftRecipient && forSelf) return;
    purchaseForSelf = forSelf;
    if (forSelf) {
      _recipientDebounceTimer?.cancel();
      recipientLookupStatus = RecipientLookupStatus.idle;
      recipientLookupMessage = null;
      _clearRecipientDevices();
      _restoreBuyerPackagesIfNeeded();
      update();
      return;
    }
    setRecipientPhone(recipientPhoneController.text);
  }

  void setRecipientPhone(String value) {
    recipientPhone = normalizeGiftPhone(value);
    _recipientDebounceTimer?.cancel();
    if (purchaseForSelf) {
      update();
      return;
    }
    if (!_recipientPhonePattern.hasMatch(recipientPhone)) {
      recipientLookupStatus = recipientPhone.isEmpty
          ? RecipientLookupStatus.idle
          : RecipientLookupStatus.error;
      recipientLookupMessage = recipientPhone.isEmpty
          ? null
          : 'Enter a valid phone number.';
      _clearRecipientDevices();
      _restoreBuyerPackagesIfNeeded();
      update();
      return;
    }
    recipientLookupStatus = RecipientLookupStatus.loading;
    recipientLookupMessage = null;
    _clearRecipientDevices();
    _clearRecipientGrade();
    _packageLoadGeneration++;
    isLoading = false;
    isLoadingGiftPackages = true;
    update();
    final phone = recipientPhone;
    _recipientDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      _lookupRecipient(phone);
    });
  }

  Future<void> _lookupRecipient(String phone) async {
    try {
      final lookup = await _paymentService.lookupGiftRecipient(phone);
      if (purchaseForSelf || recipientPhone != phone) return;
      recipientDevices = lookup.devices;
      if (lookup.devices.isEmpty) {
        selectedRecipientDeviceId = null;
        recipientLookupStatus = RecipientLookupStatus.error;
        recipientLookupMessage =
            'This account has no registered device. The recipient must open the app on a device first.';
        await _restoreBuyerPackagesIfNeeded();
      } else if (lookup.gradeId == null) {
        selectedRecipientDeviceId = lookup.devices.length == 1
            ? lookup.devices.first.id
            : null;
        recipientLookupStatus = RecipientLookupStatus.error;
        recipientLookupMessage =
            'This account has no grade. The student must choose a grade in the app first.';
        _withholdRecipientPackages();
      } else {
        selectedRecipientDeviceId = lookup.devices.length == 1
            ? lookup.devices.first.id
            : null;
        recipientGradeId = lookup.gradeId;
        recipientGradeName = lookup.gradeName;
        _showingRecipientPackages = true;
        recipientLookupStatus = RecipientLookupStatus.found;
        recipientLookupMessage = lookup.gradeName == null
            ? 'Active account found'
            : 'Active account found · ${lookup.gradeName}';
        update();
        await loadPackages(gradeId: lookup.gradeId, fullScreen: false);
        return;
      }
    } catch (e) {
      if (purchaseForSelf || recipientPhone != phone) return;
      recipientLookupStatus = RecipientLookupStatus.error;
      recipientLookupMessage = e is ApiException
          ? e.message
          : 'No active account is registered with that phone number.';
      await _restoreBuyerPackagesIfNeeded();
    }
    update();
  }

  bool beginCheckout(Package package, {bool trial = false}) {
    if (trial && !purchaseForSelf) {
      Get.snackbar(
        'Trial',
        'A trial unlocks this phone only.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return false;
    }
    if (!_ensureGiftRecipient()) {
      return false;
    }
    checkoutPackageId = package.id;
    checkoutIsTrial = trial;
    _referralDebounceTimer?.cancel();

    if (!trial &&
        referralValidationStatus == ReferralValidationStatus.valid &&
        referralAmountByPackageId.containsKey(package.id)) {
      amountToPay = referralAmountByPackageId[package.id];
      update();
      return true;
    }

    amountToPay = trial ? (package.trialPrice ?? package.price) : package.price;
    final code = referralCode;
    if (code != null && code.length == 5) {
      referralValidationStatus = ReferralValidationStatus.loading;
      _validateReferralCode(package, trial: trial);
    } else {
      update();
    }
    return true;
  }

  bool hasReferralDiscountForPackage(int packageId) {
    return referralValidationStatus == ReferralValidationStatus.valid &&
        referralAmountByPackageId.containsKey(packageId);
  }

  double displayAmountForPackage(Package package) {
    return referralAmountByPackageId[package.id] ?? package.price;
  }

  Future<void> loadPaymentMethods() async {
    final coverPackageList = !lockGiftRecipient;
    _paymentMethodLoads++;
    try {
      isLoadingPaymentMethods = true;
      if (coverPackageList) isLoading = true;
      update();
      final paymentMethods_ = await _paymentService.getPaymentMethods();
      paymentMethods = paymentMethods_;
    } catch (e) {
      logger.e(e);
    } finally {
      _paymentMethodLoads = (_paymentMethodLoads - 1).clamp(0, 1 << 30);
      isLoadingPaymentMethods = _paymentMethodLoads > 0;
      if (coverPackageList) isLoading = false;
      update();
    }
  }

  Future<DeviceInfo> _ensureDeviceRegistered() async {
    final phone = _user?.phoneNumber ?? '';
    try {
      // registerDevice remints once on ownership conflict.
      await DeviceService().registerDevice(phone);
    } catch (e) {
      logger.w('Device re-registration before payment failed: $e');
    }
    return UserDevice.getDeviceInfo(phone);
  }

  Future<Payment> _uploadReceiptWithDeviceConflictRetry({
    required File receiptFile,
    required int packageId,
    required double paymentAmount,
    required String? referralCode,
    required DeviceInfo device,
    String? recipientPhone,
    int? recipientDevice,
    String? senderName,
    bool isTrial = false,
  }) async {
    try {
      return await _paymentService.uploadReceipt(
        file: receiptFile,
        package: packageId,
        paymentMethod: selectedPaymentMethod!.id,
        amount: paymentAmount,
        device: device.id,
        referralCode: referralCode,
        recipientPhone: recipientPhone,
        recipientDevice: recipientDevice,
        senderName: senderName,
        isTrial: isTrial,
      );
    } catch (e) {
      if (!DeviceService.isOwnedByAnotherUser(e)) rethrow;

      final phone = _user?.phoneNumber ?? '';
      logger.w(
        'Receipt upload device conflict; reminting and retrying once: $e',
      );
      await UserDevice.remintDeviceId(phone);
      try {
        await DeviceService().registerDevice(phone);
      } catch (regError) {
        logger.w('Device register after remint failed: $regError');
      }
      final retryDevice = await UserDevice.getDeviceInfo(phone);
      return await _paymentService.uploadReceipt(
        file: receiptFile,
        package: packageId,
        paymentMethod: selectedPaymentMethod!.id,
        amount: paymentAmount,
        device: retryDevice.id,
        referralCode: referralCode,
        recipientPhone: recipientPhone,
        recipientDevice: recipientDevice,
        senderName: senderName,
        isTrial: isTrial,
      );
    }
  }

  Payment? pendingPaymentFor(int packageId) {
    Payment? latest;
    for (final payment in userPayments) {
      if (payment.successful || payment.package != packageId) continue;
      if (payment.receipt.trim().isEmpty) continue;
      if (latest == null || payment.createdAt.isAfter(latest.createdAt)) {
        latest = payment;
      }
    }
    return latest;
  }

  Future<bool> replaceReceipt({
    required int paymentId,
    required File file,
  }) async {
    isReplacingReceipt = true;
    update();

    try {
      final device = await _ensureDeviceRegistered();
      if (device.id.trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Could not identify this device. Please restart the app and try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }

      Payment updated;
      try {
        updated = await _paymentService.replaceReceipt(
          paymentId: paymentId,
          file: file,
          device: device.id,
        );
      } catch (e) {
        if (!DeviceService.isOwnedByAnotherUser(e)) rethrow;
        final phone = _user?.phoneNumber ?? '';
        logger.w('Receipt replace device conflict; reminting and retrying: $e');
        await UserDevice.remintDeviceId(phone);
        try {
          await DeviceService().registerDevice(phone);
        } catch (regError) {
          logger.w('Device register after remint failed: $regError');
        }
        final retryDevice = await UserDevice.getDeviceInfo(phone);
        updated = await _paymentService.replaceReceipt(
          paymentId: paymentId,
          file: file,
          device: retryDevice.id,
        );
      }

      final index = userPayments.indexWhere((item) => item.id == updated.id);
      if (index >= 0) {
        userPayments[index] = updated;
      } else {
        userPayments.insert(0, updated);
      }

      if (!updated.successful) {
        PaymentNotificationPermission.askAfterReceiptUpload();
      }

      Get.snackbar(
        'Updated',
        'Screenshot replaced. We will review it within 30 minutes.',
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
      return true;
    } catch (e) {
      logger.e(e);
      Get.snackbar(
        'Error',
        ApiErrorMessage.from(e, fallback: 'Failed to replace screenshot'),
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } finally {
      isReplacingReceipt = false;
      update();
    }
  }

  Future<bool> updateSenderName({
    required int paymentId,
    required String name,
  }) async {
    final error = name.trim().isEmpty
        ? 'Enter the sender name.'
        : senderNameError(name);
    if (error != null) {
      Get.snackbar(
        'Error',
        error,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }

    isSavingSenderName = true;
    update();

    try {
      final device = await _ensureDeviceRegistered();
      final updated = await _paymentService.updateSenderName(
        paymentId: paymentId,
        senderName: name,
        device: device.id,
      );

      final index = userPayments.indexWhere((item) => item.id == updated.id);
      if (index >= 0) {
        userPayments[index] = updated;
      } else {
        userPayments.insert(0, updated);
      }

      Get.snackbar(
        'Saved',
        updated.successful
            ? 'Payment approved.'
            : 'Sender name saved. It is approved when the bank message matches.',
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
      return true;
    } catch (e) {
      logger.e(e);
      Get.snackbar(
        'Error',
        ApiErrorMessage.from(e, fallback: 'Failed to save sender name'),
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } finally {
      isSavingSenderName = false;
      update();
    }
  }

  Future<void> loadUserPayments() async {
    try {
      isLoadingPayments = true;
      update();
      final device = await _ensureDeviceRegistered();
      final userPayments_ = await _paymentService.getUserPayments(device.id);
      userPayments = userPayments_;
    } catch (e) {
      logger.e(e);
    } finally {
      isLoadingPayments = false;
      update();
    }
  }

  void selectPaymentMethod(PaymentMethod method) {
    selectedPaymentMethod = method;
    update();
  }

  Future<void> pickReceiptImage({bool afterSheetDismissed = false}) async {
    final image = await ImagePickerPermissions.pickImage(
      picker: _picker,
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
      afterSheetDismissed: afterSheetDismissed,
    );

    if (image != null) {
      selectedReceiptImage = File(image.path);
      update();
    }
  }

  Future<void> takeReceiptPhoto({bool afterSheetDismissed = false}) async {
    final image = await ImagePickerPermissions.pickImage(
      picker: _picker,
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
      afterSheetDismissed: afterSheetDismissed,
    );

    if (image != null) {
      selectedReceiptImage = File(image.path);
      update();
    }
  }

  Future<void> loadPackages({
    int? gradeId,
    bool buyerGrade = false,
    bool fullScreen = true,
  }) async {
    final generation = ++_packageLoadGeneration;
    if (!buyerGrade &&
        gradeId == null &&
        !purchaseForSelf &&
        recipientGradeId != null) {
      gradeId = recipientGradeId;
    }
    try {
      if (fullScreen) {
        isLoading = true;
      } else {
        isLoading = false;
        isLoadingGiftPackages = true;
      }
      update();
      final device = await _ensureDeviceRegistered();
      final int? resolvedGradeId = buyerGrade || gradeId == null
          ? _user?.grade.id
          : gradeId;
      final packages_ = await _paymentService.getPackages(
        device.id,
        grade: resolvedGradeId,
      );
      if (generation != _packageLoadGeneration) return;
      if (!buyerGrade && gradeId != null && recipientGradeId != gradeId) {
        return;
      }
      packages = packages_;
      update();

      final code = referralCode;
      if (code != null && code.length == 5 && packages.isNotEmpty) {
        referralValidationStatus = ReferralValidationStatus.loading;
        update();
        await _validateReferralForAllPackages();
      }
    } catch (e) {
      if (generation != _packageLoadGeneration) return;
      if (!fullScreen && !buyerGrade && gradeId != null) {
        packages = [];
      }
      logger.e(e);
    } finally {
      if (generation != _packageLoadGeneration) return;
      if (fullScreen) {
        isLoading = false;
        loadPaymentMethods();
      } else {
        isLoadingGiftPackages = false;
        update();
        loadPaymentMethods();
      }
    }
  }

  Future<bool> createPayment(int packageId, {String? referralCode}) async {
    isCreatingPayment = true;
    update();

    if (selectedPaymentMethod == null) {
      Get.snackbar(
        'Error',
        'Please select a payment method',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      isCreatingPayment = false;
      update();
      return false;
    }

    if (selectedReceiptImage == null) {
      Get.snackbar(
        'Error',
        'Please upload a receipt image',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      isCreatingPayment = false;
      update();
      return false;
    }

    final package = _packageById(packageId);
    if (package == null) {
      Get.snackbar(
        'Error',
        'Package not found',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      isCreatingPayment = false;
      update();
      return false;
    }

    if (!_ensureGiftRecipient()) {
      isCreatingPayment = false;
      update();
      return false;
    }

    final nameError = senderNameError(senderName);
    if (nameError != null) {
      Get.snackbar(
        'Error',
        nameError,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      isCreatingPayment = false;
      update();
      return false;
    }

    final paymentAmount = checkoutPackageId == packageId && amountToPay != null
        ? amountToPay!
        : (checkoutIsTrial
              ? (package.trialPrice ?? package.price)
              : (referralAmountByPackageId[packageId] ?? package.price));

    try {
      isCreatingPayment = true;
      update();
      final device = await _ensureDeviceRegistered();
      if (device.id.trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Could not identify this device. Please restart the app and try again.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }
      final receiptFile = selectedReceiptImage!;
      final payment = await _uploadReceiptWithDeviceConflictRetry(
        receiptFile: receiptFile,
        packageId: packageId,
        paymentAmount: paymentAmount,
        referralCode: referralCode,
        recipientPhone: purchaseForSelf ? null : recipientPhone,
        recipientDevice: purchaseForSelf ? null : selectedRecipientDeviceId,
        senderName: senderName,
        device: device,
        isTrial: checkoutIsTrial,
      );

      Get.snackbar(
        'Success',
        submittedPaymentMessage(payment),
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );

      selectedPaymentMethod = null;
      selectedReceiptImage = null;
      referralCode = null;
      checkoutPackageId = null;
      checkoutIsTrial = false;
      amountToPay = null;
      _clearReferralPricing();
      referralTextController.clear();
      senderName = '';
      senderNameController.clear();
      _resetGiftSelection();

      loadUserPayments();

      Get.offAllNamed(VIEWS.home.path);
      if (!payment.successful) {
        PaymentNotificationPermission.askAfterReceiptUpload();
      }
      return true;
    } catch (e) {
      logger.e(e);
      Get.snackbar(
        'Error',
        ApiErrorMessage.from(e, fallback: 'Failed to create payment'),
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } finally {
      isCreatingPayment = false;
      update();
    }
  }

  void clearSelection() {
    selectedPaymentMethod = null;
    selectedReceiptImage = null;
    referralCode = null;
    checkoutPackageId = null;
    checkoutIsTrial = false;
    amountToPay = null;
    _clearReferralPricing();
    _referralDebounceTimer?.cancel();
    referralTextController.clear();
    _resetGiftSelection();
    update();
  }

  void setReferralCode(String? code) {
    final normalized = code?.trim().toUpperCase();
    referralCode = normalized == null || normalized.isEmpty ? null : normalized;
    _referralDebounceTimer?.cancel();

    if (referralCode == null || referralCode!.isEmpty) {
      _clearReferralPricing();
      update();
      return;
    }

    if (referralCode!.length < 5) {
      _clearReferralPricing();
      update();
      return;
    }

    if (packages.isEmpty) {
      update();
      return;
    }

    referralValidationStatus = ReferralValidationStatus.loading;
    update();

    _referralDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      final checkoutId = checkoutPackageId;
      final checkoutPackage =
          checkoutId != null ? _packageById(checkoutId) : null;
      if (checkoutPackage != null) {
        _validateReferralCode(checkoutPackage, trial: checkoutIsTrial);
      } else {
        _validateReferralForAllPackages();
      }
    });
  }

  Future<void> _validateReferralForAllPackages() async {
    final code = referralCode;
    if (code == null || code.length != 5 || packages.isEmpty) {
      return;
    }

    try {
      final results = await Future.wait(
        packages.map(
          (package) => _paymentService.validateReferralCode(
            code: code,
            packageId: package.id,
          ),
        ),
      );

      referralAmountByPackageId.clear();
      for (var i = 0; i < packages.length; i++) {
        referralAmountByPackageId[packages[i].id] = results[i].amountToPay;
      }

      final isValid = results.isNotEmpty && results.first.valid;
      referralValidationStatus = isValid
          ? ReferralValidationStatus.valid
          : ReferralValidationStatus.invalid;

      if (!isValid) {
        referralAmountByPackageId.clear();
      }
    } catch (e) {
      logger.e(e);
      referralValidationStatus = ReferralValidationStatus.invalid;
      referralAmountByPackageId.clear();
      Get.snackbar(
        'Referral code',
        e is ApiException ? e.message : 'Could not validate referral code',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } finally {
      update();
    }
  }

  Future<void> _validateReferralCode(Package package, {bool trial = false}) async {
    final code = referralCode;
    if (code == null || code.length != 5) {
      return;
    }

    try {
      final result = await _paymentService.validateReferralCode(
        code: code,
        packageId: package.id,
        isTrial: trial,
      );
      amountToPay = result.amountToPay;
      if (!trial) {
        referralAmountByPackageId[package.id] = result.amountToPay;
      }
      referralValidationStatus = result.valid
          ? ReferralValidationStatus.valid
          : ReferralValidationStatus.invalid;

      if (!result.valid) {
        if (!trial) referralAmountByPackageId.remove(package.id);
        amountToPay = trial ? (package.trialPrice ?? package.price) : package.price;
      }
    } catch (e) {
      logger.e(e);
      referralValidationStatus = ReferralValidationStatus.invalid;
      amountToPay = trial ? (package.trialPrice ?? package.price) : package.price;
      if (!trial) referralAmountByPackageId.remove(package.id);
      Get.snackbar(
        'Referral code',
        e is ApiException ? e.message : 'Could not validate referral code',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } finally {
      update();
    }
  }

  Color getPaymentStatusColor(bool isCompleted) {
    if (isCompleted) {
      return Colors.green;
    } else {
      return Colors.orange;
    }
  }

  IconData getPaymentStatusIcon(bool isCompleted) {
    if (isCompleted) {
      return Icons.check_circle;
    } else {
      return Icons.pending;
    }
  }
}
