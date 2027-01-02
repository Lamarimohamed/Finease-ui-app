import 'dart:convert';

import 'package:flutter/services.dart';

import '../../data/models.dart';

class SubscriptionPlanOption {
  final String id;
  final String nameEn;
  final String nameAr;
  final SubscriptionCycle cycle;
  final int priceDzdCentimes;

  const SubscriptionPlanOption({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.cycle,
    required this.priceDzdCentimes,
  });

  String localizedName(bool isArabic) => isArabic ? nameAr : nameEn;

  factory SubscriptionPlanOption.fromJson(Map<String, dynamic> j) =>
      SubscriptionPlanOption(
        id: j['id'] as String,
        nameEn: j['nameEn'] as String,
        nameAr: j['nameAr'] as String,
        cycle: SubscriptionCycle.values.firstWhere(
          (e) => e.name == j['cycle'],
          orElse: () => SubscriptionCycle.monthly,
        ),
        priceDzdCentimes: (j['priceDzdCentimes'] as num).toInt(),
      );
}

class SubscriptionCatalogItem {
  final String id;
  final String category; // streaming | music | games | cloud | software | custom
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final List<SubscriptionPlanOption> plans;

  const SubscriptionCatalogItem({
    required this.id,
    required this.category,
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.plans,
  });

  String localizedName(bool isArabic) => isArabic ? nameAr : nameEn;
  String localizedDescription(bool isArabic) =>
      isArabic ? descriptionAr : descriptionEn;

  factory SubscriptionCatalogItem.fromJson(Map<String, dynamic> j) =>
      SubscriptionCatalogItem(
        id: j['id'] as String,
        category: j['category'] as String,
        nameEn: j['nameEn'] as String,
        nameAr: j['nameAr'] as String,
        descriptionEn: (j['descriptionEn'] as String?) ?? '',
        descriptionAr: (j['descriptionAr'] as String?) ?? '',
        plans: (j['plans'] as List)
            .map((e) =>
                SubscriptionPlanOption.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class SubscriptionsCatalogConfig {
  static const String assetPath = 'assets/config/subscriptions_catalog.json';

  final List<SubscriptionCatalogItem> services;

  const SubscriptionsCatalogConfig({required this.services});

  static SubscriptionsCatalogConfig? _cached;

  static Future<SubscriptionsCatalogConfig> load({AssetBundle? bundle}) async {
    if (_cached != null && bundle == null) return _cached!;
    final raw = await (bundle ?? rootBundle).loadString(assetPath);
    final parsed = parseJson(raw);
    if (bundle == null) _cached = parsed;
    return parsed;
  }

  static SubscriptionsCatalogConfig parseJson(String rawJson) {
    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    final list = (map['services'] as List)
        .map((e) => SubscriptionCatalogItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return SubscriptionsCatalogConfig(services: List.unmodifiable(list));
  }
}
