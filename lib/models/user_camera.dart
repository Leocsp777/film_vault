/// 用户相机档案模型
class UserCamera {
  final String id;
  final String name;       // 相机型号 (如 Leica M6, Nikon FM2, Pentax 67)
  final String? brand;     // 相机品牌 (如 Leica, Nikon, Pentax)
  final String? format;    // 默认画幅规格 (如 135 / 35mm, 120 中画幅, 4×5 大画幅)
  final DateTime createdAt;

  /// 现行画幅选项（与设计基准 renderAddCameraModal 对齐，已移除「傻瓜机」）
  static const List<String> formatOptions = [
    '135 / 35mm',
    '120 中画幅',
    '4×5 大画幅',
  ];

  /// 已下线的历史画幅文案 → 现行画幅（仅用于历史数据安全兼容）
  static const Map<String, String> _legacyFormatAliases = {
    '傻瓜机': '135 / 35mm',
  };

  /// 将历史遗留画幅文案归一化为现行画幅；空值返回 null，未知值原样返回
  static String? normalizeLegacyFormat(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return _legacyFormatAliases[trimmed] ?? trimmed;
  }

  /// 将任意历史画幅文案映射到弹窗的 3 个现行选项之一（无法归类返回 null）
  static String? toDialogFormat(String? raw) {
    final normalized = normalizeLegacyFormat(raw);
    if (normalized == null) return null;
    if (formatOptions.contains(normalized)) return normalized;
    final lower = normalized.toLowerCase();
    if (lower.contains('120') ||
        normalized.contains('中画幅') ||
        lower.contains('6x6') ||
        lower.contains('6x7') ||
        lower.contains('6x9')) {
      return '120 中画幅';
    }
    if (normalized.contains('大画幅') ||
        lower.contains('4x5') ||
        normalized.contains('4×5')) {
      return '4×5 大画幅';
    }
    if (lower.contains('135') ||
        normalized.contains('半格') ||
        normalized.contains('旁轴') ||
        normalized.contains('单反') ||
        normalized.contains('便携')) {
      return '135 / 35mm';
    }
    return null;
  }

  const UserCamera({
    required this.id,
    required this.name,
    this.brand,
    this.format,
    required this.createdAt,
  });

  /// 获取相机的完整展示名称（输入的品牌 + 型号，例如：Canon FT-b）
  String get fullName {
    final b = brand?.trim() ?? '';
    final n = name.trim();
    if (b.isNotEmpty) {
      if (n.toLowerCase().startsWith(b.toLowerCase())) {
        return n;
      }
      return '$b $n';
    }
    return n;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'brand': brand,
      'format': format,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserCamera.fromJson(Map<String, dynamic> json) {
    return UserCamera(
      id: json['id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String?,
      format: normalizeLegacyFormat(json['format'] as String?),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  UserCamera copyWith({
    String? id,
    String? name,
    String? brand,
    String? format,
    DateTime? createdAt,
  }) {
    return UserCamera(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      format: format ?? this.format,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserCamera &&
          runtimeType == other.runtimeType &&
          name.trim().toLowerCase() == other.name.trim().toLowerCase();

  @override
  int get hashCode => name.trim().toLowerCase().hashCode;
}
