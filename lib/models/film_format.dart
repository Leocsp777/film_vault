/// 胶卷画幅规格定义
class FilmFormat {
  final String id;
  final String displayName;
  final String subTitle;
  final double aspectRatio;
  final int defaultFrames;

  const FilmFormat({
    required this.id,
    required this.displayName,
    required this.subTitle,
    required this.aspectRatio,
    required this.defaultFrames,
  });

  static const List<FilmFormat> presets = [
    FilmFormat(
      id: '135_full',
      displayName: '135 全画幅',
      subTitle: '36x24mm (3:2)',
      aspectRatio: 3.0 / 2.0,
      defaultFrames: 36,
    ),
    FilmFormat(
      id: '135_half',
      displayName: '135 半格',
      subTitle: '18x24mm (3:4)',
      aspectRatio: 3.0 / 4.0,
      defaultFrames: 72,
    ),
    FilmFormat(
      id: '120_6x6',
      displayName: '120 (6×6)',
      subTitle: '56x56mm (1:1)',
      aspectRatio: 1.0,
      defaultFrames: 12,
    ),
    FilmFormat(
      id: '120_6x7',
      displayName: '120 (6×7)',
      subTitle: '56x70mm (4:5)',
      aspectRatio: 4.0 / 5.0,
      defaultFrames: 10,
    ),
    FilmFormat(
      id: '120_6x45',
      displayName: '120 (6×4.5)',
      subTitle: '56x42mm (4:3)',
      aspectRatio: 4.0 / 3.0,
      defaultFrames: 16,
    ),
    FilmFormat(
      id: '120_6x9',
      displayName: '120 (6×9)',
      subTitle: '56x84mm (3:2)',
      aspectRatio: 3.0 / 2.0,
      defaultFrames: 8,
    ),
    FilmFormat(
      id: 'large_4x5',
      displayName: '4×5 大画幅',
      subTitle: 'Sheet Film (5:4)',
      aspectRatio: 5.0 / 4.0,
      defaultFrames: 1,
    ),
  ];

  static FilmFormat findById(String id) {
    final trimmed = id.trim();
    return presets.firstWhere(
      (f) => f.id == trimmed || f.displayName == trimmed,
      orElse: () {
        if (trimmed.contains('半格') || trimmed.contains('72')) {
          return presets.firstWhere((f) => f.id == '135_half');
        }
        if (trimmed.contains('全画幅') || trimmed.contains('36') || trimmed.contains('135')) {
          return presets.firstWhere((f) => f.id == '135_full');
        }
        if (trimmed.contains('6x6') || trimmed.contains('6×6')) {
          return presets.firstWhere((f) => f.id == '120_6x6');
        }
        if (trimmed.contains('6x7') || trimmed.contains('6×7')) {
          return presets.firstWhere((f) => f.id == '120_6x7');
        }
        if (trimmed.contains('6x45') || trimmed.contains('6×4.5')) {
          return presets.firstWhere((f) => f.id == '120_6x45');
        }
        if (trimmed.contains('6x9') || trimmed.contains('6×9')) {
          return presets.firstWhere((f) => f.id == '120_6x9');
        }
        if (trimmed.contains('4x5') || trimmed.contains('4×5') || trimmed.contains('大画幅')) {
          return presets.firstWhere((f) => f.id == 'large_4x5');
        }
        return presets[0];
      },
    );
  }
}
