import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/ai_provider.dart';
import '../../core/ai/ai_solver_service.dart';
import '../../core/ai/offline/model_manager_store.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/glowing_arc_gauge.dart';
import '../../shared/widgets/primary_glow_button.dart';
import '../player/player_screen.dart';
import '../settings/byok_keys_screen.dart';
import '../settings/model_manager_screen.dart';

/// Animated Trackizer progress screen while Cloud/On-Device AI solves the math problem.
class AiProcessingScreen extends StatefulWidget {
  const AiProcessingScreen({
    super.key,
    required this.request,
    required this.aiConfig,
    required this.modelManager,
    required this.repository,
    required this.settings,
  });

  final AiSolveRequest request;
  final AiConfigStore aiConfig;
  final ModelManagerStore modelManager;
  final SolutionRepository repository;
  final AppSettingsController settings;

  @override
  State<AiProcessingScreen> createState() => _AiProcessingScreenState();
}

class _AiProcessingScreenState extends State<AiProcessingScreen> {
  AiSolveStage _stage = AiSolveStage.analyzingProblem;
  bool _cancelled = false;
  String? _errorMessage;
  bool _isAuthError = false;

  @override
  void initState() {
    super.initState();
    _startSolving();
  }

  double get _stageProgress => switch (_stage) {
    AiSolveStage.preparingImage => 0.18,
    AiSolveStage.analyzingProblem => 0.36,
    AiSolveStage.solvingMath => 0.62,
    AiSolveStage.buildingStoryboard => 0.84,
    AiSolveStage.validating => 0.96,
  };

  String _stageText(AppStrings s) => switch (_stage) {
    AiSolveStage.preparingImage => s.stagePreparingImage,
    AiSolveStage.analyzingProblem => s.stageAnalyzingProblem,
    AiSolveStage.solvingMath => s.stageSolvingMath,
    AiSolveStage.buildingStoryboard => s.stageBuildingStoryboard,
    AiSolveStage.validating => s.stageValidating,
  };

  Future<void> _startSolving() async {
    setState(() {
      _cancelled = false;
      _errorMessage = null;
      _isAuthError = false;
      _stage = widget.request.hasImage
          ? AiSolveStage.preparingImage
          : AiSolveStage.analyzingProblem;
    });

    try {
      final solver = AiSolverService(
        configStore: widget.aiConfig,
        repository: widget.repository,
        modelManager: widget.modelManager,
      );
      final record = await solver.solveAndSave(
        widget.request,
        onStage: (st) {
          if (mounted) setState(() => _stage = st);
        },
        isCancelled: () => _cancelled || !mounted,
      );

      if (!mounted || _cancelled) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(
            solution: record,
            repository: widget.repository,
            settings: widget.settings,
          ),
        ),
      );
    } on AiProviderException catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _errorMessage = e.message;
        _isAuthError = e.isAuthError;
      });
    } catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _errorMessage = e.toString();
        _isAuthError = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);

    return Scaffold(
      backgroundColor: TrackizerColors.gray100,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () {
                      _cancelled = true;
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      s.aiSolvingTitle,
                      textAlign: TextAlign.center,
                      style: TrackizerTypography.h3,
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0.1,
                  end: _errorMessage == null ? _stageProgress : 0.25,
                ),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (context, val, _) {
                  return GlowingArcGauge(
                    progress: val,
                    size: 240,
                    accentColor: _errorMessage != null
                        ? TrackizerColors.accentCoral
                        : TrackizerColors.accentCyan,
                    centerContent: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _errorMessage != null
                              ? Icons.error_outline_rounded
                              : Icons.auto_awesome_rounded,
                          size: 38,
                          color: _errorMessage != null
                              ? TrackizerColors.accentCoral
                              : TrackizerColors.accentCyan,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage != null
                              ? 'Oops'
                              : '${(val * 100).round()}%',
                          style: TrackizerTypography.h5,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.aiConfig.activeModelName,
                          style: TrackizerTypography.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              if (_errorMessage == null)
                Text(
                  _stageText(s),
                  textAlign: TextAlign.center,
                  style: TrackizerTypography.h3,
                )
              else
                GlassSurfaceCard(
                  borderColor: TrackizerColors.accentCoral.withValues(
                    alpha: 0.5,
                  ),
                  child: Column(
                    children: [
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TrackizerTypography.bodyMedium.copyWith(
                          color: TrackizerColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              if (widget.request.hasImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    widget.request.imageBytes!,
                    height: 110,
                    fit: BoxFit.contain,
                  ),
                )
              else if (widget.request.hasText)
                GlassSurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    widget.request.problemText!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TrackizerTypography.bodyMedium,
                  ),
                ),
              const Spacer(),
              if (_errorMessage == null)
                SecondaryDarkButton(
                  label: s.cancelLabel,
                  onPressed: () {
                    _cancelled = true;
                    Navigator.of(context).pop();
                  },
                )
              else ...[
                if (_isAuthError) ...[
                  PrimaryGlowButton(
                    label:
                        widget.aiConfig.activeProvider ==
                            AiProviderType.offlineGemma3n
                        ? s.modelManagerTitle
                        : s.configureApiKey,
                    icon:
                        widget.aiConfig.activeProvider ==
                            AiProviderType.offlineGemma3n
                        ? Icons.memory_rounded
                        : Icons.key_rounded,
                    onPressed: () async {
                      final isOffline =
                          widget.aiConfig.activeProvider ==
                          AiProviderType.offlineGemma3n;
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => isOffline
                              ? ModelManagerScreen(
                                  modelManager: widget.modelManager,
                                  aiConfig: widget.aiConfig,
                                  settings: widget.settings,
                                )
                              : ByokKeysScreen(
                                  aiConfig: widget.aiConfig,
                                  settings: widget.settings,
                                ),
                        ),
                      );
                      if (mounted &&
                          (widget.aiConfig.hasActiveCloudKey ||
                              widget.modelManager.hasInstalledModel)) {
                        await _startSolving();
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                SecondaryDarkButton(
                  label: s.retryLabel,
                  icon: Icons.refresh_rounded,
                  onPressed: _startSolving,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
