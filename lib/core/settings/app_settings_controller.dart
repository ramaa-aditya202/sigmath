import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLocale { id, en }

enum VideoExportPreset { hd720p24, hd720p30, fhd1080p30 }

enum VideoAspectPreset { landscape16x9, portrait9x16 }

class AppSettingsController extends ChangeNotifier {
  AppSettingsController(this._prefs) {
    _locale = _prefs.getString(_kLocaleKey) == 'en'
        ? AppLocale.en
        : AppLocale.id;
    _ttsRate = _prefs.getDouble(_kTtsRateKey) ?? 0.5;
    _exportPreset = VideoExportPreset.values.firstWhere(
      (e) => e.name == _prefs.getString(_kExportPresetKey),
      orElse: () => VideoExportPreset.hd720p24,
    );
    _aspectPreset = VideoAspectPreset.values.firstWhere(
      (e) => e.name == _prefs.getString(_kAspectPresetKey),
      orElse: () => VideoAspectPreset.landscape16x9,
    );
    _onboardingDone = _prefs.getBool(_kOnboardingDoneKey) ?? false;
    _weeklyGoal = _prefs.getInt(_kWeeklyGoalKey) ?? 10;
  }

  static const _kLocaleKey = 'sigmath_locale';
  static const _kTtsRateKey = 'sigmath_tts_rate';
  static const _kExportPresetKey = 'sigmath_export_preset';
  static const _kAspectPresetKey = 'sigmath_aspect_preset';
  static const _kOnboardingDoneKey = 'sigmath_onboarding_done';
  static const _kWeeklyGoalKey = 'sigmath_weekly_goal';

  final SharedPreferences _prefs;

  late AppLocale _locale;
  late double _ttsRate;
  late VideoExportPreset _exportPreset;
  late VideoAspectPreset _aspectPreset;
  late bool _onboardingDone;
  late int _weeklyGoal;

  AppLocale get locale => _locale;
  double get ttsRate => _ttsRate;
  VideoExportPreset get exportPreset => _exportPreset;
  VideoAspectPreset get aspectPreset => _aspectPreset;
  bool get onboardingDone => _onboardingDone;
  int get weeklyGoal => _weeklyGoal;

  Future<void> setLocale(AppLocale value) async {
    if (_locale == value) return;
    _locale = value;
    await _prefs.setString(_kLocaleKey, value.name);
    notifyListeners();
  }

  Future<void> setTtsRate(double value) async {
    _ttsRate = value.clamp(0.35, 0.75);
    await _prefs.setDouble(_kTtsRateKey, _ttsRate);
    notifyListeners();
  }

  Future<void> setExportPreset(VideoExportPreset value) async {
    _exportPreset = value;
    await _prefs.setString(_kExportPresetKey, value.name);
    notifyListeners();
  }

  Future<void> setAspectPreset(VideoAspectPreset value) async {
    _aspectPreset = value;
    await _prefs.setString(_kAspectPresetKey, value.name);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboardingDone = true;
    await _prefs.setBool(_kOnboardingDoneKey, true);
    notifyListeners();
  }

  Future<void> setWeeklyGoal(int goal) async {
    _weeklyGoal = goal.clamp(3, 50);
    await _prefs.setInt(_kWeeklyGoalKey, _weeklyGoal);
    notifyListeners();
  }
}
