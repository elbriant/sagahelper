import 'package:flutter/material.dart';

class BulletinMeta {
  final List<Bulletin> list;
  final List<String> popupList;
  final String? defaultPopup;

  const BulletinMeta({
    required this.list,
    this.popupList = const [],
    this.defaultPopup,
  });

  factory BulletinMeta.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? {};
    final popup = data['popup'] as Map<String, dynamic>? ?? {};

    return BulletinMeta(
      list: (data['list'] as List<dynamic>?)
              ?.map((e) => Bulletin.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      popupList: (popup['popupList'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      defaultPopup: popup['defaultPopup'] as String?,
    );
  }

  List<Bulletin> get filteredList => list;
}

class Bulletin {
  final String cid;
  final String title;
  final int category;
  final String displayTime;
  final int updatedAt;
  final bool sticky;
  final int displayType;
  final String header;
  final String content;
  final String jumpLink;
  final String bannerImageUrl;

  const Bulletin({
    required this.cid,
    required this.title,
    required this.category,
    required this.displayTime,
    required this.updatedAt,
    this.sticky = false,
    this.displayType = 0,
    this.header = '',
    this.content = '',
    this.jumpLink = '',
    this.bannerImageUrl = '',
  });

  static String _cleanTitle(String? raw) {
    if (raw == null) return '';
    return raw.replaceAll('\\n', '\n');
  }

  factory Bulletin.fromJson(Map<String, dynamic> json) {
    return Bulletin(
      cid: json['cid'] as String? ?? '',
      title: _cleanTitle(json['title'] as String?),
      category: json['category'] as int? ?? 0,
      displayTime: json['displayTime'] as String? ?? '',
      updatedAt: json['updatedAt'] as int? ?? 0,
      sticky: json['sticky'] as bool? ?? false,
    );
  }

  factory Bulletin.fromJsonDetail(Map<String, dynamic> json) {
    return Bulletin(
      cid: json['cid'] as String? ?? '',
      title: _cleanTitle(json['title'] as String?),
      category: json['category'] as int? ?? 0,
      displayTime: json['displayTime'] as String? ?? '',
      updatedAt: json['updatedAt'] as int? ?? 0,
      sticky: false,
      displayType: json['displayType'] as int? ?? 0,
      header: json['header'] as String? ?? '',
      content: json['content'] as String? ?? '',
      jumpLink: json['jumpLink'] as String? ?? '',
      bannerImageUrl: json['bannerImageUrl'] as String? ?? '',
    );
  }

  Bulletin copyWith({
    String? cid,
    String? title,
    int? category,
    String? displayTime,
    int? updatedAt,
    bool? sticky,
    int? displayType,
    String? header,
    String? content,
    String? jumpLink,
    String? bannerImageUrl,
  }) {
    return Bulletin(
      cid: cid ?? this.cid,
      title: title ?? this.title,
      category: category ?? this.category,
      displayTime: displayTime ?? this.displayTime,
      updatedAt: updatedAt ?? this.updatedAt,
      sticky: sticky ?? this.sticky,
      displayType: displayType ?? this.displayType,
      header: header ?? this.header,
      content: content ?? this.content,
      jumpLink: jumpLink ?? this.jumpLink,
      bannerImageUrl: bannerImageUrl ?? this.bannerImageUrl,
    );
  }

  String get groupLabel => switch (category) {
        1 => 'EVENT',
        2 => 'SYSTEM',
        4 => 'NEWS',
        _ => 'NEWS',
      };

  Color get groupColor => switch (category) {
        1 => const Color(0xFF7E57C2),
        2 => const Color(0xFF42A5F5),
        _ => const Color(0xFF78909C),
      };

  bool get hasBannerImage =>
      bannerImageUrl.isNotEmpty && displayType == 2;

  bool get isJumpLinkWeb =>
      jumpLink.startsWith('http://') || jumpLink.startsWith('https://');
}
