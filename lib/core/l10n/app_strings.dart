import '../settings/app_settings_controller.dart';
import '../storyboard/storyboard_models.dart';

/// Bilingual string helper (Indonesian & English).
class AppStrings {
  const AppStrings(this.locale);

  final AppLocale locale;

  bool get isId => locale == AppLocale.id;

  String t(String id, String en) => isId ? id : en;

  String get appName => 'SIGMATH';

  // Welcome
  String get welcomeTagline => t(
    'Ubah soal matematika menjadi video penjelasan animasi interaktif langsung di perangkatmu.',
    'Turn math problems into interactive animated explanation videos right on your device.',
  );
  String get getStarted => t('Mulai Belajar', 'Get started');
  String get openSettings => t('Pengaturan AI', 'AI settings');

  // Navigation
  String get navHome => t('Beranda', 'Home');
  String get navTopics => t('Topik', 'Topics');
  String get navVideos => t('Video', 'Videos');
  String get navSettings => t('Setelan', 'Settings');

  // Home
  String get weeklyProgress => t('Progres minggu ini', 'This week progress');
  String get seeTopics => t('Lihat topik', 'See topics');
  String get solvedCountLabel => t('Soal Selesai', 'Solved');
  String get savedVideosLabel => t('Video MP4', 'MP4 Videos');
  String get activeTopicsLabel => t('Topik Aktif', 'Active Topics');
  String get recentHistory => t('Riwayat Terbaru', 'Recent history');
  String get bookmarked => t('Tersimpan', 'Saved');
  String get noSavedSolutions => t(
    'Belum ada soal tersimpan. Ketuk ikon bookmark di pemutar untuk menyimpannya.',
    'No saved problems yet. Tap the bookmark icon inside the player to save one.',
  );
  String get noRecentSolutions => t(
    'Belum ada riwayat soal. Tekan tombol + di bawah untuk mulai.',
    'No history yet. Tap the + button below to get started.',
  );

  // Topics
  String get topicsTitle => t('Topik & Latihan', 'Topics & Practice');
  String get topicsOnTrack => t(
    'Semua materi SMP–SMA siap diputar offline',
    'SMP–SMA math topics ready offline',
  );
  String get practiceDemosLabel => t('contoh tersedia', 'demos ready');
  String get solvedWord => t('selesai', 'solved');
  String get openTopicAction => t('Pilih soal latihan', 'Choose practice');

  String topicName(MathTopic topic) {
    return switch (topic) {
      MathTopic.algebra => t('Aljabar', 'Algebra'),
      MathTopic.functions => t('Fungsi & Grafik', 'Functions & Graphs'),
      MathTopic.geometry2d => t('Geometri 2D', '2D Geometry'),
      MathTopic.trigonometry => t('Trigonometri', 'Trigonometry'),
      MathTopic.calculus => t('Kalkulus Dasar', 'Basic Calculus'),
      MathTopic.inequalities => t('Pertidaksamaan', 'Inequalities'),
    };
  }

  // Input Sheet (+)
  String get newExplanation => t('Buat Penjelasan Baru', 'New Explanation');
  String get chooseInputSubtitle => t(
    'Pilih cara memasukkan soal matematika',
    'Choose how to enter your math problem',
  );
  String get cameraCropTitle => t('Kamera & Crop Soal', 'Camera & Crop');
  String get cameraCropSub => t(
    'Foto soal dari buku atau catatan lalu potong area soal',
    'Snap a problem from book or notes and crop the question',
  );
  String get galleryCropTitle => t('Pilih dari Galeri', 'Pick from Gallery');
  String get galleryCropSub => t(
    'Impor gambar soal dari penyimpanan lalu potong area soal',
    'Import problem image from storage and crop the question',
  );
  String get typeProblemTitle =>
      t('Ketik Soal Matematika (AI)', 'Type Math Problem (AI)');
  String get typeProblemSub => t(
    'Tulis soal aljabar, kalkulus, trigonometri, atau soal cerita',
    'Enter algebra, calculus, trigonometry, or word problems',
  );
  String get typeProblemHint => t(
    'Contoh: Tentukan akar-akar dan grafik dari x^2 - 7x + 10 = 0',
    'Example: Find the roots and graph of x^2 - 7x + 10 = 0',
  );
  String get solveWithAi => t('Analisis dengan AI', 'Solve with AI');
  String get jsonTesterTitle =>
      t('Uji Storyboard JSON Langsung', 'Test Storyboard JSON Directly');
  String get jsonTesterSub => t(
    'Tempel JSON storyboard secara manual (mode developer)',
    'Paste storyboard JSON manually (developer mode)',
  );
  String get phase2Badge => t('BYOK', 'BYOK');
  String get readyNowBadge => t('Siap Dipakai', 'Ready');
  String get pasteJsonHint => t(
    'Tempel JSON SigmathStoryboard di sini...',
    'Paste SigmathStoryboard JSON here...',
  );
  String get loadSampleJson => t('Muat Contoh', 'Load Sample');
  String get validateAndPlay => t('Simpan & Putar', 'Save & Play');

