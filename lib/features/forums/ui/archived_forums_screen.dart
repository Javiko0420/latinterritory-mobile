import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latinterritory/core/i18n/locale_provider.dart';
import 'package:latinterritory/core/i18n/tr.dart';
import 'package:latinterritory/core/routing/route_names.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/core/theme/lt_tokens.dart';
import 'package:latinterritory/core/theme/lt_typography.dart';
import 'package:latinterritory/features/forums/data/models/forum_models.dart';
import 'package:latinterritory/features/forums/providers/forum_providers.dart';
import 'package:latinterritory/features/forums/utils/closing_day.dart';
import 'package:latinterritory/shared/widgets/lt_pressable.dart';

/// Closed daily forums, grouped by the day they closed. Read-only.
class ArchivedForumsScreen extends ConsumerWidget {
  const ArchivedForumsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.lt;
    final async = ref.watch(archivedForumsProvider);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: c.gold,
          onRefresh: () => ref.refresh(archivedForumsProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(LTSpace.screenH, LTSpace.x4, LTSpace.screenH, LTSpace.x5),
            children: [
              Row(
                children: [
                  LtPressable(
                    onTap: () => context.pop(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(LTRadius.md), border: Border.all(color: c.line)),
                      child: Icon(Icons.chevron_left, color: c.ink, size: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr(ref, 'forums.archive.title'), style: LTType.display(c.ink, size: 26))),
                ],
              ),
              const SizedBox(height: 10),
              Text(tr(ref, 'forums.archive.subtitle'), style: LTType.body(c.ink2)),
              const SizedBox(height: LTSpace.x5),
              ...async.when(
                loading: () => [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: c.gold)),
                  ),
                ],
                error: (_, _) => [
                  _Message(
                    icon: Icons.error_outline,
                    text: tr(ref, 'forums.archive.error'),
                    onRetry: () => ref.invalidate(archivedForumsProvider),
                  ),
                ],
                data: (forums) => forums.isEmpty
                    ? [_Message(icon: Icons.inventory_2_outlined, text: tr(ref, 'forums.archive.empty'))]
                    : [
                        for (final group in groupByClosingDay(forums, now: DateTime.now())) ...[
                          Text(_dayLabel(ref, group), style: LTType.card(c.ink2, size: 15)),
                          const SizedBox(height: 10),
                          for (final forum in group.forums) ...[
                            _ArchivedForumCard(forum: forum),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 10),
                        ],
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _dayLabel(WidgetRef ref, ClosingDay group) => switch (group.daysAgo) {
        0 => tr(ref, 'forums.archive.today'),
        1 => tr(ref, 'forums.archive.yesterday'),
        _ => toBeginningOfSentenceCase(
            DateFormat('EEEE d MMM', ref.watch(localeProvider).languageCode).format(group.day),
          ),
      };
}

class _ArchivedForumCard extends ConsumerWidget {
  const _ArchivedForumCard({required this.forum});

  final Forum forum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.lt;
    return LtPressable(
      onTap: () => context.pushNamed(RouteNames.forumDetail, pathParameters: {'id': forum.id}, extra: forum),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(LTRadius.lg),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(forum.name, style: LTType.card(c.ink, size: 16.5))),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: c.card2, borderRadius: BorderRadius.circular(LTRadius.pill)),
                  child: Text(tr(ref, 'forums.archive.badge'), style: LTType.caption(c.ink2, size: 11.5, weight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(forum.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: LTType.caption(c.ink2, size: 13)),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.chat_bubble_outline, size: 14, color: c.ink3),
                const SizedBox(width: 5),
                Text('${forum.postsCount} ${tr(ref, 'forums.posts')}', style: LTType.caption(c.ink3, size: 12)),
                const Spacer(),
                Icon(Icons.chevron_right, size: 20, color: c.ink3),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends ConsumerWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.lt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 40, color: c.ink3),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: LTType.body(c.ink2)),
          if (onRetry != null) TextButton(onPressed: onRetry, child: Text(tr(ref, 'common.retry'))),
        ],
      ),
    );
  }
}
