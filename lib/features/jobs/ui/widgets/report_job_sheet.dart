import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latinterritory/core/i18n/tr.dart';
import 'package:latinterritory/core/theme/lt_colors.dart';
import 'package:latinterritory/core/theme/lt_tokens.dart';
import 'package:latinterritory/core/theme/lt_typography.dart';
import 'package:latinterritory/features/jobs/data/models/job_report_reason.dart';
import 'package:latinterritory/features/jobs/providers/job_providers.dart';

/// Statuses of the report endpoint that have their own message.
const _explainedStatuses = {401, 403, 404, 409, 429};

/// Shows the report form. Returns `true` once the report is stored.
Future<bool> showReportJobSheet(BuildContext context, String jobId) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.lt.card,
    builder: (_) => _ReportJobSheet(jobId: jobId),
  );
  return sent ?? false;
}

class _ReportJobSheet extends ConsumerStatefulWidget {
  const _ReportJobSheet({required this.jobId});

  final String jobId;

  @override
  ConsumerState<_ReportJobSheet> createState() => _ReportJobSheetState();
}

class _ReportJobSheetState extends ConsumerState<_ReportJobSheet> {
  final _details = TextEditingController();
  JobReportReason? _reason;
  bool _submitting = false;
  String? _errorKey;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null || _submitting) return;

    setState(() {
      _submitting = true;
      _errorKey = null;
    });
    try {
      await ref.read(jobRepositoryProvider).reportJob(widget.jobId, reason: reason, details: _details.text);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (!mounted) return;
      final status = e.response?.statusCode;
      setState(() {
        _submitting = false;
        _errorKey = _explainedStatuses.contains(status) ? 'report.error.$status' : 'report.error.generic';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.lt;
    final errorKey = _errorKey;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        LTSpace.screenH,
        0,
        LTSpace.screenH,
        LTSpace.x5 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(ref, 'report.job.title'), style: LTType.title(c.ink)),
          const SizedBox(height: 6),
          Text(tr(ref, 'report.job.description'), style: LTType.caption(c.ink2, size: 13)),
          const SizedBox(height: LTSpace.x4),
          Text(tr(ref, 'report.question'), style: LTType.body(c.ink, weight: FontWeight.w700)),
          RadioGroup<JobReportReason>(
            groupValue: _reason,
            onChanged: (value) {
              if (!_submitting) setState(() => _reason = value);
            },
            child: Column(
              children: [
                for (final reason in JobReportReason.values)
                  RadioListTile<JobReportReason>(
                    value: reason,
                    activeColor: c.gold,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    title: Text(tr(ref, reason.labelKey), style: LTType.body(c.ink, size: 14.5)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _details,
            enabled: !_submitting,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            style: LTType.body(c.ink, size: 14.5),
            decoration: InputDecoration(labelText: tr(ref, 'report.details')),
          ),
          if (errorKey != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(tr(ref, errorKey), style: LTType.body(c.coral, size: 14, weight: FontWeight.w600)),
            ),
          ],
          const SizedBox(height: LTSpace.x4),
          FilledButton(
            onPressed: _reason == null || _submitting ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: c.gold,
              foregroundColor: LTBrand.onGold,
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(tr(ref, _submitting ? 'report.submitting' : 'report.submit')),
          ),
        ],
      ),
    );
  }
}
