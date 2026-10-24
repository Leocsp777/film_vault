/// 单张胶片照片记录
class FilmPhoto {
  final String id;
  final String rollId;
  final String filePath;
  final String fileName;
  final int frameNumber;
  final DateTime importedAt;
  final DateTime? captureDate;
  final String? focalLength;
  final String? aperture;
  final String? shutterSpeed;
  final String? notes;
  final int rotation; // 0, 1, 2, 3 (每单位代表顺时针 90 度)

  const FilmPhoto({
    required this.id,
    required this.rollId,
    required this.filePath,
    required this.fileName,
    required this.frameNumber,
    required this.importedAt,
    this.captureDate,
    this.focalLength,
    this.aperture,
    this.shutterSpeed,
    this.notes,
    this.rotation = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'rollId': rollId,
      'filePath': filePath,
      'fileName': fileName,
      'frameNumber': frameNumber,
      'importedAt': importedAt.toIso8601String(),
      'captureDate': captureDate?.toIso8601String(),
      'focalLength': focalLength,
      'aperture': aperture,
      'shutterSpeed': shutterSpeed,
      'notes': notes,
      'rotation': rotation,
    };
  }

  factory FilmPhoto.fromJson(Map<String, dynamic> json) {
    return FilmPhoto(
      id: json['id'] as String,
      rollId: json['rollId'] as String,
      filePath: json['filePath'] as String,
      fileName: json['fileName'] as String? ?? '',
      frameNumber: (json['frameNumber'] as num?)?.toInt() ?? 1,
      importedAt: DateTime.parse(json['importedAt'] as String),
      captureDate: json['captureDate'] != null
          ? DateTime.tryParse(json['captureDate'] as String)
          : null,
      focalLength: json['focalLength'] as String?,
      aperture: json['aperture'] as String?,
      shutterSpeed: json['shutterSpeed'] as String?,
      notes: json['notes'] as String?,
      rotation: (json['rotation'] as num?)?.toInt() ?? 0,
    );
  }

  FilmPhoto copyWith({
    String? id,
    String? rollId,
    String? filePath,
    String? fileName,
    int? frameNumber,
    DateTime? importedAt,
    DateTime? captureDate,
    String? focalLength,
    String? aperture,
    String? shutterSpeed,
    String? notes,
    int? rotation,
  }) {
    return FilmPhoto(
      id: id ?? this.id,
      rollId: rollId ?? this.rollId,
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      frameNumber: frameNumber ?? this.frameNumber,
      importedAt: importedAt ?? this.importedAt,
      captureDate: captureDate ?? this.captureDate,
      focalLength: focalLength ?? this.focalLength,
      aperture: aperture ?? this.aperture,
      shutterSpeed: shutterSpeed ?? this.shutterSpeed,
      notes: notes ?? this.notes,
      rotation: rotation ?? this.rotation,
    );
  }
}
