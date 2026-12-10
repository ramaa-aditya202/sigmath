import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/offline/model_manager_store.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/neon_progress_bar.dart';
import '../../shared/widgets/primary_glow_button.dart';

/// Trackizer-styled Manager for On-Device Gemma 3n `.task` models, RAM guardrails,
/// resumable downloads, local `.task` imports, HF token, and GPU toggle.
class ModelManagerScreen extends StatefulWidget {
  const ModelManagerScreen({
    super.key,
    required this.modelManager,
    required this.aiConfig,
    required this.settings,
  });

  final ModelManagerStore modelManager;
  final AiConfigStore aiConfig;
  final AppSettingsController settings;

  @override
  State<ModelManagerScreen> createState() => _ModelManagerScreenState();
}

class _ModelManagerScreenState extends State<ModelManagerScreen> {
  late final TextEditingController _hfTokenCtrl;
  bool _obscureToken = true;

  @override
  void initState() {
    super.initState();
    _hfTokenCtrl = TextEditingController(text: widget.modelManager.hfToken);
    widget.modelManager.refreshInstalledStates();
  }

  @override
  void dispose() {
    _hfTokenCtrl.dispose();
    super.dispose();
  }

  String _fmtMb(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
    return '${mb.toStringAsFixed(0)} MB';
  }

