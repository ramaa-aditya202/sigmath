import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/ai_provider.dart';
import '../../core/ai/providers/gemini_byok_provider.dart';
import '../../core/ai/providers/openai_compatible_provider.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/primary_glow_button.dart';
import '../../shared/widgets/segmented_pill_toggle.dart';

class ByokKeysScreen extends StatefulWidget {
  const ByokKeysScreen({
    super.key,
    required this.aiConfig,
    required this.settings,
  });

  final AiConfigStore aiConfig;
  final AppSettingsController settings;

  @override
  State<ByokKeysScreen> createState() => _ByokKeysScreenState();
}

class _ByokKeysScreenState extends State<ByokKeysScreen> {
  static const _geminiPresets = [
    'gemini-2.5-flash',
    'gemini-2.5-pro',
    'gemini-2.0-flash',
  ];
  static const _openAiPresets = [
    'gpt-4o-mini',
    'gpt-4o',
    'deepseek-chat',
  ];

  late int _selectedTab;
  late final TextEditingController _geminiKeyCtrl;
  late final TextEditingController _geminiModelCtrl;
  late final TextEditingController _openAiKeyCtrl;
  late final TextEditingController _openAiUrlCtrl;
  late final TextEditingController _openAiModelCtrl;

  bool _obscureKey = true;
  bool _testing = false;
  bool? _testOk;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    _selectedTab =
        widget.aiConfig.activeProvider == AiProviderType.openAiCompatible
        ? 1
        : 0;
    _geminiKeyCtrl = TextEditingController(text: widget.aiConfig.geminiApiKey);
    _geminiModelCtrl = TextEditingController(text: widget.aiConfig.geminiModel);
    _openAiKeyCtrl = TextEditingController(text: widget.aiConfig.openAiApiKey);
    _openAiUrlCtrl = TextEditingController(text: widget.aiConfig.openAiBaseUrl);
    _openAiModelCtrl = TextEditingController(text: widget.aiConfig.openAiModel);
  }

  @override
  void dispose() {
    _geminiKeyCtrl.dispose();
    _geminiModelCtrl.dispose();
    _openAiKeyCtrl.dispose();
    _openAiUrlCtrl.dispose();
    _openAiModelCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveCurrent({bool popAfter = false}) async {
    final s = AppStrings(widget.settings.locale);
    if (_selectedTab == 0) {
      await widget.aiConfig.saveGeminiConfig(
        apiKey: _geminiKeyCtrl.text,
        model: _geminiModelCtrl.text,
      );
      await widget.aiConfig.setActiveProvider(AiProviderType.geminiByok);
    } else {
      await widget.aiConfig.saveOpenAiConfig(
        apiKey: _openAiKeyCtrl.text,
        baseUrl: _openAiUrlCtrl.text,
        model: _openAiModelCtrl.text,
      );
      await widget.aiConfig.setActiveProvider(AiProviderType.openAiCompatible);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(s.keySavedSnack)));
    if (popAfter) Navigator.of(context).pop();
  }

  Future<void> _testCurrent(AppStrings s) async {
    setState(() {
      _testing = true;
      _testOk = null;
      _testMessage = s.testingConnection;
    });

    try {
      final AiProvider provider = _selectedTab == 0
          ? GeminiByokProvider(
              apiKey: _geminiKeyCtrl.text,
              model: _geminiModelCtrl.text.trim().isEmpty
                  ? AiConfigStore.defaultGeminiModel
                  : _geminiModelCtrl.text.trim(),
            )
          : OpenAiCompatibleProvider(
              apiKey: _openAiKeyCtrl.text,
              baseUrl: _openAiUrlCtrl.text.trim().isEmpty
                  ? AiConfigStore.defaultOpenAiBaseUrl
                  : _openAiUrlCtrl.text.trim(),
              model: _openAiModelCtrl.text.trim().isEmpty
                  ? AiConfigStore.defaultOpenAiModel
                  : _openAiModelCtrl.text.trim(),
            );
      await provider.testConnection();
      if (!mounted) return;
      setState(() {
        _testOk = true;
        _testMessage = s.connectionSuccess;
      });
    } on AiProviderException catch (e) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testOk = false;
        _testMessage = e.toString();
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _deleteCurrent() async {
    if (_selectedTab == 0) {
      _geminiKeyCtrl.clear();
      await widget.aiConfig.clearGeminiKey();
    } else {
      _openAiKeyCtrl.clear();
      await widget.aiConfig.clearOpenAiKey();
    }
    if (!mounted) return;
    setState(() {
      _testOk = null;
      _testMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);
    final isGemini = _selectedTab == 0;
    final presets = isGemini ? _geminiPresets : _openAiPresets;
    final modelCtrl = isGemini ? _geminiModelCtrl : _openAiModelCtrl;
    final keyCtrl = isGemini ? _geminiKeyCtrl : _openAiKeyCtrl;

    return Scaffold(
      backgroundColor: TrackizerColors.gray100,
      appBar: AppBar(
        title: Text(s.byokScreenTitle),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          GlassSurfaceCard(
            padding: const EdgeInsets.all(14),
            borderColor: TrackizerColors.accentCyan.withValues(alpha: 0.25),
            child: Row(
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: TrackizerColors.accentCyan,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.byokPrivacyNote,
                    style: TrackizerTypography.bodySmall.copyWith(
                      color: TrackizerColors.grey20,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SegmentedPillToggle(
            labels: const ['Gemini API', 'OpenAI Compatible'],
            selectedIndex: _selectedTab,
            onChanged: (idx) {
              setState(() {
                _selectedTab = idx;
                _testOk = null;
                _testMessage = null;
              });
            },
          ),
          const SizedBox(height: 18),
          GlassSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.apiKeyLabel, style: TrackizerTypography.h2),
                const SizedBox(height: 8),
                _DarkTextField(
                  controller: keyCtrl,
                  hint: isGemini ? 'AIza...' : 'sk-...',
                  obscureText: _obscureKey,
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: TrackizerColors.grey40,
                      size: 20,
                    ),
                  ),
                ),
                if (!isGemini) ...[
                  const SizedBox(height: 14),
                  Text(s.baseUrlLabel, style: TrackizerTypography.h2),
                  const SizedBox(height: 8),
                  _DarkTextField(
                    controller: _openAiUrlCtrl,
                    hint: AiConfigStore.defaultOpenAiBaseUrl,
                  ),
                ],
                const SizedBox(height: 14),
                Text(s.modelLabel, style: TrackizerTypography.h2),
                const SizedBox(height: 8),
                _DarkTextField(
                  controller: modelCtrl,
                  hint: presets.first,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: presets.map((preset) {
                    final active = modelCtrl.text.trim() == preset;
                    return GestureDetector(
                      onTap: () => setState(() => modelCtrl.text = preset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? TrackizerColors.accentCoral.withValues(
                                  alpha: 0.18,
                                )
                              : TrackizerColors.gray100,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? TrackizerColors.accentCoral
                                : TrackizerColors.grey70,
                          ),
                        ),
                        child: Text(
                          preset,
                          style: TrackizerTypography.bodySmall.copyWith(
                            color: active
                                ? TrackizerColors.accentCoral50
                                : TrackizerColors.grey30,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          if (_testMessage != null) ...[
            const SizedBox(height: 12),
            GlassSurfaceCard(
              padding: const EdgeInsets.all(14),
              borderColor: _testOk == true
                  ? TrackizerColors.accentCyan
                  : _testOk == false
                  ? TrackizerColors.accentCoral
                  : TrackizerColors.grey60,
              child: Row(
                children: [
                  Icon(
                    _testOk == true
                        ? Icons.check_circle_rounded
                        : _testOk == false
                        ? Icons.error_outline_rounded
                        : Icons.sync_rounded,
                    color: _testOk == true
                        ? TrackizerColors.accentCyan
                        : _testOk == false
                        ? TrackizerColors.accentCoral
                        : TrackizerColors.grey30,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _testMessage!,
                      style: TrackizerTypography.bodySmall.copyWith(
                        color: TrackizerColors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          SecondaryDarkButton(
            label: _testing ? s.testingConnection : s.testConnection,
            icon: Icons.wifi_tethering_rounded,
            onPressed: _testing ? null : () => _testCurrent(s),
          ),
          const SizedBox(height: 12),
          PrimaryGlowButton(
            label: s.saveConfig,
            icon: Icons.check_rounded,
            onPressed: () => _saveCurrent(popAfter: true),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _deleteCurrent,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: TrackizerColors.grey40,
              size: 18,
            ),
            label: Text(
              s.deleteKey,
              style: TrackizerTypography.bodySmall.copyWith(
                color: TrackizerColors.grey40,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DarkTextField extends StatelessWidget {
  const _DarkTextField({
    required this.controller,
    required this.hint,
    this.obscureText = false,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TrackizerColors.gray100,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: TrackizerColors.white.withValues(alpha: 0.08),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: TrackizerTypography.bodyMedium.copyWith(
          color: TrackizerColors.white,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,
          hintStyle: TrackizerTypography.bodySmall,
          suffixIcon: suffixIcon,
        ),
      ),
    );
  }
}
