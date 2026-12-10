import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/ai_provider.dart';
import '../../core/ai/offline/model_manager_store.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/storyboard/sample_storyboards.dart';
import '../../core/storyboard/storyboard_parser.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/primary_glow_button.dart';
import '../../shared/widgets/segmented_pill_toggle.dart';
import '../settings/byok_keys_screen.dart';
import '../settings/model_manager_screen.dart';
import 'ai_processing_screen.dart';
import 'problem_crop_screen.dart';

/// Opened by the center glowing + FAB: Camera+Crop, Gallery+Crop, Type Problem (AI), or JSON tester.
class ScanInputSheet extends StatefulWidget {
  const ScanInputSheet({
    super.key,
    required this.repository,
    required this.settings,
    required this.aiConfig,
    required this.modelManager,
    required this.onStoryboardSaved,
  });

  final SolutionRepository repository;
  final AppSettingsController settings;
  final AiConfigStore aiConfig;
  final ModelManagerStore modelManager;
  final ValueChanged<SolutionRecord> onStoryboardSaved;

  @override
  State<ScanInputSheet> createState() => _ScanInputSheetState();
}

class _ScanInputSheetState extends State<ScanInputSheet> {
  final TextEditingController _problemCtrl = TextEditingController();
  final TextEditingController _jsonController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _showTextEditor = false;
  bool _showJsonEditor = false;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _problemCtrl.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  Future<void> _openByokKeys() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ByokKeysScreen(
          aiConfig: widget.aiConfig,
          settings: widget.settings,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openModelManager() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModelManagerScreen(
          modelManager: widget.modelManager,
          aiConfig: widget.aiConfig,
          settings: widget.settings,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  bool get _isEngineReady {
    if (widget.aiConfig.activeProvider == AiProviderType.offlineGemma3n) {
      return widget.modelManager.hasInstalledModel;
    }
    return widget.aiConfig.hasActiveCloudKey;
  }

  Future<bool> _ensureEngineReady() async {
    if (_isEngineReady) return true;
    if (widget.aiConfig.activeProvider == AiProviderType.offlineGemma3n) {
      await _openModelManager();
    } else {
      await _openByokKeys();
    }
    return mounted && _isEngineReady;
  }

  Future<void> _pickAndSolveImage(ImageSource source) async {
    final s = AppStrings(widget.settings.locale);
    if (!await _ensureEngineReady()) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2200,
        maxHeight: 2200,
        imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      final rawBytes = await picked.readAsBytes();
      if (!mounted) return;

      final Uint8List? cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute<Uint8List>(
          builder: (_) => ProblemCropScreen(
            imageBytes: rawBytes,
            settings: widget.settings,
          ),
        ),
      );
      if (cropped == null || !mounted) return;

      final nav = Navigator.of(context);
      nav.pop();
      await nav.push(
        MaterialPageRoute<void>(
          builder: (_) => AiProcessingScreen(
            request: AiSolveRequest(
              imageBytes: cropped,
              imageMimeType: 'image/png',
              language: widget.settings.locale.name,
            ),
            aiConfig: widget.aiConfig,
            modelManager: widget.modelManager,
            repository: widget.repository,
            settings: widget.settings,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.t("Gagal mengambil gambar", "Image pick failed")}: $e')),
      );
    }
  }

  Future<void> _solveTypedProblem() async {
    final text = _problemCtrl.text.trim();
    if (text.isEmpty) return;

    if (!await _ensureEngineReady()) return;

    if (!mounted) return;
    final nav = Navigator.of(context);
    nav.pop();
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => AiProcessingScreen(
          request: AiSolveRequest(
            problemText: text,
            language: widget.settings.locale.name,
          ),
          aiConfig: widget.aiConfig,
          modelManager: widget.modelManager,
          repository: widget.repository,
          settings: widget.settings,
        ),
      ),
    );
  }

  void _loadSampleJson() {
    final sample = SampleStoryboards.all.first.storyboard;
    setState(() {
      _errorText = null;
      _jsonController.text = const JsonEncoder.withIndent(
        '  ',
      ).convert(sample.toJson());
    });
  }

  Future<void> _submitJson() async {
    setState(() {
      _errorText = null;
      _saving = true;
    });
    try {
      final result = StoryboardParser.parse(_jsonController.text);
      final record = await widget.repository.saveStoryboard(
        storyboard: result.storyboard,
        problemText: result.storyboard.title,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onStoryboardSaved(record);
    } on StoryboardParseException catch (e) {
      setState(() => _errorText = e.message);
    } catch (e) {
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);
    final isOfflineMode =
        widget.aiConfig.activeProvider == AiProviderType.offlineGemma3n;
    final engineReady = _isEngineReady;
    final providerLabel = isOfflineMode
        ? (widget.modelManager.hasInstalledModel
              ? '${widget.modelManager.activeModelStatus?.spec.shortName ?? "Gemma 3n"} • Offline'
              : s.t(
                  'Gemma 3n belum terpasang. Ketuk untuk unduh / impor.',
                  'Gemma 3n not installed yet. Tap to download or import.',
                ))
        : (widget.aiConfig.hasActiveCloudKey
              ? (widget.aiConfig.activeProvider ==
                        AiProviderType.openAiCompatible
                    ? 'OpenAI • ${widget.aiConfig.openAiModel}'
                    : 'Gemini • ${widget.aiConfig.geminiModel}')
              : s.noKeyBanner);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: TrackizerColors.grey80,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: TrackizerColors.grey60,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(s.newExplanation, style: TrackizerTypography.h4),
              const SizedBox(height: 4),
              Text(s.chooseInputSubtitle, style: TrackizerTypography.bodyMedium),
              const SizedBox(height: 12),

              // Quick Engine Mode Toggle (Cloud BYOK <-> Offline Gemma 3n)
              SegmentedPillToggle(
                labels: [s.cloudByokLabel, s.offlineGemmaLabel],
                selectedIndex: isOfflineMode ? 1 : 0,
                onChanged: (idx) async {
                  if (idx == 1) {
                    await widget.aiConfig.setActiveProvider(
                      AiProviderType.offlineGemma3n,
                    );
                  } else {
                    await widget.aiConfig.setActiveProvider(
                      widget.aiConfig.hasOpenAiKey && !widget.aiConfig.hasGeminiKey
                          ? AiProviderType.openAiCompatible
                          : AiProviderType.geminiByok,
                    );
                  }
                  if (mounted) setState(() {});
                },
              ),
              const SizedBox(height: 10),

              // Active Provider banner
              GlassSurfaceCard(
                onTap: isOfflineMode ? _openModelManager : _openByokKeys,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                borderColor: engineReady
                    ? TrackizerColors.accentCyan.withValues(alpha: 0.4)
                    : TrackizerColors.accentCoral.withValues(alpha: 0.4),
                child: Row(
                  children: [
                    Icon(
                      isOfflineMode
                          ? Icons.memory_rounded
                          : (engineReady
                                ? Icons.bolt_rounded
                                : Icons.key_rounded),
                      color: engineReady
                          ? TrackizerColors.accentCyan
                          : TrackizerColors.accentCoral,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        providerLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TrackizerTypography.bodySmall.copyWith(
                          color: TrackizerColors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      engineReady
                          ? s.t('Ubah', 'Change')
                          : (isOfflineMode
                                ? s.t('Unduh', 'Setup')
                                : s.configureApiKey),
                      style: TrackizerTypography.h1.copyWith(
                        color: engineReady
                            ? TrackizerColors.accentCyan
                            : TrackizerColors.accentCoral,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              _InputOptionTile(
                icon: Icons.camera_alt_rounded,
                accent: TrackizerColors.accentCoral,
                title: s.cameraCropTitle,
                subtitle: s.cameraCropSub,
                badge: s.phase2Badge,
                isHighlight: true,
                onTap: () => _pickAndSolveImage(ImageSource.camera),
              ),
              const SizedBox(height: 10),
              _InputOptionTile(
                icon: Icons.photo_library_rounded,
                accent: TrackizerColors.primaryPurpleUi,
                title: s.galleryCropTitle,
                subtitle: s.galleryCropSub,
                badge: s.phase2Badge,
                onTap: () => _pickAndSolveImage(ImageSource.gallery),
              ),
              const SizedBox(height: 10),
              _InputOptionTile(
                icon: Icons.edit_note_rounded,
                accent: TrackizerColors.accentCyan,
                title: s.typeProblemTitle,
                subtitle: s.typeProblemSub,
                badge: s.readyNowBadge,
                onTap: () => setState(() {
                  _showTextEditor = !_showTextEditor;
                  _showJsonEditor = false;
                }),
              ),
              if (_showTextEditor) ...[
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: TrackizerColors.gray100,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: TrackizerColors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _problemCtrl,
                    maxLines: 3,
                    style: TrackizerTypography.bodyMedium.copyWith(
                      color: TrackizerColors.white,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: s.typeProblemHint,
                      hintStyle: TrackizerTypography.bodySmall,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PrimaryGlowButton(
                  label: s.solveWithAi,
                  icon: Icons.auto_awesome_rounded,
                  height: 46,
                  onPressed: _solveTypedProblem,
                ),
              ],
              const SizedBox(height: 10),
              _InputOptionTile(
                icon: Icons.data_object_rounded,
                accent: TrackizerColors.grey30,
                title: s.jsonTesterTitle,
                subtitle: s.jsonTesterSub,
                badge: 'JSON',
                onTap: () {
                  setState(() {
                    _showJsonEditor = !_showJsonEditor;
                    _showTextEditor = false;
                    if (_showJsonEditor && _jsonController.text.isEmpty) {
                      _loadSampleJson();
                    }
                  });
                },
              ),
              if (_showJsonEditor) ...[
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: TrackizerColors.gray100,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: TrackizerColors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _jsonController,
                    maxLines: 6,
                    style: TrackizerTypography.bodySmall.copyWith(
                      fontFamily: 'monospace',
                      color: TrackizerColors.grey10,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: s.pasteJsonHint,
                      hintStyle: TrackizerTypography.bodySmall,
                    ),
                  ),
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: TrackizerTypography.bodySmall.copyWith(
                      color: TrackizerColors.accentCoral,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryDarkButton(
                        label: s.loadSampleJson,
                        height: 46,
                        onPressed: _loadSampleJson,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryGlowButton(
                        label: s.validateAndPlay,
                        height: 46,
                        onPressed: _saving ? null : _submitJson,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InputOptionTile extends StatelessWidget {
  const _InputOptionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.onTap,
    this.isHighlight = false,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback onTap;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return GlassSurfaceCard(
      onTap: onTap,
      borderColor: isHighlight ? accent.withValues(alpha: 0.45) : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TrackizerTypography.h2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: TrackizerTypography.bodySmall.copyWith(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TrackizerTypography.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: TrackizerColors.grey40,
          ),
        ],
      ),
    );
  }
}
