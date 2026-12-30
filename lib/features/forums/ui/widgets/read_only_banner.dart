import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latinterritory/core/i18n/tr.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/core/theme/lt_tokens.dart';
import 'package:latinterritory/core/theme/lt_typography.dart';

/// Replaces the composer in archived forums.
class ReadOnlyBanner extends ConsumerWidget {
  const ReadOnlyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.lt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: LTSpace.screenH, vertical: 14),
      decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.line))),
      child: Row(
        children: [
          Icon(Icons.inventory_2_outlined, size: 18, color: c.ink2),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(ref, 'forums.read_only'), style: LTType.caption(c.ink2, size: 13))),
        ],
      ),
    );
  }
}
