import 'dart:convert';

import 'package:flutter/services.dart';

/// Represents an Algerian bank entry loaded from `assets/config/algerian_banks.json`.
class AlgerianBank {
  final String id;
  final String code;
  final String nameEn;
  final String nameAr;
  final String demoRib20;

  const AlgerianBank({
    required this.id,
    required this.code,
    required this.nameEn,
    required this.nameAr,
    required this.demoRib20,
  });

  String localizedName(bool isArabic) => isArabic ? nameAr : nameEn;

  bool matchesQuery(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return code.toLowerCase().contains(q) ||
        nameEn.toLowerCase().contains(q) ||
        nameAr.toLowerCase().contains(q);
  }

  factory AlgerianBank.fromJson(Map<String, dynamic> j) => AlgerianBank(
        id: j['id'] as String,
        code: j['code'] as String,
        nameEn: j['nameEn'] as String,
        nameAr: j['nameAr'] as String,
        demoRib20: j['demoRib20'] as String,
      );
}

/// Loads Algerian banks and BaridiMob demo RIP from the single JSON config file
/// (`assets/config/algerian_banks.json`), so new banks can be added without code changes.
class AlgerianBanksConfig {
  static const String assetPath = 'assets/config/algerian_banks.json';

  final String baridiMobDemoRip;
  final List<AlgerianBank> banks;

  const AlgerianBanksConfig({
    required this.baridiMobDemoRip,
    required this.banks,
  });

  static AlgerianBanksConfig? _cached;

  static Future<AlgerianBanksConfig> load({AssetBundle? bundle}) async {
    if (_cached != null && bundle == null) return _cached!;
    final raw = await (bundle ?? rootBundle).loadString(assetPath);
    final parsed = parseJson(raw);
    if (bundle == null) _cached = parsed;
    return parsed;
  }

  static AlgerianBanksConfig parseJson(String rawJson) {
    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    final list = (map['banks'] as List)
        .map((e) => AlgerianBank.fromJson(e as Map<String, dynamic>))
        .toList();
    return AlgerianBanksConfig(
      baridiMobDemoRip:
          (map['baridiMobDemoRip'] as String?) ?? '00799999004512893401',
      banks: List.unmodifiable(list),
    );
  }
}
