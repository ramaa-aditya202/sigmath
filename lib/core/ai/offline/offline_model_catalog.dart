class OfflineModelSpec {
  const OfflineModelSpec({
    required this.id,
    required this.name,
    required this.shortName,
    required this.descriptionId,
    required this.descriptionEn,
    required this.expectedSizeMb,
    required this.minRamGb,
    required this.recommendedRamGb,
    required this.supportsVision,
    required this.defaultDownloadUrl,
    this.expectedSha256,
  });

  final String id;
  final String name;
  final String shortName;
  final String descriptionId;
  final String descriptionEn;
  final int expectedSizeMb;
  final double minRamGb;
  final double recommendedRamGb;
  final bool supportsVision;
  final String defaultDownloadUrl;
  final String? expectedSha256;

  String get fileName => '$id.task';
}

abstract final class OfflineModelCatalog {
  static const List<OfflineModelSpec> all = [
    OfflineModelSpec(
      id: 'gemma-3n-e2b-it',
      name: 'Gemma 3n E2B-it (Int4 Vision)',
      shortName: 'Gemma 3n E2B',
      descriptionId:
          'Ringan & cepat untuk HP RAM 6–8 GB. Mendukung input foto soal & teks langsung di perangkat.',
      descriptionEn:
          'Fast & compact for 6–8 GB RAM phones. Supports both problem photos and text offline.',
      expectedSizeMb: 3100,
      minRamGb: 5.5,
      recommendedRamGb: 8.0,
      supportsVision: true,
      defaultDownloadUrl:
          'https://huggingface.co/google/gemma-3n-E2B-it-litert-preview/resolve/main/gemma-3n-E2B-it-int4.task',
    ),
    OfflineModelSpec(
      id: 'gemma-3n-e4b-it',
      name: 'Gemma 3n E4B-it (Int4 Vision)',
      shortName: 'Gemma 3n E4B',
      descriptionId:
          'Penalaran matematika lebih kuat untuk soal SMA kompleks. Disarankan HP RAM 12 GB+.',
      descriptionEn:
          'Stronger high-school math reasoning for complex problems. Recommended for 12 GB+ RAM devices.',
      expectedSizeMb: 4400,
      minRamGb: 7.5,
      recommendedRamGb: 12.0,
      supportsVision: true,
      defaultDownloadUrl:
          'https://huggingface.co/google/gemma-3n-E4B-it-litert-preview/resolve/main/gemma-3n-E4B-it-int4.task',
    ),
  ];

  static OfflineModelSpec? findById(String? id) {
    if (id == null) return null;
    for (final spec in all) {
      if (spec.id == id) return spec;
    }
    return null;
  }
}