  // BYOK Keys & AI Processing
  String get byokScreenTitle =>
      t('Kunci API Cloud (BYOK)', 'Cloud API Keys (BYOK)');
  String get byokPrivacyNote => t(
    'API key disimpan terenkripsi hanya di perangkat ini dan dikirim langsung ke penyedia AI pilihanmu.',
    'API keys are stored encrypted on this device only and sent directly to your chosen AI provider.',
  );
  String get setActiveProviderLabel =>
      t('Jadikan Penyedia AI Aktif', 'Use as Active Cloud Provider');
  String get apiKeyLabel => t('API Key', 'API Key');
  String get modelLabel => t('Model', 'Model');
  String get baseUrlLabel => t('Base URL', 'Base URL');
  String get testConnection => t('Uji Koneksi', 'Test Connection');
  String get testingConnection => t('Menguji koneksi...', 'Testing...');
  String get connectionSuccess =>
      t('Koneksi berhasil! Kunci valid.', 'Connection succeeded! Key is valid.');
  String get saveConfig => t('Simpan Konfigurasi', 'Save Configuration');
  String get deleteKey => t('Hapus Key', 'Delete Key');
  String get keySavedSnack =>
      t('Konfigurasi AI berhasil disimpan.', 'AI configuration saved.');
  String get configureApiKey => t('Atur API Key', 'Configure API Key');
  String get noKeyBanner => t(
    'Belum ada API key cloud. Atur Gemini atau OpenAI key untuk mulai menyelesaikan soal.',
    'No cloud API key configured yet. Add a Gemini or OpenAI key to start solving problems.',
  );

  // Cropper
  String get cropScreenTitle => t('Potong Area Soal', 'Crop Problem Area');
  String get cropConfirm => t('Potong & Analisis', 'Crop & Solve');
  String get cropHint => t(
    'Geser kotak atau sudut oranye agar hanya area soal yang terbaca.',
    'Drag the box or coral corners to frame only the math problem.',
  );

  // AI Processing stages
  String get aiSolvingTitle => t('Menyusun Penjelasan', 'Building Explanation');
  String get stagePreparingImage =>
      t('Mempersiapkan gambar soal...', 'Preparing problem image...');
  String get stageAnalyzingProblem =>
      t('Membaca soal matematika...', 'Reading math problem...');
  String get stageSolvingMath =>
      t('Menyelesaikan langkah & rumus...', 'Solving steps & formulas...');
  String get stageBuildingStoryboard =>
      t('Menyusun adegan animasi...', 'Composing animation scenes...');
  String get stageValidating =>
      t('Memvalidasi storyboard...', 'Validating storyboard...');
  String get cancelLabel => t('Batalkan', 'Cancel');
  String get retryLabel => t('Coba Lagi', 'Retry');

  // Model Manager (Phase 3)
  String get modelManagerTitle =>
      t('Manajer Model Offline', 'Offline Model Manager');
  String get hardwareHealthTitle =>
      t('Kesiapan Perangkat', 'Device Hardware Readiness');
  String get totalRamLabel => t('Total RAM', 'Total RAM');
  String get availRamLabel => t('RAM Tersedia', 'Avail RAM');
  String get freeStorageLabel => t('Ruang Kosong', 'Free Storage');
  String get ramOptimal => t('Optimal untuk Offline AI', 'Optimal for Offline AI');
  String get ramTight => t('RAM Cukup Ketat', 'Tight RAM');
  String get ramInsufficient => t('RAM Terlalu Kecil', 'Insufficient RAM');
  String get downloadModel => t('Unduh Model', 'Download Model');
  String get pauseDownload => t('Jeda', 'Pause');
  String get resumeDownload => t('Lanjutkan', 'Resume');
  String get verifyingFile => t('Memverifikasi SHA-256...', 'Verifying SHA-256...');
  String get setActiveOffline => t('Pakai Offline', 'Use Offline');
  String get activeOfflineBadge => t('Aktif Offline', 'Active Offline');
  String get installedBadge => t('Terpasang', 'Installed');
  String get importLocalTask => t('Impor File .task / URL', 'Import .task File / URL');
  String get gpuAccelTitle =>
      t('Akselerasi GPU (dengan fallback CPU)', 'GPU Acceleration (CPU fallback)');
  String get hfTokenTitle => t('Token Hugging Face (Opsional)', 'Hugging Face Token (Optional)');
  String get hfTokenHint => t(
    'Dibutuhkan jika mengunduh model Gemma 3n resmi dari repositori gated Hugging Face.',
    'Required when downloading gated Gemma 3n models directly from Hugging Face.',
  );
  String get offlineGemmaLabel => t('Offline Gemma 3n', 'Offline Gemma 3n');
  String get cloudByokLabel => t('Cloud BYOK', 'Cloud BYOK');