  String _fmtSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '';
    final mbps = bytesPerSec / (1024 * 1024);
    return mbps >= 1
        ? '${mbps.toStringAsFixed(1)} MB/s'
        : '${(bytesPerSec / 1024).toStringAsFixed(0)} KB/s';
  }

  Future<void> _showImportOrUrlDialog(ModelStatus status, AppStrings s) async {
    final pathCtrl = TextEditingController();
    final urlCtrl = TextEditingController(text: status.spec.defaultDownloadUrl);
    var tab = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: TrackizerColors.grey80,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(status.spec.shortName, style: TrackizerTypography.h4),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.t('Path Lokal', 'Local Path')),
                        selected: tab == 0,
                        onSelected: (_) => setDialogState(() => tab = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.t('URL Kustom', 'Custom URL')),
                        selected: tab == 1,
                        onSelected: (_) => setDialogState(() => tab = 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (tab == 0)
                  TextField(
                    controller: pathCtrl,
                    style: TrackizerTypography.bodySmall.copyWith(
                      color: TrackizerColors.white,
                    ),
                    decoration: InputDecoration(
                      labelText: s.t('Path file .task di HP', '.task path on device'),
                      hintText: '/storage/emulated/0/Download/gemma-3n.task',
                      hintStyle: TrackizerTypography.bodySmall,
                    ),
                  )
                else
                  TextField(
                    controller: urlCtrl,
                    style: TrackizerTypography.bodySmall.copyWith(
                      color: TrackizerColors.white,
                    ),
                    decoration: InputDecoration(
                      labelText: s.t('URL Unduhan Langsung', 'Direct Download URL'),
                      hintStyle: TrackizerTypography.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(s.cancelLabel),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                if (tab == 0) {
                  try {
                    await widget.modelManager.registerLocalModelPath(
                      status.spec.id,
                      pathCtrl.text,
                    );
                    await widget.aiConfig.setActiveProvider(
                      AiProviderType.offlineGemma3n,
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                } else {
                  await widget.modelManager.startDownload(
                    status.spec.id,
                    customUrl: urlCtrl.text,
                  );
                }
              },
              child: Text(
                tab == 0 ? s.t('Impor', 'Import') : s.downloadModel,
                style: const TextStyle(color: TrackizerColors.accentCoral),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);

    return AnimatedBuilder(
      animation: Listenable.merge([widget.modelManager, widget.aiConfig]),
      builder: (context, _) {
        final hw = widget.modelManager.hardwareInfo;
        final models = widget.modelManager.models;
        final isOfflineActive =
            widget.aiConfig.activeProvider == AiProviderType.offlineGemma3n;

        return Scaffold(
          backgroundColor: TrackizerColors.gray100,
          appBar: AppBar(
            title: Text(s.modelManagerTitle),
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              // Hardware Readiness Card
              GlassSurfaceCard(
                padding: const EdgeInsets.all(16),
                borderColor: hw.totalRamGb >= 6
                    ? TrackizerColors.accentCyan.withValues(alpha: 0.32)
                    : TrackizerColors.accentCoral.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.memory_rounded,
                          color: TrackizerColors.accentCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.hardwareHealthTitle,
                            style: TrackizerTypography.h2,
                          ),
                        ),
                        Text(
                          hw.supportedAbis.isNotEmpty
                              ? hw.supportedAbis.first
                              : 'arm64',
                          style: TrackizerTypography.bodySmall.copyWith(
                            color: TrackizerColors.accentCyan,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _HwStat(
                            label: s.totalRamLabel,
                            value: '${hw.totalRamGb.toStringAsFixed(1)} GB',
                          ),
                        ),
                        Expanded(
                          child: _HwStat(
                            label: s.availRamLabel,
                            value: '${hw.availRamGb.toStringAsFixed(1)} GB',
                          ),
                        ),
                        Expanded(
                          child: _HwStat(
                            label: s.freeStorageLabel,
                            value: '${hw.freeStorageGb.toStringAsFixed(1)} GB',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Model Catalog Cards
              ...models.map((status) {
                final spec = status.spec;
                final compat = widget.modelManager.ramAdvisoryFor(spec);
                final isSelected =
                    widget.modelManager.activeModelId == spec.id &&
                    status.state == ModelInstallState.installed;
                final compatColor = switch (compat) {
                  RamCompatibility.optimal => TrackizerColors.accentCyan,
                  RamCompatibility.tight => TrackizerColors.accentCoral50,
                  RamCompatibility.insufficient => TrackizerColors.accentCoral,
                };
                final compatLabel = switch (compat) {
                  RamCompatibility.optimal => s.ramOptimal,
                  RamCompatibility.tight => s.ramTight,
                  RamCompatibility.insufficient => s.ramInsufficient,
                };

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GlassSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    borderColor: isSelected && isOfflineActive
                        ? TrackizerColors.accentCyan.withValues(alpha: 0.55)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                spec.name,
                                style: TrackizerTypography.h3,
                              ),
                            ),
                            if (status.state == ModelInstallState.installed)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: TrackizerColors.accentCyan.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isSelected && isOfflineActive
                                      ? s.activeOfflineBadge
                                      : s.installedBadge,
                                  style: TrackizerTypography.bodySmall.copyWith(
                                    color: TrackizerColors.accentCyan,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.isId ? spec.descriptionId : spec.descriptionEn,
                          style: TrackizerTypography.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _PillTag(
                              text: '~${(spec.expectedSizeMb / 1024).toStringAsFixed(1)} GB',
                              color: TrackizerColors.grey30,
                            ),
                            _PillTag(
                              text: 'Min ${spec.minRamGb.toStringAsFixed(0)} GB RAM',
                              color: TrackizerColors.primaryPurpleUi,
                            ),
                            _PillTag(text: compatLabel, color: compatColor),
                          ],
                        ),
                        if (status.state == ModelInstallState.downloading ||
                            status.state == ModelInstallState.paused ||
                            status.state == ModelInstallState.verifying) ...[
                          const SizedBox(height: 14),
                          NeonProgressBar(
                            progress: status.progress,
                            color: TrackizerColors.accentCoral,
                            height: 5,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                status.state == ModelInstallState.verifying
                                    ? s.verifyingFile
                                    : '${_fmtMb(status.downloadedBytes)} / ${_fmtMb(status.totalBytes)}',
                                style: TrackizerTypography.bodySmall,
                              ),
                              Text(
                                _fmtSpeed(status.speedBytesPerSec),
                                style: TrackizerTypography.bodySmall.copyWith(
                                  color: TrackizerColors.accentCoral50,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (status.errorMessage != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            status.errorMessage!,
                            style: TrackizerTypography.bodySmall.copyWith(
                              color: TrackizerColors.accentCoral,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        _buildActionRow(status, isSelected, isOfflineActive, s),
                      ],
                    ),
                  ),
                );
              }),

              // Acceleration & HF Token Card
              GlassSurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.gpuAccelTitle,
                            style: TrackizerTypography.h2,
                          ),
                        ),
                        Switch(
                          value: widget.modelManager.preferGpu,
                          activeThumbColor: TrackizerColors.accentCyan,
                          onChanged: widget.modelManager.setPreferGpu,
                        ),
                      ],
                    ),
                    const Divider(color: TrackizerColors.grey70, height: 22),
                    Text(s.hfTokenTitle, style: TrackizerTypography.h2),
                    const SizedBox(height: 4),
                    Text(s.hfTokenHint, style: TrackizerTypography.bodySmall),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: TrackizerColors.gray100,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: TrackizerColors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: TextField(
                        controller: _hfTokenCtrl,
                        obscureText: _obscureToken,
                        style: TrackizerTypography.bodySmall.copyWith(
                          color: TrackizerColors.white,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'hf_...',
                          hintStyle: TrackizerTypography.bodySmall,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscureToken = !_obscureToken),
                            icon: Icon(
                              _obscureToken
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                              color: TrackizerColors.grey40,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SecondaryDarkButton(
                      label: s.saveConfig,
                      height: 44,
                      onPressed: () async {
                        await widget.modelManager.saveHfToken(_hfTokenCtrl.text);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.keySavedSnack)),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionRow(
    ModelStatus status,
    bool isSelected,
    bool isOfflineActive,
    AppStrings s,
  ) {
    final id = status.spec.id;
    switch (status.state) {
      case ModelInstallState.notInstalled:
      case ModelInstallState.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrimaryGlowButton(
              label: s.downloadModel,
              icon: Icons.download_rounded,
              height: 44,
              onPressed: () => widget.modelManager.startDownload(id),
            ),
            const SizedBox(height: 8),
            SecondaryDarkButton(
              label: s.importLocalTask,
              icon: Icons.folder_open_rounded,
              height: 42,
              onPressed: () => _showImportOrUrlDialog(status, s),
            ),
          ],
        );
      case ModelInstallState.downloading:
        return Row(
          children: [
            Expanded(
              child: SecondaryDarkButton(
                label: s.pauseDownload,
                icon: Icons.pause_rounded,
                height: 42,
                onPressed: () => widget.modelManager.pauseDownload(id),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryDarkButton(
                label: s.cancelLabel,
                icon: Icons.close_rounded,
                height: 42,
                onPressed: () => widget.modelManager.cancelDownload(id),
              ),
            ),
          ],
        );
      case ModelInstallState.paused:
        return Row(
          children: [
            Expanded(
              child: PrimaryGlowButton(
                label: s.resumeDownload,
                icon: Icons.play_arrow_rounded,
                height: 42,
                onPressed: () => widget.modelManager.startDownload(id),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryDarkButton(
                label: s.cancelLabel,
                icon: Icons.close_rounded,
                height: 42,
                onPressed: () => widget.modelManager.cancelDownload(id),
              ),
            ),
          ],
        );
      case ModelInstallState.verifying:
        return const SizedBox.shrink();
      case ModelInstallState.installed:
        return Row(
          children: [
            Expanded(
              child: PrimaryGlowButton(
                label: isSelected && isOfflineActive
                    ? s.activeOfflineBadge
                    : s.setActiveOffline,
                icon: Icons.check_circle_outline_rounded,
                height: 44,
                onPressed: () async {
                  await widget.modelManager.setActiveModel(id);
                  await widget.aiConfig.setActiveProvider(
                    AiProviderType.offlineGemma3n,
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              onPressed: () => widget.modelManager.deleteModel(id),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: TrackizerColors.accentCoral,
              ),
            ),
          ],
        );
    }
  }
}

class _HwStat extends StatelessWidget {
  const _HwStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TrackizerTypography.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: TrackizerTypography.h2),
      ],
    );
  }
}

class _PillTag extends StatelessWidget {
  const _PillTag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TrackizerTypography.bodySmall.copyWith(
          color: color,
          fontSize: 11,
        ),
      ),
    );
  }
}
