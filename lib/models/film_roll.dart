import 'film_format.dart';
import 'film_photo.dart';

enum RollStatus {
  shooting,   // 拍摄中
  developed;  // 已冲洗

  /// 反序列化两态解析：
  /// 历史数据中的 `archived`（含大小写与首尾空白变体）无损迁移为 [RollStatus.developed]，
  /// 未知/缺失值回退为 [RollStatus.shooting]。
  static RollStatus fromJsonValue(dynamic raw) {
    final value = raw is String ? raw.trim().toLowerCase() : '';
    switch (value) {
      case 'archived':
      case 'developed':
        return RollStatus.developed;
      case 'shooting':
      default:
        return RollStatus.shooting;
    }
  }
}

extension RollStatusExtension on RollStatus {
  String get label {
    switch (this) {
      case RollStatus.shooting:
        return '拍摄中';
      case RollStatus.developed:
        return '已冲洗';
    }
  }

  /// 两态互切：拍摄中 ↔ 已冲洗
  RollStatus get toggled =>
      this == RollStatus.shooting ? RollStatus.developed : RollStatus.shooting;
}

/// 胶卷档案模型
class FilmRoll {
  final String id;
  final String filmStock;      // 胶卷型号 (如 Kodak Portra 400)
  final String formatId;       // 画幅标识 (如 135_full, 120_6x6)
  final DateTime startDate;    // 开始拍摄时间
  final String endLocation;    // 结束拍摄地点
  final String? cameraId;      // 关联的用户相机 ID（外键，改名不失联）
  final String cameraModel;    // 所用相机型号 (如 Leica M6)
  final String scanner;        // 扫描仪型号 (如 Noritsu HS-1800, Fuji Frontier SP-3000)
  final String filmLab;        // 冲洗店 (如 白塔暗房、凡人摄影)
  final String notes;          // 备注栏
  final RollStatus status;     // 胶卷状态
  final String? coverPhotoPath;// 封面图路径
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<FilmPhoto> photos;

  const FilmRoll({
    required this.id,
    required this.filmStock,
    required this.formatId,
    required this.startDate,
    required this.endLocation,
    this.cameraId,
    required this.cameraModel,
    this.scanner = '',
    this.filmLab = '',
    this.notes = '',
    this.status = RollStatus.shooting,
    this.coverPhotoPath,
    required this.createdAt,
    required this.updatedAt,
    this.photos = const [],
  });

  FilmFormat get format => FilmFormat.findById(formatId);

  int get photoCount => photos.length;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'filmStock': filmStock,
      'formatId': formatId,
      'startDate': startDate.toIso8601String(),
      'endLocation': endLocation,
      'cameraId': cameraId,
      'cameraModel': cameraModel,
      'scanner': scanner,
      'filmLab': filmLab,
      'notes': notes,
      'status': status.name,
      'coverPhotoPath': coverPhotoPath,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'photos': photos.map((p) => p.toJson()).toList(),
    };
  }

  factory FilmRoll.fromJson(Map<String, dynamic> json) {
    var rawPhotos = json['photos'] as List<dynamic>? ?? [];
    List<FilmPhoto> photoList = rawPhotos
        .map((p) => FilmPhoto.fromJson(p as Map<String, dynamic>))
        .toList();

    String rawFormatId = (json['formatId'] as String?)?.trim() ?? '135_full';
    if (rawFormatId == '135_half' || rawFormatId == '135 半格' || rawFormatId.contains('半格') || rawFormatId.contains('72')) {
      rawFormatId = '135_half';
    } else if (rawFormatId == '135_full' || rawFormatId == '135 全画幅' || rawFormatId.contains('全画幅') || rawFormatId.contains('36')) {
      rawFormatId = '135_full';
    }

    return FilmRoll(
      id: json['id'] as String,
      filmStock: json['filmStock'] as String,
      formatId: rawFormatId,
      startDate: DateTime.parse(json['startDate'] as String),
      endLocation: json['endLocation'] as String? ?? '',
      cameraId: json['cameraId'] as String?,
      cameraModel: json['cameraModel'] as String? ?? '',
      scanner: json['scanner'] as String? ?? '',
      filmLab: json['filmLab'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      status: RollStatus.fromJsonValue(json['status']),
      coverPhotoPath: json['coverPhotoPath'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      photos: photoList,
    );
  }

  FilmRoll copyWith({
    String? id,
    String? filmStock,
    String? formatId,
    DateTime? startDate,
    String? endLocation,
    String? cameraId,
    bool clearCameraId = false,
    String? cameraModel,
    String? scanner,
    String? filmLab,
    String? notes,
    RollStatus? status,
    String? coverPhotoPath,
    bool clearCoverPhotoPath = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<FilmPhoto>? photos,
  }) {
    return FilmRoll(
      id: id ?? this.id,
      filmStock: filmStock ?? this.filmStock,
      formatId: formatId ?? this.formatId,
      startDate: startDate ?? this.startDate,
      endLocation: endLocation ?? this.endLocation,
      cameraId: clearCameraId ? null : (cameraId ?? this.cameraId),
      cameraModel: cameraModel ?? this.cameraModel,
      scanner: scanner ?? this.scanner,
      filmLab: filmLab ?? this.filmLab,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      coverPhotoPath: clearCoverPhotoPath ? null : (coverPhotoPath ?? this.coverPhotoPath),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      photos: photos ?? this.photos,
    );
  }
}