  // Videos & Export (Phase 4)
  String get videosTitle => t('Galeri Video MP4', 'MP4 Video Gallery');
  String get noVideosTitle =>
      t('Belum Ada Video MP4 Tersimpan', 'No Exported MP4 Videos Yet');
  String get noVideosBody => t(
    'Buka penjelasan matematika apa saja lalu tekan tombol Unduh untuk merender MP4 secara offline melalui Android MediaCodec.',
    'Open any math explanation and tap the Download button to render an MP4 offline via Android MediaCodec.',
  );
  String get startExportMp4 => t('Render & Simpan MP4', 'Render & Save MP4');
  String get exportingTitle => t('Merender Video MP4', 'Rendering MP4 Video');
  String get stageRenderingFrames =>
      t('Merekam frame animasi...', 'Rendering animation frames...');
  String get stageEncodingAudio =>
      t('Menyinkronkan audio TTS...', 'Encoding TTS audio...');
  String get stageMuxingMp4 =>
      t('Menggabungkan video & audio...', 'Muxing video & audio...');
  String get exportDoneTitle =>
      t('Video MP4 Siap!', 'MP4 Video Ready!');
  String get exportDoneSubtitle => t(
    'Tersimpan di Galeri Video dan folder Movies/Sigmath.',
    'Saved to Video Gallery and Movies/Sigmath folder.',
  );
  String get playVideoLabel => t('Putar Video', 'Play Video');
  String get shareVideoLabel => t('Bagikan MP4', 'Share MP4');
  String get deleteVideoLabel => t('Hapus Video', 'Delete Video');
  String get doneLabel => t('Selesai', 'Done');
  String get previewMetadataSheet =>
      t('Lihat Pratinjau Kartu Video', 'Preview Video Detail Sheet');

  // Settings
  String get settingsTitle => t('Pengaturan', 'Settings');
  String get aiEnginesSection => t('Mesin AI & Model', 'AI Engines & Models');
  String get offlineModelTitle =>
      t('Model Offline (Gemma 3n)', 'Offline Model (Gemma 3n)');
  String get offlineModelValue => t('Fase 3', 'Phase 3');
  String get cloudByokTitle =>
      t('Cloud API Key (Gemini / OpenAI)', 'Cloud API Keys (Gemini / OpenAI)');
  String get cloudByokValue => t('Fase 2', 'Phase 2');
  String get audioExportSection => t('Audio & Ekspor Video', 'Audio & Export');
  String get ttsSpeedTitle => t('Kecepatan Suara TTS', 'TTS Voice Speed');
  String get exportResolutionTitle =>
      t('Resolusi Ekspor MP4', 'MP4 Export Resolution');
  String get aspectRatioTitle => t('Rasio Kanvas', 'Canvas Aspect Ratio');
  String get appearanceLangSection =>
      t('Bahasa & Tampilan', 'Language & Display');
  String get appLanguageTitle => t('Bahasa Aplikasi', 'App Language');
  String get weeklyGoalTitle => t('Target Soal Mingguan', 'Weekly Goal');
  String get phaseReadyInfo => t(
    'Fitur ini disiapkan di fase berikutnya tanpa mengubah format storyboard.',
    'This module is scheduled for the next phase using the same storyboard contract.',
  );

  // Player
  String get playerStepsTab => t('Langkah Penjelasan', 'Explanation Steps');
  String get exportMp4 => t('Simpan MP4', 'Save MP4');
  String get sceneWord => t('Adegan', 'Scene');
  String get audioSynced => t('Audio TTS Sinkron', 'TTS Audio Synced');
  String get visualOnlyMode =>
      t('Mode Visual (TTS offline tidak tersedia)', 'Visual Mode (offline TTS unavailable)');
  String get preparingStage =>
      t('Menyiapkan panggung animasi & audio...', 'Preparing animation stage & audio...');
}
