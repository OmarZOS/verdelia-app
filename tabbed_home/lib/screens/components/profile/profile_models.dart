import 'package:flutter/material.dart';

/// Which profile the screen is rendering.
enum ProfileMode { owner, visitor }

class Breakpoint {
  static const double medium = 720;
  static const double expanded = 1080;
}

class Rhythm {
  static const double sectionGap = 20;
  static const double cardRadius = 16;
}

/// A single labelled field shown in a section.
class Entry {
  final IconData icon;
  final String label;
  final String? value;
  final bool copyable;
  final String? copyLabel;

  const Entry({
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
    this.copyLabel,
  });

  bool get hasValue => (value ?? '').isNotEmpty;
}
