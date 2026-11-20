import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'data/cmrg_api.dart';
import 'data/identity_capture_outbox.dart';
import 'data/identity_capture_sync_service.dart';
import 'data/models.dart';

class IdentityVerificationScreen extends StatefulWidget {
  const IdentityVerificationScreen({
    super.key,
    required this.api,
    required this.user,
    required this.assignment,
    required this.outbox,
  });

  final CmrgApi api;
  final UserProfile user;
  final Assignment assignment;
  final IdentityCaptureOutboxStore outbox;

  @override
  State<IdentityVerificationScreen> createState() =>
      _IdentityVerificationScreenState();
}

class _IdentityVerificationScreenState extends State<IdentityVerificationScreen>
    with WidgetsBindingObserver {
  static const _challenges = <String, String>{
    'blink': 'Blink once, then look back at the camera.',
    'turn_head': 'Turn your head slightly to one side.',
    'hold_still': 'Hold a neutral expression and look at the camera.',
  };
  static final _random = Random.secure();

  final _picker = ImagePicker();
  String _challenge = 'hold_still';
  bool _consent = false;
  bool _capturing = false;
  bool _syncing = false;
  DateTime? _consentedAt;
  String? _error;
  String? _notice;
  List<QueuedIdentityCapture> _queued = const [];
  List<IdentityVerification> _records = const [];
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  IdentityCaptureSyncService get _syncService =>
      IdentityCaptureSyncService(store: widget.outbox, api: widget.api);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chooseChallenge();
    unawaited(_refresh());
    unawaited(_synchronize());
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      (results) {
        if (results.any((result) => result != ConnectivityResult.none)) {
          unawaited(_synchronize());
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (mounted) {
          setState(() => _error = 'Network monitoring failed: $error');
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_synchronize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_connectivitySubscription?.cancel());
    super.dispose();
  }

  void _chooseChallenge() {
    final keys = _challenges.keys.toList(growable: false);
    _challenge = keys[_random.nextInt(keys.length)];
  }

  Future<void> _refresh() async {
    try {
      final queued = await widget.outbox.pendingForUser(widget.user.id);
      if (mounted) {
        setState(
          () => _queued = queued
              .where((capture) => capture.assignmentId == widget.assignment.id)
              .toList(growable: false),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not load the secure capture queue: $error',
        );
      }
    }
    try {
      final records = await widget.api.identityVerifications();
      if (mounted) {
        setState(
          () => _records = records
              .where((record) => record.assignmentId == widget.assignment.id)
              .toList(growable: false),
        );
      }
    } catch (error) {
      if (mounted && _queued.isEmpty) {
        setState(
          () => _error = 'Review history is unavailable while offline. $error',
        );
      }
    }
  }

  Future<Position> _capturePosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Turn on device location to capture GPS metadata.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is needed to capture GPS metadata.',
      );
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  String _mimeType(XFile image) {
    final reported = image.mimeType?.toLowerCase();
    const supported = {'image/jpeg', 'image/png', 'image/webp'};
    if (reported != null) {
      if (supported.contains(reported)) return reported;
      throw StateError(
        'The camera returned an unsupported image format ($reported).',
      );
    }
    final extension = image.name.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => throw StateError(
        'The captured selfie is not a supported image format.',
      ),
    };
  }

  Future<void> _captureAndQueue() async {
    if (!_consent || _consentedAt == null || _capturing) return;
    setState(() {
      _capturing = true;
      _error = null;
      _notice = null;
    });
    try {
      final position = await _capturePosition();
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      final captureKey = List<int>.generate(
        16,
        (_) => _random.nextInt(256),
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
      final now = DateTime.now().toUtc();
      final contentType = _mimeType(photo);
      final capture = QueuedIdentityCapture(
        userId: widget.user.id,
        captureKey: captureKey,
        assignmentId: widget.assignment.id,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        capturedAt: now,
        gpsCapturedAt: position.timestamp.toUtc(),
        challenge: _challenge,
        consentedAt: _consentedAt!,
        fileName:
            'selfie_$captureKey.${contentType == 'image/png' ? 'png' : 'jpg'}',
        contentType: contentType,
        bytes: bytes,
        sha256: sha256.convert(bytes).toString(),
        createdAt: now,
        attemptCount: 0,
      );
      await widget.outbox.enqueue(capture);
      if (!mounted) return;
      setState(() {
        _notice =
            'Capture saved securely and queued for upload. It is not verified.';
        _consentedAt = null;
        _consent = false;
        _chooseChallenge();
      });
      await _refresh();
      await _synchronize();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _synchronize() async {
    if (_syncing || !mounted) return;
    setState(() {
      _syncing = true;
      _error = null;
    });
    try {
      final result = await _syncService.synchronize(widget.user.id);
      if (!mounted) return;
      setState(() {
        _notice = result.submittedCount > 0
            ? '${result.submittedCount} capture(s) submitted for human review. They are not verified.'
            : null;
        if (result.failures.isNotEmpty) {
          _error = 'Upload is queued for retry: ${result.failures.first}';
        }
      });
      await _refresh();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Capture synchronization failed: $error');
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _cancel(IdentityVerification record) async {
    try {
      await widget.api.cancelIdentityVerification(record.id);
      if (mounted) {
        setState(() => _notice = 'Capture cancelled; it is not verified.');
      }
      await _refresh();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not cancel this capture: $error');
      }
    }
  }

  String _statusLabel(IdentityVerification record) {
    return switch (record.status) {
      'pending_review' when record.submittedAt == null =>
        'Not submitted · unverified',
      'pending_review' => 'Awaiting human review · unverified',
      'verified' => 'Supervisor marked verified',
      'failed' => 'Supervisor marked failed',
      'cancelled' => 'Cancelled',
      'expired' => 'Expired',
      _ => 'Unverified',
    };
  }

  @override
  Widget build(BuildContext context) {
    final challengeText = _challenges[_challenge]!;
    return Scaffold(
      appBar: AppBar(title: const Text('Selfie identity review')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Human review only. The selfie and visible prompt do not prove liveness or a face match. No automated face matching or embeddings are used, and this capture stays unverified until reviewed by a supervisor.',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${widget.assignment.projectName} · ${widget.assignment.formTitle}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Visible capture prompt',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          challengeText,
                          key: const Key('identity-capture-challenge'),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'This prompt is recorded for a person to review; the app does not detect or verify the action.',
                        ),
                        CheckboxListTile(
                          key: const Key('identity-capture-consent'),
                          contentPadding: EdgeInsets.zero,
                          value: _consent,
                          title: const Text(
                            'I consent to capture and submit this selfie and GPS/time metadata for supervisor review.',
                          ),
                          onChanged: _capturing
                              ? null
                              : (value) => setState(() {
                                  _consent = value ?? false;
                                  _consentedAt = _consent
                                      ? DateTime.now().toUtc()
                                      : null;
                                }),
                        ),
                        FilledButton.icon(
                          key: const Key('capture-identity-selfie'),
                          onPressed: !_consent || _capturing
                              ? null
                              : _captureAndQueue,
                          icon: _capturing
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.camera_alt_outlined),
                          label: Text(
                            _capturing
                                ? 'Capturing…'
                                : 'Capture frontal selfie',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _IdentityMessage(message: _error!, isError: true),
                ],
                if (_notice != null) ...[
                  const SizedBox(height: 12),
                  _IdentityMessage(message: _notice!, isError: false),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Upload queue',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('retry-identity-uploads'),
                      onPressed: _syncing ? null : _synchronize,
                      icon: _syncing
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
                if (_queued.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No identity captures are waiting to upload.'),
                  )
                else
                  ..._queued.map(
                    (capture) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.cloud_upload_outlined),
                        title: const Text('Queued · unverified'),
                        subtitle: Text(
                          'Assignment ${capture.assignmentId} · captured ${capture.capturedAt.toLocal()}'
                          ' · GPS ${capture.latitude.toStringAsFixed(5)}, ${capture.longitude.toStringAsFixed(5)}'
                          ' (±${capture.accuracy.toStringAsFixed(0)} m) · ${capture.attemptCount} attempt(s)'
                          '${capture.lastError == null ? '' : '\n${capture.lastError}'}',
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  'Capture history',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (_records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No server-side identity captures are available yet.',
                    ),
                  )
                else
                  ..._records.map(
                    (record) => Card(
                      child: ListTile(
                        leading: Icon(
                          record.status == 'verified'
                              ? Icons.fact_check_outlined
                              : Icons.hourglass_bottom,
                        ),
                        title: Text(_statusLabel(record)),
                        subtitle: Text(
                          'Captured ${record.capturedAt.toLocal()} · GPS ${record.latitude.toStringAsFixed(5)}, ${record.longitude.toStringAsFixed(5)}'
                          ' (±${record.accuracy.toStringAsFixed(0)} m) · prompt: ${record.challenge.replaceAll('_', ' ')}'
                          '${record.reviewNote.isEmpty ? '' : '\n${record.reviewNote}'}',
                        ),
                        trailing:
                            record.status == 'pending_review' &&
                                record.submittedAt != null
                            ? TextButton(
                                onPressed: () => _cancel(record),
                                child: const Text('Cancel'),
                              )
                            : null,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                const Text(
                  'The image is kept in the encrypted native upload queue until the server confirms submission. Flutter Web keeps queued captures only for this open session. This workflow does not provide biometric identity proof.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityMessage extends StatelessWidget {
  const _IdentityMessage({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? Theme.of(context).colorScheme.errorContainer
        : Theme.of(context).colorScheme.secondaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message),
    );
  }
}
