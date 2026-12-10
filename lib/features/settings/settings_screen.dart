import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/offline/model_manager_store.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../shared/widgets/glass_surface_card.dart';
import 'byok_keys_screen.dart';
import 'model_manager_screen.dart';

/// Trackizer "Settings" adaptation with grouped dark cards.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.aiConfig,
    required this.modelManager,
  });

  final AppSettingsController settings;
  final AiConfigStore aiConfig;
  final ModelManagerStore modelManager;

  String _exportPresetLabel(VideoExportPreset p) => switch (p) {
    VideoExportPreset.hd720p24 => '720p â€¢ 24fps',
    VideoExportPreset.hd720p30 => '720p â€¢ 30fps',
    VideoExportPreset.fhd1080p30 => '1080p â€¢ 30fps',
  };

  String _aspectLabel(VideoAspectPreset a) => switch (a) {
    VideoAspectPreset.landscape16x9 => '16:9',
    VideoAspectPreset.portrait9x16 => '9:16',
  };

  void _cycleExportPreset() {
    const vals = VideoExportPreset.values;
    final next = vals[(vals.indexOf(settings.exportPreset) + 1) % vals.length];
    settings.setExportPreset(next);
  }

  void _cycleAspectPreset() {
    final next = settings.aspectPreset == VideoAspectPreset.landscape16x9
        ? VideoAspectPreset.portrait9x16
        : VideoAspectPreset.landscape16x9;
    settings.setAspectPreset(next);
  }

  void _cycleTtsSpeed() {
    const rates = [0.42, 0.5, 0.62];
    final currentIdx = rates.indexWhere(
      (r) => (r - settings.ttsRate).abs() < 0.05,
    );
    final next = rates[(currentIdx + 1) % rates.length];
    settings.setTtsRate(next);
  }

  void _cycleWeeklyGoal() {
    const goals = [5, 10, 15, 20];
    final idx = goals.indexOf(settings.weeklyGoal);
    settings.setWeeklyGoal(goals[(idx + 1) % goals.length]);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(settings.locale);
    final ttsLabel = settings.ttsRate < 0.46
        ? s.t('Lambat', 'Slow')
        : settings.ttsRate > 0.56
        ? s.t('Cepat', 'Fast')
        : s.t('Normal', 'Normal');

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
        children: [
          Text(
            s.settingsTitle,
            textAlign: TextAlign.center,
            style: TrackizerTypography.bodyLarge.copyWith(
              color: TrackizerColors.grey30,
            ),
          ),
          const SizedBox(height: 20),
          // Profile / App summary header matching Trackizer Settings
          Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      TrackizerColors.accentCoral,
                      TrackizerColors.primaryPurple,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: TrackizerColors.accentCoral.withValues(alpha: 0.3),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'Î£',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: TrackizerColors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Sigmath Tutor', style: TrackizerTypography.h4),
              const SizedBox(height: 2),
              Text(
                s.t('Mode Offline & Hybrid BYOK', 'Offline & Hybrid BYOK Mode'),
                style: TrackizerTypography.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(s.aiEnginesSection, style: TrackizerTypography.h2),
          const SizedBox(height: 10),
          GlassSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.memory_rounded,
                  title: s.offlineModelTitle,
                  value: modelManager.hasInstalledModel
                      ? (aiConfig.activeProvider ==
                                AiProviderType.offlineGemma3n
                            ? '${modelManager.activeModelStatus?.spec.shortName ?? "Gemma 3n"} • ${s.t("Aktif", "Active")}'
                            : s.installedBadge)
                      : s.t('Belum diunduh', 'Not downloaded'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ModelManagerScreen(
                        modelManager: modelManager,
                        aiConfig: aiConfig,
                        settings: settings,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: TrackizerColors.grey70),
                _SettingsRow(
                  icon: Icons.key_rounded,
                  title: s.cloudByokTitle,
                  value: aiConfig.hasActiveCloudKey
                      ? (aiConfig.activeProvider ==
                                AiProviderType.openAiCompatible
                            ? 'OpenAI • ${s.t("Aktif", "Active")}'
                            : 'Gemini • ${s.t("Aktif", "Active")}')
                      : s.t('Belum diatur', 'Not set'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ByokKeysScreen(
                        aiConfig: aiConfig,
                        settings: settings,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(s.audioExportSection, style: TrackizerTypography.h2),
          const SizedBox(height: 10),
          GlassSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.record_voice_over_rounded,
                  title: s.ttsSpeedTitle,
                  value: ttsLabel,
                  onTap: _cycleTtsSpeed,
                ),
                const Divider(height: 1, color: TrackizerColors.grey70),
                _SettingsRow(
                  icon: Icons.hd_rounded,
                  title: s.exportResolutionTitle,
                  value: _exportPresetLabel(settings.exportPreset),
                  onTap: _cycleExportPreset,
                ),
                const Divider(height: 1, color: TrackizerColors.grey70),
                _SettingsRow(
                  icon: Icons.aspect_ratio_rounded,
                  title: s.aspectRatioTitle,
                  value: _aspectLabel(settings.aspectPreset),
                  onTap: _cycleAspectPreset,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(s.appearanceLangSection, style: TrackizerTypography.h2),
          const SizedBox(height: 10),
          GlassSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _SettingsRow(
                  icon: Icons.translate_rounded,
                  title: s.appLanguageTitle,
                  value: settings.locale == AppLocale.id
                      ? 'Indonesia (ID)'
                      : 'English (EN)',
                  onTap: () {
                    settings.setLocale(
                      settings.locale == AppLocale.id
                          ? AppLocale.en
                          : AppLocale.id,
                    );
                  },
                ),
                const Divider(height: 1, color: TrackizerColors.grey70),
                _SettingsRow(
                  icon: Icons.flag_rounded,
                  title: s.weeklyGoalTitle,
                  value: '${settings.weeklyGoal} ${s.t("soal", "problems")}',
                  onTap: _cycleWeeklyGoal,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: TrackizerColors.grey30, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(title, style: TrackizerTypography.h2),
            ),
            Text(
              value,
              style: TrackizerTypography.bodySmall.copyWith(
                color: TrackizerColors.grey30,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: TrackizerColors.grey40,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
