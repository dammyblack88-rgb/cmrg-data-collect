const helpTopics = [
  {
    keywords: ['questionnaire', 'survey', 'form', 'xlsform', 'skip logic', 'translation'],
    response:
      'Open Questionnaire Studio to create a form or import an XLSForm. Add questions, required rules, relevance and constraints, then preview it. New or imported questionnaires stay drafts until an independent reviewer approves them and a manager publishes them.',
  },
  {
    keywords: ['project', 'assignment', 'assign', 'enumerator', 'target'],
    response:
      'Open Projects, select the research project, and use its assignment controls to choose a published questionnaire, an enumerator and an interview target. Enumerators can only collect questionnaires assigned to them.',
  },
  {
    keywords: ['offline', 'no internet', 'sync', 'queue', 'network'],
    response:
      'Sign in once while connected and unlock the account’s offline data. Download the questionnaires before travel. Drafts and finalized interviews are saved on this device; queued interviews sync when connectivity returns. If an interview needs attention, keep it and follow the correction shown in the Upload queue.',
  },
  {
    keywords: ['gps', 'location', 'geofence', 'accuracy', 'map'],
    response:
      'Capture GPS from the interview screen and allow the device to obtain a fresh fix. Review the reported accuracy and project geofence in the Situation Room. A client-reported GPS value is evidence to review, not proof of device authenticity.',
  },
  {
    keywords: ['audio', 'transcript', 'transcribe', 'recording', 'redo'],
    response:
      'Open a submission’s media review to play its audio and request a local transcription when the model is available. Low-confidence or silent results are marked for review. A supervisor can use the linked submission reference when requesting a redo.',
  },
  {
    keywords: ['export', 'csv', 'excel', 'xlsx', 'analysis', 'report', 'chart'],
    response:
      'Open Submission Review for CSV or Excel exports, then use Analysis Center for project summaries and charts. Exports follow the filters and project scope shown in the review workspace; check the selected project before sharing a file.',
  },
  {
    keywords: ['message', 'messenger', 'dispatch', 'chat', 'broadcast'],
    response:
      'Open Field Messenger to contact project colleagues or read project dispatches. Messages queued on a device can be sent when it reconnects. Avoid putting respondent names, phone numbers or other unnecessary sensitive data in chat.',
  },
  {
    keywords: ['privacy', 'respondent', 'consent', 'personal data'],
    response:
      'Explain the study and obtain the required consent before collecting answers or media. Collect only what the approved questionnaire needs, limit access to authorized project staff, and follow your organization’s retention and sharing rules.',
  },
];

export function answerHelpQuestion(question) {
  const normalized = String(question || '').toLocaleLowerCase().trim();
  if (!normalized) return 'Type a question about CMRG Data Collect to get started.';
  const words = new Set(normalized.split(/[^a-z0-9]+/));

  const match = helpTopics
    .map((topic) => ({
      topic,
      score: topic.keywords.reduce(
        (score, keyword) =>
          score + ((keyword.includes(' ') ? normalized.includes(keyword) : words.has(keyword)) ? keyword.length : 0),
        0,
      ),
    }))
    .sort((left, right) => right.score - left.score)[0];

  return match?.score
    ? match.topic.response
    : 'I can help with questionnaires, projects and assignments, offline collection, GPS and quality checks, audio review, exports, messaging and privacy. Try asking about one of those topics. This help library is limited and does not replace your project’s approved procedures.';
}
