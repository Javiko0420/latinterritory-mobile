import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latinterritory/core/i18n/tr.dart';
import 'package:latinterritory/core/routing/route_names.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/core/theme/lt_typography.dart';
import 'package:latinterritory/features/auth/providers/auth_provider.dart';
import 'package:latinterritory/features/jobs/data/models/job_models.dart';
import 'package:latinterritory/features/jobs/ui/widgets/report_job_sheet.dart';
import 'package:latinterritory/shared/extensions/context_extensions.dart';

/// Opens the report form for [job]. Hidden for its owner; guests are asked to
/// sign in, because the backend stores one report per user.
class ReportJobButton extends ConsumerWidget {
  const ReportJobButton({super.key, required this.job});

  final JobDetail job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.lt;
    final user = ref.watch(authStateProvider).value?.user;
    if (user != null && user.id == job.userId) return const SizedBox.shrink();

    return Center(
      child: TextButton.icon(
        onPressed: () => user == null ? _askToSignIn(context, ref) : _report(context, ref),
        style: TextButton.styleFrom(foregroundColor: c.ink2),
        icon: const Icon(Icons.flag_outlined, size: 17),
        label: Text(tr(ref, 'report.job.button'), style: LTType.caption(c.ink2, size: 13, weight: FontWeight.w600)),
      ),
    );
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final sent = await showReportJobSheet(context, job.id);
    if (sent && context.mounted) context.showSnackBar(trRead(ref, 'report.job.sent'));
  }

  Future<void> _askToSignIn(BuildContext context, WidgetRef ref) async {
    final signIn = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trRead(ref, 'report.job.signin_title')),
        content: Text(trRead(ref, 'report.job.signin_description')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(trRead(ref, 'common.cancel'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(trRead(ref, 'report.job.signin_confirm'))),
        ],
      ),
    );
    if (signIn == true && context.mounted) context.pushNamed(RouteNames.login);
  }
}
