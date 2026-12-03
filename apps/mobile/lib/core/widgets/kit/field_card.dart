import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/tokens.dart';
import '../ui.dart';
import 'kit_option.dart';

/// A value that is read-only until the pencil is pressed; then it edits in
/// place with Cancel (X) and Save (check). Save waits for [onSave]; while it
/// runs a spinner shows, and if it throws the edit stays open with the error
/// text. Nothing changes until it succeeds. Pass [options] for the select
/// variant (same locked-until-edit behaviour).
class FieldCard extends StatefulWidget {
  const FieldCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.placeholder = 'Not added yet',
    this.options,
    required this.onSave,
    this.maxLength = 200,
  });

  final IconData icon;
  final String label;
  final String value;
  final String placeholder;
  final List<KitOption<String>>? options;
  final Future<void> Function(String value) onSave;
  final int maxLength;

  @override
  State<FieldCard> createState() => _FieldCardState();
}

class _FieldCardState extends State<FieldCard> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.value);
  final FocusNode _focus = FocusNode();
  bool _editing = false;
  bool _busy = false;
  String? _error;
  late String _draft = widget.value;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _draft = widget.value;
      _ctrl.text = widget.value;
      _error = null;
      _editing = true;
    });
    if (widget.options == null) WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _cancel() {
    if (_busy) return;
    setState(() {
      _editing = false;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final next = widget.options == null ? _ctrl.text : _draft;
    if (next == widget.value) return _cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(next);
      if (!mounted) return;
      setState(() => _editing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _messageOf(Object e) {
    var m = e.toString();
    for (final p in const ['Exception: ', 'Bad state: ']) {
      if (m.startsWith(p)) m = m.substring(p.length);
    }
    return m.trim().isEmpty ? 'Could not save. Please try again.' : m;
  }

  String get _shown {
    final o = widget.options;
    if (o == null) return widget.value;
    for (final x in o) {
      if (x.value == widget.value) return x.label;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final empty = shown.isEmpty;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      borderColor: _editing ? AppColors.primary : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(widget.icon),
        const SizedBox(width: AppSpacing.gutter),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.label, style: const TextStyle(fontSize: AppFont.chip, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.6)),
            const SizedBox(height: 2),
            if (!_editing)
              empty
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: StatusPill(label: widget.placeholder, background: AppColors.warningSoft, foreground: AppColors.warningText),
                    )
                  : Text(shown, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w600, color: AppColors.ink))
            else if (widget.options != null)
              DropdownButtonFormField<String>(
                initialValue: widget.options!.any((o) => o.value == _draft) ? _draft : null,
                isExpanded: true,
                decoration: InputDecoration(labelText: null, semanticCounterText: widget.label),
                items: [for (final o in widget.options!) DropdownMenuItem(value: o.value, child: Text(o.label))],
                onChanged: _busy ? null : (v) => setState(() => _draft = v ?? _draft),
              )
            else
              TextField(
                controller: _ctrl,
                focusNode: _focus,
                enabled: !_busy,
                maxLength: widget.maxLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(hintText: widget.label, counterText: ''),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(liveRegion: true, child: Text(_error!, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.danger))),
              ),
          ]),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (!_editing)
          _IconBtn(icon: Icons.edit_outlined, label: 'Edit ${widget.label}', onTap: _start)
        else
          Row(mainAxisSize: MainAxisSize.min, children: [
            _IconBtn(icon: Icons.close, label: 'Cancel', onTap: _busy ? null : _cancel),
            _IconBtn(icon: Icons.check, label: 'Save', onTap: _busy ? null : _save, busy: _busy, color: AppColors.primary),
          ]),
      ]),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.label, required this.onTap, this.busy = false, this.color});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon, size: 22, color: onTap == null ? AppColors.outline : (color ?? AppColors.muted)),
      );
}
