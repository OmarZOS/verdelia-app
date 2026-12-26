import 'package:flutter/widgets.dart';

/// Editable state for one package row.
///
/// Owns four [TextEditingController]s (length/width/height/weight) plus
/// two mutable unit selectors. Construct from the wire with
/// [PackageInput.fromWire], serialize back with [toWire].
///
/// The controllers are the source of truth for the dimension/weight
/// text; `unit` and `weightUnit` are plain fields because they don't
/// need a controller (the dropdown drives them directly).
class PackageInput {
  final TextEditingController length;
  final TextEditingController width;
  final TextEditingController height;
  final TextEditingController weight;

  String unit;
  String weightUnit;

  bool _disposed = false;

  PackageInput({
    String length = '',
    String width = '',
    String height = '',
    String weight = '',
    this.unit = 'm',
    this.weightUnit = 'kg',
  })  : length = TextEditingController(text: length),
        width = TextEditingController(text: width),
        height = TextEditingController(text: height),
        weight = TextEditingController(text: weight);

  /// Parse a wire string of the form `"LxWxH<unit>[:<weight><wunit>]"`.
  ///
  /// Examples the parser accepts:
  ///   * `"10x20x30cm:5kg"` → L=10, W=20, H=30, unit=cm, weight=5, wunit=kg
  ///   * `"10x20x30:500g"`  → unit defaults to m, wunit=g
  ///   * `"10x20"`          → unrecognized dims; the raw string is kept
  ///                          in [length] so nothing is silently lost.
  ///   * `""`               → empty package.
  ///
  /// If the dims part doesn't match `LxWxH`, the whole segment is
  /// preserved in [length] rather than dropped. A future save will
  /// round-trip it verbatim via [toWire], so malformed legacy data
  /// survives an edit session.
  factory PackageInput.fromWire(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return PackageInput();

    final colonIndex = trimmed.indexOf(':');
    final dimsPart =
        colonIndex >= 0 ? trimmed.substring(0, colonIndex).trim() : trimmed;
    final weightPart =
        colonIndex >= 0 ? trimmed.substring(colonIndex + 1).trim() : '';

    var lengthText = '';
    var widthText = '';
    var heightText = '';
    var unit = 'm';

    final dimMatch = RegExp(
      r'^(\d+(?:\.\d+)?)\s*[xX]\s*(\d+(?:\.\d+)?)\s*[xX]\s*(\d+(?:\.\d+)?)\s*([a-zA-Z]*)$',
    ).firstMatch(dimsPart);

    if (dimMatch != null) {
      lengthText = dimMatch.group(1)!;
      widthText = dimMatch.group(2)!;
      heightText = dimMatch.group(3)!;
      final parsedUnit = dimMatch.group(4)?.toLowerCase() ?? '';
      if (parsedUnit == 'cm') unit = 'cm';
    } else if (dimsPart.isNotEmpty) {
      // Unrecognized shape. Preserve it as length so toWire() emits it
      // unchanged on the next save instead of silently dropping it.
      lengthText = dimsPart;
    }

    var weightText = '';
    var weightUnit = 'kg';
    if (weightPart.isNotEmpty) {
      final wMatch = RegExp(
        r'^(\d+(?:\.\d+)?)\s*(kg|g)?$',
        caseSensitive: false,
      ).firstMatch(weightPart);
      if (wMatch != null) {
        weightText = wMatch.group(1)!;
        final parsedUnit = wMatch.group(2)?.toLowerCase() ?? '';
        if (parsedUnit == 'g') weightUnit = 'g';
      } else {
        // Weight part present but unparseable. Preserve it the same
        // way: keep the raw text so it round-trips.
        weightText = weightPart;
      }
    }

    return PackageInput(
      length: lengthText,
      width: widthText,
      height: heightText,
      weight: weightText,
      unit: unit,
      weightUnit: weightUnit,
    );
  }

  /// Snapshot of the current values, safe to read at any time.
  ///
  /// Use this to compare two package rows or to render an immutable
  /// copy outside the widget tree. Note: reading `.text` after
  /// [dispose] throws, so this is only valid while the owning widget
  /// is alive.
  PackageValue get value => PackageValue(
        length: length.text,
        width: width.text,
        height: height.text,
        weight: weight.text,
        unit: unit,
        weightUnit: weightUnit,
      );

  /// Serialize back to the wire format.
  ///
  /// Emits only the parts that are present — a package with length
  /// only produces `"10m"`, not `"10xxm"`. Empty packages produce an
  /// empty string, which callers already skip (`_buildFields` filters
  /// with `where((s) => s.isNotEmpty)`).
  ///
  /// Weight is appended as `:<weight><unit>` only when both the number
  /// and the dims part are meaningful; a weight with no dims produces
  /// just `":5kg"` — malformed by the wire contract but better than
  /// silently dropping the weight. Callers that need dims will
  /// validate before submit.
  String toWire() {
    final l = _read(length);
    final w = _read(width);
    final h = _read(height);
    final weightText = _read(weight);

    final hasDims = l.isNotEmpty || w.isNotEmpty || h.isNotEmpty;
    final hasWeight = weightText.isNotEmpty;

    if (!hasDims && !hasWeight) return '';

    final dims = hasDims ? '${l}x${w}x${h}$unit' : '';

    if (!hasWeight) return dims;
    return '$dims:$weightText$weightUnit';
  }

  /// Idempotent disposal. Safe to call more than once (unlike the raw
  /// controllers, which assert on double-dispose).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    length.dispose();
    width.dispose();
    height.dispose();
    weight.dispose();
  }

  String _read(TextEditingController c) => _disposed ? '' : c.text.trim();
}

/// Immutable snapshot of a [PackageInput]'s current values.
///
/// Returned by [PackageInput.value]. Useful for comparison, optimistic
/// UI, and unit tests that don't want to touch Flutter controllers.
@immutable
class PackageValue {
  final String length;
  final String width;
  final String height;
  final String weight;
  final String unit;
  final String weightUnit;

  const PackageValue({
    required this.length,
    required this.width,
    required this.height,
    required this.weight,
    required this.unit,
    required this.weightUnit,
  });

  /// Weight normalized to kg, or null when unparseable.
  double? get weightKg {
    final w = double.tryParse(weight.trim());
    if (w == null) return null;
    return weightUnit == 'g' ? w / 1000 : w;
  }

  @override
  bool operator ==(Object other) =>
      other is PackageValue &&
      other.length == length &&
      other.width == width &&
      other.height == height &&
      other.weight == weight &&
      other.unit == unit &&
      other.weightUnit == weightUnit;

  @override
  int get hashCode =>
      Object.hash(length, width, height, weight, unit, weightUnit);

  @override
  String toString() => 'PackageValue($length x $width x $height $unit, '
      '$weight $weightUnit)';
}
