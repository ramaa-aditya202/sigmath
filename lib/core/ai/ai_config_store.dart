import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AiProviderType {
  geminiByok,
  openAiCompatible,
  offlineGemma3n,
}

/// Encrypted BYOK credential & provider configuration store.
class AiConfigStore extends ChangeNotifier {
  AiConfigStore({
    required SharedPreferences this._prefs,
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _inMemory = false;

  AiConfigStore.inMemory({
    AiProviderType initialProvider = AiProviderType.geminiByok,
    String initialGeminiKey = '',
    String initialGeminiModel = defaultGeminiModel,
    String initialOpenAiKey = '',
    String initialOpenAiBaseUrl = defaultOpenAiBaseUrl,
    String initialOpenAiModel = defaultOpenAiModel,
  }) : _prefs = null,
       _secureStorage = null,
       _inMemory = true {
    _activeProvider = initialProvider;
    _geminiApiKey = initialGeminiKey;
    _geminiModel = initialGeminiModel;
    _openAiApiKey = initialOpenAiKey;
    _openAiBaseUrl = initialOpenAiBaseUrl;
    _openAiModel = initialOpenAiModel;
    _initialized = true;
  }

  static const String defaultGeminiModel = 'gemini-2.5-flash';
  static const String defaultOpenAiBaseUrl = 'https://api.openai.com/v1';
  static const String defaultOpenAiModel = 'gpt-4o-mini';

  static const _kActiveProviderKey = 'sigmath_ai_active_provider';
  static const _kGeminiModelKey = 'sigmath_ai_gemini_model';
  static const _kOpenAiBaseUrlKey = 'sigmath_ai_openai_base_url';
  static const _kOpenAiModelKey = 'sigmath_ai_openai_model';
  static const _kGeminiApiKeySecure = 'sigmath_secure_gemini_api_key';
  static const _kOpenAiApiKeySecure = 'sigmath_secure_openai_api_key';

  final SharedPreferences? _prefs;
  final FlutterSecureStorage? _secureStorage;
  final bool _inMemory;

  AiProviderType _activeProvider = AiProviderType.geminiByok;
  String _geminiApiKey = '';
  String _geminiModel = defaultGeminiModel;
  String _openAiApiKey = '';
  String _openAiBaseUrl = defaultOpenAiBaseUrl;
  String _openAiModel = defaultOpenAiModel;
  bool _initialized = false;

  AiProviderType get activeProvider => _activeProvider;
  String get geminiApiKey => _geminiApiKey;
  String get geminiModel => _geminiModel;
  String get openAiApiKey => _openAiApiKey;
  String get openAiBaseUrl => _openAiBaseUrl;
  String get openAiModel => _openAiModel;
  bool get isInitialized => _initialized;

  bool get hasGeminiKey => _geminiApiKey.trim().isNotEmpty;
  bool get hasOpenAiKey => _openAiApiKey.trim().isNotEmpty;

  bool get hasActiveCloudKey => switch (_activeProvider) {
    AiProviderType.geminiByok => hasGeminiKey,
    AiProviderType.openAiCompatible => hasOpenAiKey,
    AiProviderType.offlineGemma3n => hasGeminiKey || hasOpenAiKey,
  };

  String get activeModelName => switch (_activeProvider) {
    AiProviderType.geminiByok => _geminiModel,
    AiProviderType.openAiCompatible => _openAiModel,
    AiProviderType.offlineGemma3n => 'Gemma 3n',
  };

  static String maskedKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 8) return '••••';
    return '${trimmed.substring(0, 4)}••••${trimmed.substring(trimmed.length - 4)}';
  }

  Future<void> initialize() async {
    if (_initialized || _inMemory) return;
    final prefs = _prefs!;
    _activeProvider = AiProviderType.values.firstWhere(
      (e) => e.name == prefs.getString(_kActiveProviderKey),
      orElse: () => AiProviderType.geminiByok,
    );
    _geminiModel = prefs.getString(_kGeminiModelKey) ?? defaultGeminiModel;
    _openAiBaseUrl =
        prefs.getString(_kOpenAiBaseUrlKey) ?? defaultOpenAiBaseUrl;
    _openAiModel = prefs.getString(_kOpenAiModelKey) ?? defaultOpenAiModel;

    try {
      _geminiApiKey =
          (await _secureStorage?.read(key: _kGeminiApiKeySecure)) ?? '';
      _openAiApiKey =
          (await _secureStorage?.read(key: _kOpenAiApiKeySecure)) ?? '';
    } catch (_) {
      _geminiApiKey = '';
      _openAiApiKey = '';
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> setActiveProvider(AiProviderType type) async {
    _activeProvider = type;
    if (!_inMemory) {
      await _prefs?.setString(_kActiveProviderKey, type.name);
    }
    notifyListeners();
  }

  Future<void> saveGeminiConfig({
    required String apiKey,
    required String model,
  }) async {
    final cleanKey = apiKey.trim();
    final cleanModel = model.trim().isEmpty ? defaultGeminiModel : model.trim();
    _geminiApiKey = cleanKey;
    _geminiModel = cleanModel;

    if (!_inMemory) {
      await _prefs?.setString(_kGeminiModelKey, cleanModel);
      if (cleanKey.isEmpty) {
        await _secureStorage?.delete(key: _kGeminiApiKeySecure);
      } else {
        await _secureStorage?.write(
          key: _kGeminiApiKeySecure,
          value: cleanKey,
        );
      }
    }
    notifyListeners();
  }

  Future<void> clearGeminiKey() async {
    _geminiApiKey = '';
    if (!_inMemory) {
      await _secureStorage?.delete(key: _kGeminiApiKeySecure);
    }
    notifyListeners();
  }

  Future<void> saveOpenAiConfig({
    required String apiKey,
    required String baseUrl,
    required String model,
  }) async {
    final cleanKey = apiKey.trim();
    final cleanUrl = baseUrl.trim().isEmpty
        ? defaultOpenAiBaseUrl
        : baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanModel = model.trim().isEmpty ? defaultOpenAiModel : model.trim();

    _openAiApiKey = cleanKey;
    _openAiBaseUrl = cleanUrl;
    _openAiModel = cleanModel;

    if (!_inMemory) {
      await _prefs?.setString(_kOpenAiBaseUrlKey, cleanUrl);
      await _prefs?.setString(_kOpenAiModelKey, cleanModel);
      if (cleanKey.isEmpty) {
        await _secureStorage?.delete(key: _kOpenAiApiKeySecure);
      } else {
        await _secureStorage?.write(
          key: _kOpenAiApiKeySecure,
          value: cleanKey,
        );
      }
    }
    notifyListeners();
  }

  Future<void> clearOpenAiKey() async {
    _openAiApiKey = '';
    if (!_inMemory) {
      await _secureStorage?.delete(key: _kOpenAiApiKeySecure);
    }
    notifyListeners();
  }
}
