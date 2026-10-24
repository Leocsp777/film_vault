/// 用户相机档案模型
class UserCamera {
  final String id;
  final String name;       // 相机型号 (如 Leica M6, Nikon FM2, Pentax 67)
  final String? brand;     // 相机品牌 (如 Leica, Nikon, Pentax)
  final String? format;    // 默认画幅规格 (如 135 旁轴, 135 单反, 120 6x6)
  final DateTime createdAt;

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
      format: json['format'] as String?,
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
