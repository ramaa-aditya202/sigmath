import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/ai/ai_config_store.dart';
import 'core/ai/offline/model_manager_store.dart';
import 'core/settings/app_settings_controller.dart';
import 'core/theme/trackizer_theme.dart';
import 'data/solution_repository.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/shell/main_shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final settings = AppSettingsController(prefs);
  final repository = SolutionRepository(prefs: prefs);
  final aiConfig = AiConfigStore(prefs: prefs);
  final modelManager = ModelManagerStore(prefs: prefs);

  await Future.wait([
    repository.initialize(),
    aiConfig.initialize(),
    modelManager.initialize(),
  ]);

  runApp(
    SigmathApp(
      settings: settings,
      repository: repository,
      aiConfig: aiConfig,
      modelManager: modelManager,
    ),
  );
}

class SigmathApp extends StatefulWidget {
  const SigmathApp({
    super.key,
    required this.settings,
    required this.repository,
    required this.aiConfig,
    required this.modelManager,
  });

  final AppSettingsController settings;
  final SolutionRepository repository;
  final AiConfigStore aiConfig;
  final ModelManagerStore modelManager;

  @override
  State<SigmathApp> createState() => _SigmathAppState();
}

class _SigmathAppState extends State<SigmathApp> {
  int _initialTab = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.settings,
        widget.repository,
        widget.aiConfig,
        widget.modelManager,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Sigmath',
          debugShowCheckedModeBanner: false,
          theme: TrackizerTheme.dark(),
          home: widget.settings.onboardingDone
              ? MainShellScreen(
                  repository: widget.repository,
                  settings: widget.settings,
                  aiConfig: widget.aiConfig,
                  modelManager: widget.modelManager,
                  initialTab: _initialTab,
                )
              : WelcomeScreen(
                  settings: widget.settings,
                  onContinue: () async {
                    _initialTab = 0;
                    await widget.settings.completeOnboarding();
                  },
                  onOpenSettings: () async {
                    _initialTab = 3;
                    await widget.settings.completeOnboarding();
                  },
                ),
        );
      },
    );
  }
}
