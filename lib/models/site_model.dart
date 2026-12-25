import 'package:flutter/material.dart';

class SiteInfo {
  final String name;
  final String domain;
  final IconData icon;
  final bool isInternational;

  const SiteInfo({
    required this.name,
    required this.domain,
    required this.icon,
    this.isInternational = false,
  });
}

enum SiteStatus { idle, testing, success, warning, failed }

class SiteResult {
  final SiteInfo site;
  final double latencyMs;
  final SiteStatus status;

  SiteResult({
    required this.site,
    required this.latencyMs,
    required this.status,
  });
}
