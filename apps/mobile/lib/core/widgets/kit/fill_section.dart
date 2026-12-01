import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../ui.dart';

/// Unit word in the counter pill.
enum FillUnit { filled, on }

/// Expandable card: icon tile, title, one-line description and an "x/y filled"
/// (or "x/y on") counter pill that turns green when complete.
class FillSection extends StatefulWidget {
  const FillSection({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    required this.done,
    required this.total,
    this.unit = FillUnit.filled,
    this.defaultOpen = false,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String? description;
  final int done;
  final int total;
  final FillUnit unit;
  final bool defaultOpen;
  final Widget child;

  @override
  State<FillSection> createState() => _FillSectionState();
}

class _FillSectionState extends State<FillSection> {
  late bool _open = widget.defaultOpen;

  bool get _complete => widget.total > 0 && widget.done >= widget.total;
  String get counter => '${widget.done}/${widget.total} ${widget.unit.name}';

  @override
  Widget build(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.panel);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _open,
          label: '${widget.title}, $counter',
          excludeSemantics: true,
          onTap: () => setState(() => _open = !_open),
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.rowHeight),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.gutter),
                child: Row(children: [
                  IconTile(widget.icon),
                  const SizedBox(width: AppSpacing.gutter),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      if (widget.description != null)
                        Text(widget.description!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
                    ]),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  StatusPill(
                    label: counter,
                    background: _complete ? AppColors.successSoft : AppColors.violet50,
                    foreground: _complete ? AppColors.success : AppColors.violet700,
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: AppMotion.of(context, AppMotion.fast),
                    curve: AppMotion.easing,
                    child: const Icon(Icons.expand_more, size: 22, color: AppColors.muted),
                  ),
                ]),
              ),
            ),
          ),
        ),
        ClipRect(
          child: AnimatedSize(
            duration: d,
            curve: AppMotion.easing,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.gutter), child: widget.child)
                : const SizedBox(width: double.infinity),
          ),
        ),
      ]),
    );
  }
}
