import 'package:flutter/material.dart';

class SiteInfo {
  final String name;
  final String domain;
  final IconData icon;
  final bool isInternational;
  final bool isCustom;

  const SiteInfo({
    required this.name,
    required this.domain,
    required this.icon,
    this.isInternational = false,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'domain': domain,
    'isInternational': isInternational,
  };

  factory SiteInfo.fromJson(Map<String, dynamic> json) => SiteInfo(
    name: json['name']?.toString() ?? json['domain']?.toString() ?? '',
    domain: json['domain']?.toString() ?? '',
    icon: Icons.public_rounded,
    isInternational: json['isInternational'] == true,
    isCustom: true,
  );
}

enum SiteStatus { idle, testing, success, warning, failed, restricted }

class SiteResult {
  final SiteInfo site;
  final double latencyMs;
  final SiteStatus status;
  final int? statusCode;
  final String? detail;

  const SiteResult({
    required this.site,
    required this.latencyMs,
    required this.status,
    this.statusCode,
    this.detail,
  });

  factory SiteResult.testing(SiteInfo site) =>
      SiteResult(site: site, latencyMs: -1, status: SiteStatus.testing);

  Map<String, dynamic> toJson() => {
    'domain': site.domain,
    'name': site.name,
    'latencyMs': latencyMs,
    'status': status.name,
    'statusCode': statusCode,
    'detail': detail,
  };
}
