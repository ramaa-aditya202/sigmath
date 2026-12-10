import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigmath/core/ai/ai_config_store.dart';
import 'package:sigmath/core/ai/offline/model_manager_store.dart';
import 'package:sigmath/core/settings/app_settings_controller.dart';
import 'package:sigmath/data/solution_repository.dart';
import 'package:sigmath/main.dart';
import 'package:sigmath/shared/widgets/floating_pill_nav_bar.dart';
import 'package:sigmath/shared/widgets/glowing_arc_gauge.dart';
import 'package:sigmath/shared/widgets/segmented_pill_toggle.dart';

void main() {
  testWidgets(
    'SigmathApp navigation, ID/EN switch, BYOK Keys, Model Manager, and ScanInputSheet',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettingsController(prefs);
      final repo = SolutionRepository.inMemory();
      final aiConfig = AiConfigStore.inMemory();
      final modelManager = ModelManagerStore.inMemory();

      await tester.pumpWidget(
        SigmathApp(
          settings: settings,
          repository: repo,
          aiConfig: aiConfig,
          modelManager: modelManager,
        ),
      );
      await tester.pumpAndSettle();

      // Welcome Screen visible
      expect(find.text('SIGMATH'), findsOneWidget);
      expect(find.text('Mulai Belajar'), findsOneWidget);

      // Tap Get Started -> MainShellScreen (Home tab)
      await tester.tap(find.text('Mulai Belajar'));
      await tester.pumpAndSettle();

      expect(find.byType(GlowingArcGauge), findsOneWidget);
      expect(find.byType(FloatingPillNavBar), findsOneWidget);
      expect(find.byType(SegmentedPillToggle), findsOneWidget);
      expect(find.text('Persamaan & Grafik Kuadrat'), findsOneWidget);

      // Switch to Topics tab
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Topik & Latihan'), findsOneWidget);
      expect(find.text('Aljabar'), findsOneWidget);

      // Switch to Videos tab with a saved exported video
      await repo.saveExportedVideo(
        ExportedVideoRecord(
          id: 'vid_test_1',
          solutionId: repo.allSolutions.first.id,
          title: 'Video Kuadrat Test',
          filePath: '/tmp/kuadrat.mp4',
          resolution: '1280x720 • 24fps',
          durationSec: 12.0,
          fileSizeBytes: 3145728,
          createdAt: DateTime(2026, 12, 3),
        ),
      );
      await tester.tap(find.byIcon(Icons.video_library_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Galeri Video MP4'), findsOneWidget);
      expect(find.text('Video Kuadrat Test'), findsOneWidget);

      await tester.tap(find.text('Video Kuadrat Test'));
      await tester.pumpAndSettle();
      expect(find.text('Putar Video'), findsOneWidget);
      expect(find.text('Bagikan MP4'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
      await tester.pumpAndSettle();

      // Switch to Settings tab -> open Model Manager (Phase 3)
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);

      await tester.tap(find.text('Model Offline (Gemma 3n)'));
      await tester.pumpAndSettle();
      expect(find.text('Manajer Model Offline'), findsOneWidget);
      expect(find.text('Gemma 3n E2B-it (Int4 Vision)'), findsOneWidget);
      expect(find.text('Gemma 3n E4B-it (Int4 Vision)'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();

      // Open BYOK Keys screen
      expect(find.text('Belum diatur'), findsOneWidget);
      await tester.tap(find.text('Cloud API Key (Gemini / OpenAI)'));
      await tester.pumpAndSettle();
      expect(find.text('Kunci API Cloud (BYOK)'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'AIzaDemoKey987654');
      await tester.tap(find.text('Simpan Konfigurasi'));
      await tester.pumpAndSettle();

      expect(aiConfig.hasGeminiKey, isTrue);
      expect(find.text('Gemini • Aktif'), findsOneWidget);

      // Dismiss saved SnackBar before tapping floating + button
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Toggle language ID -> EN
      await tester.scrollUntilVisible(
        find.text('Bahasa Aplikasi'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Bahasa Aplikasi'));
      await tester.pumpAndSettle();
      expect(find.text('English (EN)'), findsOneWidget);
      expect(find.text('App Language'), findsOneWidget);

      // Open center + ScanInputSheet
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Camera & Crop'), findsOneWidget);
      expect(find.text('Pick from Gallery'), findsOneWidget);
      expect(find.text('Type Math Problem (AI)'), findsOneWidget);
      expect(find.text('Offline Gemma 3n'), findsOneWidget);
    },
  );
}
