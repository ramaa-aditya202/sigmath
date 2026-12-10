import 'package:material_ui/material_ui.dart';

import '../../core/ai/ai_config_store.dart';
import '../../core/ai/offline/model_manager_store.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/floating_pill_nav_bar.dart';
import '../home/home_screen.dart';
import '../input/scan_input_sheet.dart';
import '../player/player_screen.dart';
import '../settings/settings_screen.dart';
import '../topics/topics_screen.dart';
import '../videos/videos_screen.dart';

/// Root 4-tab shell with Trackizer's floating pill bottom navigation bar and glowing + FAB.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.aiConfig,
    required this.modelManager,
    this.initialTab = 0,
  });

  final SolutionRepository repository;
  final AppSettingsController settings;
  final AiConfigStore aiConfig;
  final ModelManagerStore modelManager;
  final int initialTab;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentTab;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab.clamp(0, 3);
  }

  void _openPlayer(SolutionRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          solution: record,
          repository: widget.repository,
          settings: widget.settings,
        ),
      ),
    );
  }

  void _openScanInputSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScanInputSheet(
        repository: widget.repository,
        settings: widget.settings,
        aiConfig: widget.aiConfig,
        modelManager: widget.modelManager,
        onStoryboardSaved: _openPlayer,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);

    return Scaffold(
      backgroundColor: TrackizerColors.gray100,
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentTab,
            children: [
              HomeScreen(
                repository: widget.repository,
                settings: widget.settings,
                onOpenTopics: () => setState(() => _currentTab = 1),
                onOpenSettings: () => setState(() => _currentTab = 3),
                onOpenSolution: _openPlayer,
              ),
              TopicsScreen(
                repository: widget.repository,
                settings: widget.settings,
                onOpenSettings: () => setState(() => _currentTab = 3),
                onOpenSolution: _openPlayer,
                onRequestNewJson: _openScanInputSheet,
              ),
              VideosScreen(
                repository: widget.repository,
                settings: widget.settings,
                onOpenSettings: () => setState(() => _currentTab = 3),
              ),
              SettingsScreen(
                settings: widget.settings,
                aiConfig: widget.aiConfig,
                modelManager: widget.modelManager,
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingPillNavBar(
              currentIndex: _currentTab,
              onTabSelected: (idx) => setState(() => _currentTab = idx),
              onCenterAddPressed: _openScanInputSheet,
              labels: [s.navHome, s.navTopics, s.navVideos, s.navSettings],
            ),
          ),
        ],
      ),
    );
  }
}
