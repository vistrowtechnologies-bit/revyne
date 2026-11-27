import 'package:flutter/widgets.dart';

/// One choice in a kit control (mirrors the web `Option`). [hint] is optional
/// native-script text shown beside the label and searched as well.
class KitOption<T> {
  const KitOption(this.value, this.label, {this.icon, this.hint});
  final T value;
  final String label;
  final IconData? icon;
  final String? hint;
}
