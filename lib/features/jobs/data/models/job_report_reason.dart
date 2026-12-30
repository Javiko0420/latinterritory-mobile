/// Reasons accepted by `POST /api/jobs/[id]/report`.
enum JobReportReason {
  spam('SPAM'),
  harassment('HARASSMENT'),
  hateSpeech('HATE_SPEECH'),
  inappropriateContent('INAPPROPRIATE_CONTENT'),
  misinformation('MISINFORMATION'),
  other('OTHER');

  const JobReportReason(this.apiValue);

  final String apiValue;

  String get labelKey => 'report.reason.$apiValue';
}
