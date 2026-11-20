import 'package:material_ui/material_ui.dart';

class FieldGuideDialog extends StatelessWidget {
  const FieldGuideDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const FieldGuideDialog(),
  );

  static const _steps = [
    (
      Icons.assignment_ind_outlined,
      '1. Confirm your assignment',
      'Sign in, check your project instructions, and open Get Blank Form / Updates while connected before fieldwork.',
    ),
    (
      Icons.gps_fixed,
      '2. Prepare location access',
      'Turn on device Location and grant CMRG precise location permission. Open Field map to request sharing; it can queue points offline. Background delivery depends on OS permissions, and app-killed tracking is not guaranteed.',
    ),
    (
      Icons.offline_pin_outlined,
      '3. Work offline',
      'Open a downloaded assigned questionnaire and save progress as a draft. Drafts and queued submissions are stored locally; keep the app installed and do not clear its data before syncing or exporting.',
    ),
    (
      Icons.mic_none,
      '4. Record evidence carefully',
      'Use the questionnaire audio controls to pause and resume. Keep each recording within the upload limit shown by the app; media remains queued if the network is unavailable.',
    ),
    (
      Icons.sync,
      '5. Reconnect and sync',
      'When online, open Send Finalized Form / Sync Queue and review any server validation messages. A queued item is not confirmed as accepted until a server receipt appears.',
    ),
    (
      Icons.archive_outlined,
      '6. Export a recovery copy',
      'Use Export ZIP/CSV to move queued records and referenced media by an approved secure transfer method. Confirm the export opens before deleting local records.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.help_outline),
          SizedBox(width: 10),
          Expanded(child: Text('CMRG field guide')),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.touch_app, size: 36, color: Color(0xFFF04E45)),
                    SizedBox(height: 8),
                    Text(
                      'Prepare · Collect · Verify · Sync',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (final (icon, title, detail) in _steps)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(icon, color: colors.primary),
                    title: Text(title),
                    subtitle: Text(detail),
                    isThreeLine: true,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close guide'),
        ),
      ],
    );
  }
}
