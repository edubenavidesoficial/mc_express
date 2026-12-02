import 'package:shared_preferences/shared_preferences.dart';

class SessionStore {
  SessionStore._();

  static final SessionStore instance = SessionStore._();

  static const _tokenKey = 'auth_token';
  static const _userIdKey = 'user_id';
  static const _userNameKey = 'user_name';
  static const _userPhoneKey = 'user_phone';
  static const _userEmailKey = 'user_email';
  static const _userRoleKey = 'user_role';
  static const _activeModeKey = 'active_mode';
  static const _profilePhotoKey = 'profile_photo_path';
  static const _walletQrSavedKey = 'wallet_qr_saved';
  static const _qrPaymentEnabledKey = 'qr_payment_enabled';
  static const _weeklyGoalKey = 'professional_weekly_goal';
  static const _claimedRewardsKey = 'professional_claimed_rewards';
  static const _paymentBankKey = 'payment_bank';
  static const _paymentAccountKey = 'payment_account';

  Future<String?> get token async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<int?> get userId async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_userIdKey);
  }

  Future<String?> get userName async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userNameKey);
  }

  Future<String?> get userPhone async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userPhoneKey);
  }

  Future<String?> get userEmail async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userEmailKey);
  }

  Future<String?> get userRole async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userRoleKey);
  }

  Future<String> get activeMode async {
    final prefs = await SharedPreferences.getInstance();
    final role = prefs.getString(_userRoleKey);
    if (role != 'professional') return 'client';
    return prefs.getString(_activeModeKey) ?? 'professional';
  }

  Future<void> setActiveMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = mode == 'professional' ? 'professional' : 'client';
    await prefs.setString(_activeModeKey, normalized);
  }

  Future<String?> get profilePhotoPath async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_profilePhotoKey);
  }

  Future<void> saveProfilePhotoPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profilePhotoKey, path);
  }

  Future<bool> get walletQrSaved async =>
      (await SharedPreferences.getInstance()).getBool(_walletQrSavedKey) ??
      false;

  Future<void> saveWalletQrPreference(bool saved) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_walletQrSavedKey, saved);
  }

  Future<bool> get qrPaymentEnabled async =>
      (await SharedPreferences.getInstance()).getBool(_qrPaymentEnabledKey) ??
      false;

  Future<void> saveQrPaymentEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_qrPaymentEnabledKey, enabled);
  }

  Future<double?> get weeklyGoal async =>
      (await SharedPreferences.getInstance()).getDouble(_weeklyGoalKey);

  Future<void> saveWeeklyGoal(double goal) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_weeklyGoalKey, goal);
  }

  Future<Set<String>> get claimedRewardKeys async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_claimedRewardsKey) ?? const <String>[])
        .toSet();
  }

  Future<void> markRewardClaimed(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_claimedRewardsKey) ?? <String>[])
        .toSet();
    current.add(key);
    await prefs.setStringList(_claimedRewardsKey, current.toList());
  }

  Future<String?> get paymentBank async => (await SharedPreferences.getInstance()).getString(_paymentBankKey);
  Future<String?> get paymentAccount async => (await SharedPreferences.getInstance()).getString(_paymentAccountKey);
  Future<void> savePaymentAccount({required String bank, required String account}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paymentBankKey, bank);
    await prefs.setString(_paymentAccountKey, account);
  }

  Future<bool> get isLoggedIn async => (await token) != null;

  Future<void> saveSession({
    required String token,
    required int userId,
    required String userName,
    String? userPhone,
    String? userEmail,
    String? userRole,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setInt(_userIdKey, userId);
    await prefs.setString(_userNameKey, userName);
    if (userPhone == null || userPhone.isEmpty) {
      await prefs.remove(_userPhoneKey);
    } else {
      await prefs.setString(_userPhoneKey, userPhone);
    }
    if (userEmail == null || userEmail.isEmpty) {
      await prefs.remove(_userEmailKey);
    } else {
      await prefs.setString(_userEmailKey, userEmail);
    }
    final resolvedRole = userRole ?? 'client';
    await prefs.setString(_userRoleKey, resolvedRole);
    if (!prefs.containsKey(_activeModeKey) || resolvedRole != 'professional') {
      await prefs.setString(_activeModeKey, 'client');
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userNameKey);
    await prefs.remove(_userPhoneKey);
    await prefs.remove(_userEmailKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_activeModeKey);
  }
}
