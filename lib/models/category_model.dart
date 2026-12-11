import 'dart:ui';

class CategoryModel {
  final String id;
  final String nameEn;
  final String nameBn;
  final String icon;
  final List<Color> gradientColors;
  final List<String> keywords;

  /// Sort position. Firestore categories are written in steps of 10.
  final int order;

  /// False hides the category from users (soft delete).
  final bool active;
  int videoCount;

  CategoryModel({
    required this.id,
    required this.nameEn,
    required this.nameBn,
    required this.icon,
    required this.gradientColors,
    required this.keywords,
    this.order = 0,
    this.active = true,
    this.videoCount = 0,
  });

  /// Reads both the built-in [CategoryData] maps and Firestore documents
  /// (pass the document id in as `id`).
  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    final gradientHexList = map['gradient'] as List<dynamic>;
    return CategoryModel(
      id: map['id'] as String,
      nameEn: map['nameEn'] as String,
      nameBn: map['nameBn'] as String? ?? map['nameEn'] as String,
      icon: map['icon'] as String,
      gradientColors: gradientHexList
          .map((hex) => Color(int.parse(hex as String)))
          .toList(),
      keywords: List<String>.from(map['keywords'] as List<dynamic>),
      order: (map['order'] as num?)?.toInt() ?? 0,
      active: map['active'] as bool? ?? true,
    );
  }

  /// The fields stored in a `categories/{id}` document, without the
  /// `updatedAt` / `updatedBy` stamps that AdminRepository adds.
  Map<String, dynamic> toFirestoreFields() {
    return {
      'nameEn': nameEn,
      'nameBn': nameBn,
      'icon': icon,
      'gradient': gradientColors.map(colorToHex).toList(),
      'keywords': keywords,
      'order': order,
      'active': active,
    };
  }

  CategoryModel copyWith({
    String? id,
    String? nameEn,
    String? nameBn,
    String? icon,
    List<Color>? gradientColors,
    List<String>? keywords,
    int? order,
    bool? active,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      nameEn: nameEn ?? this.nameEn,
      nameBn: nameBn ?? this.nameBn,
      icon: icon ?? this.icon,
      gradientColors: gradientColors ?? this.gradientColors,
      keywords: keywords ?? this.keywords,
      order: order ?? this.order,
      active: active ?? this.active,
      videoCount: videoCount,
    );
  }

  /// Formats a colour the way [CategoryData] stores it, e.g. `0xFFFF6B35`.
  static String colorToHex(Color color) {
    final argb = color.toARGB32().toRadixString(16).padLeft(8, '0');
    return '0x${argb.toUpperCase()}';
  }

  String getName(String languageCode) {
    return languageCode == 'bn' ? nameBn : nameEn;
  }
}
