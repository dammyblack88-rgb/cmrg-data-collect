const helpTopics = [
  {
    keywords: ['how does the platform work', 'how it works', 'workflow', 'getting started', 'start a study'],
    response:
      'A typical CMRG workflow is: create a research project, build or import a questionnaire, send it through review and publish an approved version, assign it to enumerators with interview targets, collect interviews online or offline, sync when connected, review submissions and media in the Situation Room, then export filtered data for analysis. Your workspace role controls which actions you can access.',
  },
  {
    keywords: ['features', 'what can cmrg do', 'what can i do', 'capabilities', 'platform overview'],
    response:
      'The platform brings together project and assignment management, questionnaire design and XLSForm import, offline field interviews, GPS and configured geofence checks, queued photo/audio media, submission and media review, field messaging, Situation Room monitoring, charts and filtered CSV/Excel/JSON/GeoJSON/XML or ZIP exports. Availability can depend on your role, project setup, app version and deployment configuration.',
  },
  {
    keywords: ['join as enumerator', 'join workspace', 'join', 'workspace access', 'invitation code', 'admin approval', 'sign up', 'create workspace'],
    response:
      'For an existing team, choose “Join as enumerator,” enter your workspace details and invitation code if your administrator supplied one. Without a code, submit an access request and wait for an administrator to approve it. Create a new workspace only if you are authorized to set one up; sign in with your organization-provided account for an existing private workspace.',
  },
  {
    keywords: ['enumerator', 'field worker', 'field team'],
    response:
      'An enumerator signs in to the assigned workspace, downloads assigned published questionnaires while connected, completes and saves interviews, captures approved GPS or media evidence, and syncs the upload queue when online. The enumerator should follow the study protocol and contact a supervisor if a submission needs attention.',
  },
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
    keywords: ['gps', 'location', 'geofence', 'accuracy', 'map', 'assigned area'],
    response:
      'Allow location permission and wait for a fresh, accurate GPS fix. When a questionnaire geofence or project boundary is configured and enforced, the server checks the submitted coordinates and can reject a submission outside it or with missing, stale or insufficiently accurate GPS. GPS is reported by the device and is not proof against spoofing, so supervisors should review the evidence.',
  },
  {
    keywords: ['photo', 'take a photo', 'photo offline', 'upload photo', 'image', 'picture', 'camera', 'media upload'],
    response:
      'For a photo question, grant camera or photo access and capture or select the requested image. Keep the interview saved; queued media can wait for connectivity and upload with the submission. Obtain the required consent, avoid collecting unrelated images, and check the upload queue if a file needs attention.',
  },
  {
    keywords: ['audio', 'transcript', 'transcribe', 'recording', 'redo'],
    response:
      'Audio questions use the controls shown in the mobile interview. The app supports AAC capture with pause/resume and saves encrypted recording chunks offline; queued media can retry upload when connectivity returns. Review uploaded clips in the Situation Room. The local transcription option is available only when the server model is installed and enabled. Follow the project protocol before recording.',
  },
  {
    keywords: ['restart recording', 'retry recording', 'redo recording'],
    response:
      'Pause/resume and upload retry are supported in the mobile workflow. I cannot confirm that every installed app build exposes a separate restart-recording control. If a clip is wrong or incomplete, preserve the saved interview and ask your supervisor which correction workflow to use rather than deleting the only copy.',
  },
  {
    keywords: ['export', 'csv', 'excel', 'xlsx', 'analysis', 'report', 'chart'],
    response:
      'Open the export centre to choose project, questionnaire, review status and date filters. Available formats include CSV, Excel, JSON, GeoJSON, XML and a ZIP with submission CSV plus attached media. Use Analysis Center for project summaries and charts; check the selected project and permissions before sharing exports.',
  },
  {
    keywords: ['guide', 'help', 'assistant', 'how to use', 'instructions'],
    response:
      'Use this assistant for quick explanations of the platform workflow. After signing in, open the “?” Field Guide in the app header for step-by-step field instructions. The landing page also has a “How it works” workflow section. This assistant uses a limited local help library, not generative AI or live account data.',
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
