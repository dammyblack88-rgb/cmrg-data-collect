import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';

import 'package:material_ui/material_ui.dart';

import 'data/cmrg_api.dart';
import 'data/audio_capture.dart';
import 'data/interview_draft_store.dart';
import 'data/interview_timing.dart';
import 'data/identity_capture_outbox.dart';
import 'data/location_tracking.dart';
import 'core/theme/app_theme_mode_store.dart';
import 'core/theme/cmrg_theme.dart';
import 'core/widgets/cmrg_brand_logo.dart';
import 'core/widgets/field_guide_dialog.dart';
import 'data/models.dart';
import 'data/offline_field_export.dart';
import 'data/offline_media_outbox.dart';
import 'data/offline_collection_store.dart';
import 'data/offline_session_store.dart';
import 'data/project_access_code.dart';
import 'data/picked_media_cleanup.dart';
import 'data/submission_outbox.dart';
import 'data/submission_sync_service.dart';
import 'data/submitted_interview_archive.dart';
import 'data/xlsform_expression.dart';
import 'map/field_map_screen.dart';
import 'identity_verification_screen.dart';
import 'features/splash/splash_screen.dart';

import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

class CmrgDataCollectApp extends StatefulWidget {
  const CmrgDataCollectApp({
    super.key,
    required this.api,
    this.draftStore,
    this.offlineCollectionStore,
    this.submissionOutbox,
    this.submittedInterviewArchive,
    this.mediaOutbox,
    this.identityCaptureOutbox,
    this.locationHistoryStore,
    this.ensureOfflineKey,
    this.readOfflineKey,
    this.offlineSessionStore,
    this.themeModeStore,
  });

  final CmrgApi api;
  final InterviewDraftStore? draftStore;
  final OfflineCollectionStore? offlineCollectionStore;
  final SubmissionOutboxStore? submissionOutbox;
  final SubmittedInterviewArchiveStore? submittedInterviewArchive;
  final OfflineMediaOutboxStore? mediaOutbox;
  final IdentityCaptureOutboxStore? identityCaptureOutbox;
  final LocationHistoryStore? locationHistoryStore;
  final Future<String> Function(int userId)? ensureOfflineKey;
  final Future<String?> Function(int userId)? readOfflineKey;
  final OfflineSessionStore? offlineSessionStore;
  final AppThemeModeStore? themeModeStore;

  @override
  State<CmrgDataCollectApp> createState() => _CmrgDataCollectAppState();
}

class _CmrgDataCollectAppState extends State<CmrgDataCollectApp> {
  UserProfile? _user;
  String? _restoreError;
  String? _themeError;
  bool _loading = true;
  bool _splashComplete = false;
  late final AppThemeModeStore _themeModeStore;
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _themeModeStore = widget.themeModeStore ?? MemoryAppThemeModeStore();
    _restoreSession();
    _restoreThemeMode();
  }

  Future<void> _restoreThemeMode() async {
    try {
      final savedMode = await _themeModeStore.read();
      if (mounted && savedMode != null) {
        setState(() => _themeMode = savedMode);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _themeError = 'Appearance preference could not be loaded: $error';
      });
    }
  }

  Future<void> _toggleThemeMode() async {
    final mode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    setState(() => _themeMode = mode);
    try {
      await _themeModeStore.write(mode);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _themeError =
            'Appearance changed for this session, but could not be saved: $error';
      });
    }
  }

  Future<void> _restoreSession() async {
    UserProfile? user;
    String? notice;
    try {
      user = await widget.api.restoreSession();
      if (user != null && widget.offlineSessionStore != null) {
        try {
          await widget.offlineSessionStore!.cache(user);
        } catch (error) {
          notice =
              'Signed in, but the encrypted offline session could not be saved: $error';
        }
      }
    } catch (error) {
      if (error is ApiException && error.isConnectivityFailure) {
        try {
          user = await widget.offlineSessionStore?.readLast();
          notice = user == null
              ? 'The CMRG server is unavailable and no saved session is available on this device.'
              : 'Offline mode: using the last saved session and assigned work. Changes sync when a connection is restored.';
        } catch (storageError) {
          notice =
              'The server is unavailable and the encrypted offline session could not be opened: $storageError';
        }
      } else {
        notice = error.toString();
        if (error is ApiException &&
            (error.statusCode == 401 || error.statusCode == 403)) {
          try {
            await widget.offlineSessionStore?.clearLast();
          } catch (storageError) {
            notice =
                '$notice The saved offline session could not be cleared: $storageError';
          }
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _user = user;
      _restoreError = notice;
      _loading = false;
    });
  }

  Future<void> _authenticated(UserProfile user) async {
    String? notice;
    if (widget.offlineSessionStore != null) {
      try {
        await widget.offlineSessionStore!.cache(user);
      } catch (error) {
        notice =
            'Signed in, but the encrypted offline session could not be saved: $error';
      }
    }
    if (!mounted) return;
    setState(() {
      _user = user;
      _restoreError = notice;
    });
  }

  Future<void> _logout() async {
    String? errorMessage;
    try {
      await widget.api.logout();
    } catch (error) {
      errorMessage =
          'Signed out on this device, but server logout could not be confirmed: $error';
    }
    try {
      await widget.offlineSessionStore?.clearLast();
    } catch (error) {
      errorMessage = errorMessage == null
          ? 'Signed out, but the saved offline session could not be cleared: $error'
          : '$errorMessage The saved offline session could not be cleared: $error';
    }
    if (!mounted) return;
    setState(() {
      _user = null;
      _restoreError = errorMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CMRG Data Collect',
      debugShowCheckedModeBanner: false,
      theme: cmrgTheme(Brightness.light),
      darkTheme: cmrgTheme(Brightness.dark),
      themeMode: _themeMode,
      home: _loading || !_splashComplete
          ? SplashScreen(
              onAnimationComplete: () {
                if (mounted && !_splashComplete) {
                  setState(() => _splashComplete = true);
                }
              },
            )
          : _user == null
          ? AuthScreen(
              api: widget.api,
              onAuthenticated: _authenticated,
              initialError: _restoreError ?? _themeError,
              themeMode: _themeMode,
              onThemeModeChanged: _toggleThemeMode,
            )
          : AssignmentsScreen(
              api: widget.api,
              user: _user!,
              onLogout: _logout,
              draftStore: widget.draftStore,
              offlineCollectionStore: widget.offlineCollectionStore,
              submissionOutbox: widget.submissionOutbox,
              submittedInterviewArchive: widget.submittedInterviewArchive,
              mediaOutbox: widget.mediaOutbox,
              identityCaptureOutbox: widget.identityCaptureOutbox,
              locationHistoryStore: widget.locationHistoryStore,
              ensureOfflineKey: widget.ensureOfflineKey,
              readOfflineKey: widget.readOfflineKey,
              sessionNotice: _restoreError ?? _themeError,
              themeMode: _themeMode,
              onThemeModeChanged: _toggleThemeMode,
            ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
    this.initialError,
    this.themeMode = ThemeMode.light,
    this.onThemeModeChanged,
  });

  final CmrgApi api;
  final FutureOr<void> Function(UserProfile) onAuthenticated;
  final String? initialError;
  final ThemeMode themeMode;
  final Future<void> Function()? onThemeModeChanged;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _departments = [
    'Research and Project Management',
    'Field Operations',
    'Data Processing and Analytics',
    'Situation Room',
    'Quality Assurance',
    'Administration',
    'IT and Technical Support',
  ];

  static const _requestedRoles = [
    'Enumerator',
    'Field Supervisor',
    'Research Manager',
    'Data Analyst',
    'Situation Room Officer',
    'Administrator',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _workspaceSlugController = TextEditingController(text: 'cmrg');
  final _workspaceCodeController = TextEditingController();
  final _apiBaseUrlController = TextEditingController();
  final _reasonController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _requestingAccess = false;
  bool _rememberDevice = false;
  bool _submitting = false;
  bool _savingServerUrl = false;
  bool _obscurePassword = true;
  String _department = _departments[1];
  String _requestedRole = _requestedRoles[0];
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
    _apiBaseUrlController.text = widget.api.baseUri?.origin ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _workspaceSlugController.dispose();
    _workspaceCodeController.dispose();
    _apiBaseUrlController.dispose();
    _reasonController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      if (_requestingAccess) {
        if (_requestedRole == 'Enumerator') {
          final result = await widget.api.register(
            organizationName: 'CMRG Data Collect',
            organizationSlug: _workspaceSlugController.text,
            fullName: _nameController.text,
            email: _emailController.text,
            phone: _phoneController.text,
            password: _passwordController.text,
            inviteCode: _workspaceCodeController.text,
          );
          if (result.user != null) {
            await widget.onAuthenticated(result.user!);
          } else {
            setState(() => _notice = result.message);
          }
        } else {
          await widget.api.requestAccess({
            'full_name': _nameController.text.trim(),
            'email': _emailController.text.trim(),
            'confirm_email': _emailController.text.trim(),
            'phone': _phoneController.text.trim(),
            'department': _department,
            'requested_role': _requestedRole,
            'reason': _reasonController.text.trim(),
            'password': _passwordController.text,
            'confirm_password': _confirmPasswordController.text,
          });
          setState(() {
            _notice = 'Access request submitted. A CMRG administrator can approve it in the Situation Room.';
          });
        }
      } else {
        final user = await widget.api.login(
          email: _emailController.text,
          password: _passwordController.text,
          rememberDevice: _rememberDevice,
        );
        await widget.onAuthenticated(user);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveServerUrl() async {
    setState(() {
      _savingServerUrl = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.api.configureBaseUrl(_apiBaseUrlController.text);
      if (mounted) {
        setState(
          () => _notice = 'CMRG server address saved securely on this device.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _savingServerUrl = false);
    }
  }

  Future<void> _requestPasswordReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      final message = await widget.api.requestPasswordReset(email);
      if (mounted) setState(() => _notice = message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _changeMode(bool requestAccess) {
    setState(() {
      _requestingAccess = requestAccess;
      _error = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final apiMessage = widget.api.configurationMessage;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                color: Theme.of(context).colorScheme.surface,
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _BrandHeader(
                          themeMode: widget.themeMode,
                          onThemeModeChanged: widget.onThemeModeChanged,
                        ),
                        const SizedBox(height: 28),
                        TextFormField(
                          key: const Key('api-base-url'),
                          controller: _apiBaseUrlController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'CMRG server URL',
                            hintText: 'https://your-service.up.railway.app',
                            prefixIcon: Icon(Icons.cloud_outlined),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const Key('save-api-base-url'),
                          onPressed: _savingServerUrl ? null : _saveServerUrl,
                          child: _savingServerUrl
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Save server address'),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _requestingAccess
                              ? 'Request CMRG access'
                              : 'Welcome back',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _requestingAccess
                              ? 'Access requests are reviewed by a CMRG administrator.'
                              : 'Sign in with the account provided for your CMRG workspace.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (apiMessage != null) ...[
                          const SizedBox(height: 16),
                          _MessageBox(message: apiMessage, isError: false),
                        ],
                        if (_requestingAccess) ...[
                          const SizedBox(height: 22),
                          TextFormField(
                            key: const Key('access-name'),
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            decoration: InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) =>
                                (value?.trim().length ?? 0) < 2
                                ? 'Enter your full name.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          key: const Key('auth-email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: _validateEmail,
                        ),
                        if (_requestingAccess) ...[
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('workspace-slug'),
                            controller: _workspaceSlugController,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Workspace slug',
                              prefixIcon: Icon(Icons.workspaces_outlined),
                            ),
                            validator: (value) =>
                                !RegExp(r'^[a-z0-9-]{2,100}$')
                                    .hasMatch((value ?? '').trim())
                                ? 'Enter the workspace slug supplied by CMRG.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('workspace-access-code'),
                            controller: _workspaceCodeController,
                            autocorrect: false,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Workspace access code (optional)',
                              helperText: 'Without a code, an administrator must approve your request.',
                              prefixIcon: Icon(Icons.key_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('access-phone'),
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [
                              AutofillHints.telephoneNumber,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Phone number (optional)',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 40
                                ? 'Phone number is too long.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            key: const Key('requested-role'),
                            initialValue: _requestedRole,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Requested role',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            items: _requestedRoles
                                .map(
                                  (role) => DropdownMenuItem(
                                    value: role,
                                    child: Text(role),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _requestedRole = value);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            key: const Key('access-department'),
                            initialValue: _department,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Department',
                              prefixIcon: Icon(Icons.account_tree_outlined),
                            ),
                            items: _departments
                                .map(
                                  (department) => DropdownMenuItem(
                                    value: department,
                                    child: Text(
                                      department,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _department = value);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('access-reason'),
                            controller: _reasonController,
                            maxLength: 2000,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Why do you need access? (optional)',
                              alignLabelWithHint: true,
                            ),
                            validator: (value) => (value?.length ?? 0) > 2000
                                ? 'Use 2000 characters or fewer.'
                                : null,
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const Key('auth-password'),
                          controller: _passwordController,
                          autofillHints: [
                            _requestingAccess
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            helperText: _requestingAccess
                                ? '12+ characters with uppercase, lowercase, a number, and a symbol.'
                                : null,
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                          ),
                          validator: _validatePassword,
                        ),
                        if (_requestingAccess) ...[
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('access-confirm-password'),
                            controller: _confirmPasswordController,
                            obscureText: _obscurePassword,
                            decoration: const InputDecoration(
                              labelText: 'Confirm password',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            validator: (value) =>
                                value != _passwordController.text
                                ? 'Passwords do not match.'
                                : null,
                          ),
                        ] else ...[
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _rememberDevice,
                            onChanged: (value) => setState(
                              () => _rememberDevice = value ?? false,
                            ),
                            title: const Text('Remember this device'),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          _MessageBox(message: _error!, isError: true),
                        ],
                        if (_notice != null) ...[
                          const SizedBox(height: 12),
                          _MessageBox(message: _notice!, isError: false),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          key: const Key('auth-submit'),
                          onPressed: _submitting ? null : _submit,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: _submitting
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _requestingAccess
                                        ? 'Submit access request'
                                        : 'Sign in to CMRG',
                                  ),
                          ),
                        ),
                        if (!_requestingAccess) ...[
                          Align(
                            alignment: Alignment.center,
                            child: TextButton(
                              onPressed: _submitting
                                  ? null
                                  : _requestPasswordReset,
                              child: const Text('Forgot password?'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: _submitting
                              ? null
                              : () => _changeMode(!_requestingAccess),
                          child: Text(
                            _requestingAccess
                                ? 'Already have an account? Sign in'
                                : 'Need an account? Request access',
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Workspace access codes activate enumerator accounts immediately. Without a code, an administrator must approve the request.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 8),
                        Text(
                          'IDEA, DESIGN & BUILD',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Afolabi Oluwadamilare Simeon & Team',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'CEO of SimeonJRStudios',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password.';
    if (!_requestingAccess) return null;
    if (password.length < 12 ||
        !password.contains(RegExp('[A-Z]')) ||
        !password.contains(RegExp('[a-z]')) ||
        !password.contains(RegExp('[0-9]')) ||
        !password.contains(RegExp(r'[^A-Za-z0-9]'))) {
      return 'Use 12+ characters with uppercase, lowercase, a number, and a symbol.';
    }
    if (utf8Length(password) > 72) {
      return 'Password must be 72 UTF-8 bytes or fewer.';
    }
    return null;
  }
}

int utf8Length(String value) => utf8.encode(value).length;

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final Future<void> Function()? onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: CmrgBrandLogo(compact: true)),
        if (onThemeModeChanged != null)
          IconButton(
            tooltip: themeMode == ThemeMode.dark
                ? 'Switch to light mode'
                : 'Switch to dark mode',
            onPressed: onThemeModeChanged,
            icon: Icon(
              themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
      ],
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? Theme.of(context).colorScheme.error
        : const Color(0xFF245B3A);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(85)),
      ),
      child: Text(message, style: TextStyle(color: color)),
    );
  }
}

class AssignmentsScreen extends StatefulWidget {
  const AssignmentsScreen({
    super.key,
    required this.api,
    required this.user,
    required this.onLogout,
    this.draftStore,
    this.offlineCollectionStore,
    this.submissionOutbox,
    this.submittedInterviewArchive,
    this.mediaOutbox,
    this.identityCaptureOutbox,
    this.locationHistoryStore,
    this.ensureOfflineKey,
    this.readOfflineKey,
    this.sessionNotice,
    this.themeMode = ThemeMode.light,
    this.onThemeModeChanged,
  });

  final CmrgApi api;
  final UserProfile user;
  final Future<void> Function() onLogout;
  final InterviewDraftStore? draftStore;
  final OfflineCollectionStore? offlineCollectionStore;
  final SubmissionOutboxStore? submissionOutbox;
  final SubmittedInterviewArchiveStore? submittedInterviewArchive;
  final OfflineMediaOutboxStore? mediaOutbox;
  final IdentityCaptureOutboxStore? identityCaptureOutbox;
  final LocationHistoryStore? locationHistoryStore;
  final Future<String> Function(int userId)? ensureOfflineKey;
  final Future<String?> Function(int userId)? readOfflineKey;
  final String? sessionNotice;
  final ThemeMode themeMode;
  final Future<void> Function()? onThemeModeChanged;

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen>
    with WidgetsBindingObserver {
  final IdentityCaptureOutboxStore _sessionIdentityOutbox =
      MemoryIdentityCaptureOutboxStore();
  List<Assignment> _assignments = const [];
  List<_DraftAssignment> _draftAssignments = const [];
  List<QueuedSubmission> _queuedSubmissions = const [];
  List<ArchivedSubmission> _archivedSubmissions = const [];
  String? _error;
  String? _outboxError;
  String? _outboxStatus;
  bool _loading = true;
  bool _loggingOut = false;
  bool _usingOfflineSnapshot = false;
  bool _syncingOutbox = false;
  bool _connectivityEventSeen = false;
  bool _wasBackgrounded = false;
  bool _assignmentRefreshAttempted = false;
  int _selectedTab = 0;
  List<ConnectivityResult>? _lastConnectivity;
  int _pendingSubmissionCount = 0;
  int _needsAttentionCount = 0;
  List<QueuedSubmission> _attentionSubmissions = const [];
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  SubmissionSyncService? _submissionSyncService;

  bool get _canManage => const {
    'org_admin',
    'research_manager',
    'platform_admin',
    'super_admin',
  }.contains(widget.user.role);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final outbox = widget.submissionOutbox;
    if (outbox != null && widget.user.role == 'enumerator') {
      _submissionSyncService = SubmissionSyncService(
        store: outbox,
        api: widget.api,
        mediaOutbox: widget.mediaOutbox,
        archiveStore: widget.submittedInterviewArchive,
      );
      _refreshOutboxStatus();
      unawaited(_refreshSubmittedArchive());
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        (results) {
          if (!_connectivityEventSeen) {
            _connectivityEventSeen = true;
            _lastConnectivity = results;
            return;
          }
          final wasOffline =
              _lastConnectivity?.contains(ConnectivityResult.none) ?? false;
          final isOnline = results.any(
            (result) => result != ConnectivityResult.none,
          );
          _lastConnectivity = results;
          if (wasOffline && isOnline) {
            _syncOutbox();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (mounted) {
            setState(
              () => _outboxError = 'Connectivity monitoring failed: $error',
            );
          }
        },
      );
    }
    unawaited(_ensureOfflineKey());
    _loadInitialAssignmentsFromCache();
  }

  Future<void> _ensureOfflineKey() async {
    final ensureKey = widget.ensureOfflineKey;
    if (ensureKey == null) return;
    try {
      await ensureKey(widget.user.id);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Offline encryption setup failed: $error');
      }
    }
  }

  Future<void> _showOfflineKey() async {
    final readKey = widget.readOfflineKey;
    if (readKey == null) {
      _showMessage(
        'Secure offline-key storage is unavailable on this platform.',
        isError: true,
      );
      return;
    }
    try {
      await widget.ensureOfflineKey?.call(widget.user.id);
      final key = await readKey(widget.user.id);
      if (key == null) {
        _showMessage(
          'No offline key is saved for this account on this device.',
          isError: true,
        );
        return;
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Offline data recovery key'),
          content: SelectableText(key),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: key));
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                _showMessage('Offline key copied. Keep it private.');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy key'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage('Could not read the offline key: $error', isError: true);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      _syncOutbox();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_connectivitySubscription?.cancel());
    super.dispose();
  }

  Future<void> _refreshOutboxStatus() async {
    final store = widget.submissionOutbox;
    if (store == null || widget.user.role != 'enumerator') return;
    try {
      final pending = await store.pendingForUser(widget.user.id);
      final attention = await store.needsAttentionForUser(widget.user.id);
      if (!mounted) return;
      setState(() {
        _pendingSubmissionCount = pending.length;
        _attentionSubmissions = attention;
        _queuedSubmissions = [...pending, ...attention]
          ..sort((left, right) => right.createdAt.compareTo(left.createdAt));
        _needsAttentionCount = attention.length;
        if (pending.isNotEmpty) _outboxStatus = null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _outboxError = 'Could not read the submission queue: $error',
        );
      }
    }
  }

  Future<void> _syncOutbox() async {
    final service = _submissionSyncService;
    if (!mounted || service == null || _syncingOutbox) return;
    setState(() {
      _syncingOutbox = true;
      _outboxError = null;
    });
    try {
      final result = await service.synchronize(widget.user.id);
      if (!mounted) return;
      setState(() {
        _pendingSubmissionCount = result.pendingCount;
        _needsAttentionCount = result.needsAttentionCount;
        _outboxStatus = result.acceptedReceipts.isNotEmpty
            ? '${result.acceptedReceipts.length} queued submission(s) accepted by the server.'
            : null;
      });
      await _refreshOutboxStatus();
      await _refreshSubmittedArchive();
    } catch (error) {
      if (mounted) {
        setState(() => _outboxError = 'Submission sync failed: $error');
      }
    } finally {
      if (mounted) setState(() => _syncingOutbox = false);
    }
  }

  Future<void> _retryNeedsAttention(QueuedSubmission submission) async {
    final store = widget.submissionOutbox;
    if (store == null || _syncingOutbox) return;
    try {
      await store.retryNeedsAttention(submission);
      await _refreshOutboxStatus();
      await _syncOutbox();
    } catch (error) {
      if (mounted) {
        setState(
          () => _outboxError = 'Could not retry this submission: $error',
        );
      }
    }
  }

  Future<bool> _loadAssignments({bool showLoading = true}) async {
    _assignmentRefreshAttempted = true;
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final assignments = await widget.api.assignments();
      String? cacheError;
      if (widget.user.role == 'enumerator') {
        try {
          await widget.offlineCollectionStore?.writeAssignments(
            widget.user.id,
            assignments,
          );
        } catch (error) {
          cacheError =
              'Assignments loaded, but the offline copy could not be saved: $error';
        }
      }
      if (mounted) {
        setState(() {
          _assignments = assignments;
          _error = cacheError;
          _usingOfflineSnapshot = false;
        });
      }
      await _refreshDraftAssignments();
      return true;
    } catch (error) {
      if (error is ApiException &&
          error.isConnectivityFailure &&
          widget.user.role == 'enumerator' &&
          widget.offlineCollectionStore != null) {
        try {
          final saved = await widget.offlineCollectionStore!.readAssignments(
            widget.user.id,
          );
          if (saved != null) {
            if (mounted) {
              setState(() {
                _assignments = saved;
                _error = null;
                _usingOfflineSnapshot = true;
              });
            }
            return true;
          }
        } catch (storageError) {
          if (mounted) {
            setState(
              () => _error =
                  'Could not load the saved offline assignments: $storageError',
            );
          }
          return false;
        }
      }
      if (mounted) setState(() => _error = error.toString());
      return false;
    } finally {
      if (mounted && showLoading) setState(() => _loading = false);
    }
  }

  Future<void> _loadInitialAssignmentsFromCache() async {
    final store = widget.offlineCollectionStore;
    if (widget.user.role != 'enumerator' || store == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final saved = await store.readAssignments(widget.user.id);
      if (!mounted) return;
      setState(() {
        _assignments = saved ?? const [];
        _usingOfflineSnapshot = saved != null;
        _loading = false;
      });
      await _refreshDraftAssignments();
      await _refreshSubmittedArchive();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load the saved offline assignments: $error';
        });
      }
    }
  }

  Future<void> _refreshDraftAssignments() async {
    final store = widget.draftStore;
    if (store == null || widget.user.role != 'enumerator') return;
    try {
      final drafts = <_DraftAssignment>[];
      for (final assignment in _assignments) {
        final versionId = assignment.formVersionId;
        if (versionId == null) continue;
        final key = InterviewDraftKey(
          userId: widget.user.id,
          assignmentId: assignment.id,
          formId: assignment.formId,
          versionId: versionId,
        );
        final draft = await store.read(key);
        if (draft != null) {
          drafts.add(_DraftAssignment(assignment: assignment, draft: draft));
        }
      }
      if (mounted) setState(() => _draftAssignments = drafts);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not load saved drafts: $error');
      }
    }
  }

  Future<void> _refreshSubmittedArchive() async {
    final store = widget.submittedInterviewArchive;
    if (store == null || widget.user.role != 'enumerator') return;
    try {
      final submissions = await store.forUser(widget.user.id);
      if (mounted) setState(() => _archivedSubmissions = submissions);
    } catch (error) {
      if (mounted) {
        setState(() => _outboxError = 'Could not load sent forms: $error');
      }
    }
  }

  Future<void> _refreshLocalFolders() async {
    await Future.wait([
      _refreshOutboxStatus(),
      _refreshDraftAssignments(),
      _refreshSubmittedArchive(),
    ]);
  }

  Future<void> _openQuestionnaire(Assignment assignment) async {
    final versionId = assignment.formVersionId;
    if (versionId == null) {
      _showMessage(
        'This assignment has no pinned questionnaire version. Ask a project manager to review it.',
        isError: true,
      );
      return;
    }
    final isAssignedToCurrentUser = assignment.enumeratorId == widget.user.id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuestionnairePreviewScreen(
          api: widget.api,
          formId: assignment.formId,
          versionId: versionId,
          assignmentId: isAssignedToCurrentUser ? assignment.id : null,
          userId: isAssignedToCurrentUser ? widget.user.id : null,
          draftStore: widget.draftStore,
          offlineCollectionStore: isAssignedToCurrentUser
              ? widget.offlineCollectionStore
              : null,
          submissionOutbox: isAssignedToCurrentUser
              ? widget.submissionOutbox
              : null,
          mediaOutbox: isAssignedToCurrentUser ? widget.mediaOutbox : null,
          submissionSyncService: isAssignedToCurrentUser
              ? _submissionSyncService
              : null,
        ),
      ),
    );
    await _refreshOutboxStatus();
    await _refreshDraftAssignments();
  }

  Future<void> _openIdentityVerification(Assignment assignment) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IdentityVerificationScreen(
          api: widget.api,
          user: widget.user,
          assignment: assignment,
          outbox: widget.identityCaptureOutbox ?? _sessionIdentityOutbox,
        ),
      ),
    );
  }

  Future<void> _mutate(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    try {
      await action();
      final refreshed = await _loadAssignments(showLoading: false);
      if (!mounted) return;
      _showMessage(
        refreshed
            ? successMessage
            : '$successMessage The updated assignment list could not be refreshed.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
      _showMessage(error.toString(), isError: true);
    }
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    await widget.onLogout();
    if (mounted) setState(() => _loggingOut = false);
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  String get _enumeratorFolderTitle => switch (_selectedTab) {
    1 => 'Edit Saved Form',
    2 => 'Send Finalized Form',
    3 => 'View Sent Form',
    4 => 'Get Blank Form / Updates',
    _ => 'Fill Blank Form',
  };

  Widget _buildDraftFolder() {
    if (_draftAssignments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No saved drafts are available for the assigned forms on this device.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshDraftAssignments,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _draftAssignments.length,
        itemBuilder: (context, index) {
          final entry = _draftAssignments[index];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.edit_note_outlined),
              title: Text(entry.assignment.formTitle),
              subtitle: Text(
                '${entry.assignment.projectName} · ${entry.draft.answers.length} saved answer(s) · '
                '${_formatLocalTime(entry.draft.startedAt)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openQuestionnaire(entry.assignment),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQueueFolder() {
    final canExport =
        widget.submissionOutbox != null ||
        widget.submittedInterviewArchive != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _syncingOutbox || _submissionSyncService == null
                    ? null
                    : _syncOutbox,
                icon: _syncingOutbox
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(_syncingOutbox ? 'Syncing…' : 'Sync now'),
              ),
              OutlinedButton.icon(
                onPressed: canExport
                    ? () => _exportOfflineData(asZip: false)
                    : null,
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Export CSV'),
              ),
              OutlinedButton.icon(
                onPressed: canExport
                    ? () => _exportOfflineData(asZip: true)
                    : null,
                icon: const Icon(Icons.archive_outlined),
                label: const Text('Export ZIP'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _queuedSubmissions.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'The local submission queue is empty.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _queuedSubmissions.length,
                  itemBuilder: (context, index) {
                    final submission = _queuedSubmissions[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          submission.needsAttention
                              ? Icons.warning_amber_outlined
                              : Icons.cloud_upload_outlined,
                          color: submission.needsAttention
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                        title: Text('Submission ${submission.instanceId}'),
                        subtitle: Text(
                          submission.lastError ??
                              '${submission.answers.length} answer(s) · '
                                  '${_formatLocalTime(submission.createdAt)}',
                        ),
                        trailing: submission.needsAttention
                            ? TextButton(
                                onPressed: _syncingOutbox
                                    ? null
                                    : () => _retryNeedsAttention(submission),
                                child: const Text('Retry'),
                              )
                            : const Text('Queued'),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSentFolder() {
    final store = widget.submittedInterviewArchive;
    if (store == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'A durable sent-form archive is unavailable on this platform.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (_archivedSubmissions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'No server-accepted submissions are archived on this device yet.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _refreshSubmittedArchive,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh archive'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refreshSubmittedArchive,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _archivedSubmissions.length,
        itemBuilder: (context, index) {
          final submission = _archivedSubmissions[index];
          final assignment = _assignmentById(submission.assignmentId);
          return Card(
            child: ExpansionTile(
              leading: const Icon(Icons.task_alt, color: Color(0xFF16845D)),
              title: Text(assignment?.formTitle ?? 'Sent form'),
              subtitle: Text(
                'Server receipt #${submission.serverSubmissionId} · '
                '${_formatLocalTime(submission.acknowledgedAt)}',
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    const JsonEncoder.withIndent('  ')
                        .convert(submission.answers),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildUpdatesFolder() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Assignment updates are checked only when you request them. Open an assigned form to download or refresh its pinned questionnaire version.',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : _loadAssignments,
          icon: const Icon(Icons.download),
          label: const Text('Get Blank Form / Updates'),
        ),
        const SizedBox(height: 16),
        for (final assignment in _assignments)
          Card(
            child: ListTile(
              title: Text(assignment.formTitle),
              subtitle: Text(
                '${assignment.projectName} · ${assignment.status}',
              ),
              trailing: const Icon(Icons.download_outlined),
              onTap: () => _openQuestionnaire(assignment),
            ),
          ),
      ],
    );
  }

  Assignment? _assignmentById(int assignmentId) {
    for (final assignment in _assignments) {
      if (assignment.id == assignmentId) return assignment;
    }
    return null;
  }

  String _formatLocalTime(DateTime value) =>
      value.toLocal().toString().substring(0, 16);

  Future<void> _exportOfflineData({required bool asZip}) async {
    final format = asZip ? 'ZIP' : 'CSV';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Export local field data?'),
        content: Text(
          asZip
              ? 'The ZIP includes the CSV and locally stored attachments referenced by included submissions. Exported respondent information and media must be kept private.'
              : 'The CSV can contain respondent information. Keep the exported file private. Media files are not included.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Export $format'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final pending = await widget.submissionOutbox?.pendingForUser(
        widget.user.id,
      );
      final attention = await widget.submissionOutbox?.needsAttentionForUser(
        widget.user.id,
      );
      final archived = await widget.submittedInterviewArchive?.forUser(
        widget.user.id,
      );
      final rows = <List<String>>[
        [
          'record_type',
          'server_submission_id',
          'instance_id',
          'assignment_id',
          'form_id',
          'form_version_id',
          'created_at',
          'answers_json',
        ],
      ];
      final zipMedia = <QueuedOfflineMedia>[];
      for (final submission in [...?pending, ...?attention]) {
        rows.add([
          submission.needsAttention ? 'needs_attention' : 'queued',
          '',
          submission.instanceId,
          '${submission.assignmentId}',
          '${submission.formId}',
          '${submission.versionId}',
          submission.createdAt.toUtc().toIso8601String(),
          jsonEncode(submission.answers),
        ]);
        if (asZip) {
          zipMedia.addAll(
            await _referencedMediaForQueuedSubmission(submission),
          );
        }
      }
      for (final submission in archived ?? const <ArchivedSubmission>[]) {
        rows.add([
          'sent',
          '${submission.serverSubmissionId}',
          submission.instanceId,
          '${submission.assignmentId}',
          '${submission.formId}',
          '${submission.versionId}',
          submission.acknowledgedAt.toUtc().toIso8601String(),
          jsonEncode(submission.answers),
        ]);
        if (asZip) {
          final archiveStore = widget.submittedInterviewArchive;
          if (archiveStore == null) {
            throw StateError(
              'The sent-form archive is unavailable for exporting media.',
            );
          }
          zipMedia.addAll(
            await archiveStore.mediaForSubmission(
              userId: widget.user.id,
              instanceId: submission.instanceId,
            ),
          );
        }
      }
      final csv = rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
      final timestamp =
          'cmrg_field_export_${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}';
      final csvFilename = '$timestamp.csv';
      final filename = asZip ? '$timestamp.zip' : csvFilename;
      final csvBytes = Uint8List.fromList(utf8.encode(csv));
      final exportBytes = asZip
          ? buildOfflineFieldZip(
              csvFilename: csvFilename,
              csvBytes: csvBytes,
              media: zipMedia,
            )
          : csvBytes;
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'CMRG offline field data',
          subject: 'CMRG offline field data export',
          files: [
            XFile.fromData(
              Uint8List.fromList(exportBytes),
              mimeType: asZip ? 'application/zip' : 'text/csv',
              name: filename,
            ),
          ],
          fileNameOverrides: [filename],
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.unavailable) {
        _showMessage(
          '$format sharing is unavailable on this device.',
          isError: true,
        );
      } else if (result.status == ShareResultStatus.dismissed) {
        _showMessage('$format export was cancelled.');
      } else {
        _showMessage(
          asZip
              ? '$format export shared with ${zipMedia.length} referenced attachment(s). The encrypted local copies remain on this device.'
              : '$format export shared. Media files were not included.',
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Could not export local field data as $format: $error',
          isError: true,
        );
      }
    }
  }

  Future<List<QueuedOfflineMedia>> _referencedMediaForQueuedSubmission(
    QueuedSubmission submission,
  ) async {
    final store = widget.mediaOutbox;
    final media = store == null
        ? const <QueuedOfflineMedia>[]
        : await store.forSubmission(
            userId: submission.userId,
            instanceId: submission.instanceId,
          );
    return resolveReferencedSubmissionMedia(
      answers: submission.answers,
      availableMedia: media,
    );
  }

  String _csvCell(String value) {
    final safeValue = RegExp(r'^\s*[=+\-@]').hasMatch(value)
        ? "'$value"
        : value;
    return '"${safeValue.replaceAll('"', '""')}"';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const CmrgBrandLogo(compact: true),
        actions: [
          IconButton(
            tooltip: 'Open CMRG field guide',
            onPressed: () => FieldGuideDialog.show(context),
            icon: const Icon(Icons.help_outline),
          ),
          if (widget.onThemeModeChanged != null)
            IconButton(
              tooltip: widget.themeMode == ThemeMode.dark
                  ? 'Switch to light mode'
                  : 'Switch to dark mode',
              onPressed: widget.onThemeModeChanged,
              icon: Icon(
                widget.themeMode == ThemeMode.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
            ),
          if (widget.readOfflineKey != null)
            IconButton(
              tooltip: 'View / Copy My Offline Key',
              onPressed: _showOfflineKey,
              icon: const Icon(Icons.key),
            ),
          if (_submissionSyncService != null)
            IconButton(
              tooltip: 'Sync queued submissions',
              onPressed: _syncingOutbox ? null : _syncOutbox,
              icon: _syncingOutbox
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
            ),
          if (_canManage)
            IconButton(
              tooltip: 'Research projects',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ProjectsScreen(api: widget.api, user: widget.user),
                  ),
                );
              },
              icon: const Icon(Icons.folder_outlined),
            ),
          IconButton(
            tooltip: 'Field map',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FieldMapScreen(
                    api: widget.api,
                    user: widget.user,
                    assignments: _assignments,
                    locationHistoryStore: widget.locationHistoryStore,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.map_outlined),
          ),
          IconButton(
            tooltip: 'Refresh assignments',
            onPressed: _loading ? null : _loadAssignments,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _loggingOut ? null : _logout,
            icon: _loggingOut
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: widget.user.role == 'enumerator'
          ? NavigationBar(
              selectedIndex: _selectedTab,
              onDestinationSelected: (index) {
                setState(() => _selectedTab = index);
                unawaited(_refreshLocalFolders());
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.assignment_outlined),
                  selectedIcon: Icon(Icons.assignment),
                  label: 'Fill',
                ),
                NavigationDestination(
                  icon: Icon(Icons.edit_note_outlined),
                  selectedIcon: Icon(Icons.edit_note),
                  label: 'Drafts',
                ),
                NavigationDestination(
                  icon: Icon(Icons.outbox_outlined),
                  selectedIcon: Icon(Icons.outbox),
                  label: 'Queue',
                ),
                NavigationDestination(
                  icon: Icon(Icons.task_alt_outlined),
                  selectedIcon: Icon(Icons.task_alt),
                  label: 'Sent',
                ),
                NavigationDestination(
                  icon: Icon(Icons.download_outlined),
                  selectedIcon: Icon(Icons.download),
                  label: 'Updates',
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _canManage
                            ? 'Field assignments'
                            : _enumeratorFolderTitle,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.user.name} · ${widget.user.role.replaceAll('_', ' ')} · ${widget.user.organizationName}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (widget.sessionNotice != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _MessageBox(
                      message: widget.sessionNotice!,
                      isError: false,
                    ),
                  ),
                if (widget.user.role == 'enumerator')
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: FieldTelemetryHeader(
                      gpsStatus: widget.user.trackingEnabled
                          ? 'Location sharing enabled · open Field map'
                          : 'GPS captured when requested by a form',
                      gpsAccuracy: null,
                      gpsLocked: false,
                      gpsAcquiring: false,
                      vaultReady:
                          widget.offlineCollectionStore != null &&
                          widget.ensureOfflineKey != null,
                      syncConfigured: _submissionSyncService != null,
                      syncing: _syncingOutbox,
                      pendingCount: _pendingSubmissionCount,
                      onOpenFieldMap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => FieldMapScreen(
                              api: widget.api,
                              user: widget.user,
                              assignments: _assignments,
                              locationHistoryStore: widget.locationHistoryStore,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: _MessageBox(message: _error!, isError: true),
                  ),
                if (_usingOfflineSnapshot)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: _MessageBox(
                      message: 'Offline: showing the last saved assignment list. Recent server changes may not be included.',
                      isError: false,
                    ),
                  ),
                if (_submissionSyncService != null &&
                    (_pendingSubmissionCount > 0 ||
                        _needsAttentionCount > 0 ||
                        _syncingOutbox ||
                        _outboxStatus != null ||
                        _outboxError != null))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _MessageBox(
                          message:
                              _outboxError ??
                              _outboxStatus ??
                              '$_pendingSubmissionCount submission(s) waiting to sync. '
                                  '$_needsAttentionCount need supervisor review.',
                          isError:
                              _outboxError != null || _needsAttentionCount > 0,
                        ),
                        for (final submission in _attentionSubmissions)
                          Card(
                            child: ListTile(
                              title: Text(
                                'Submission ${submission.instanceId}',
                              ),
                              subtitle: Text(
                                submission.lastError ?? 'The server requires this submission to be reviewed.',
                              ),
                              trailing: TextButton(
                                onPressed: _syncingOutbox
                                    ? null
                                    : () => _retryNeedsAttention(submission),
                                child: const Text('Retry unchanged'),
                              ),
                            ),
                          ),
                        if (_pendingSubmissionCount > 0)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _syncingOutbox ? null : _syncOutbox,
                              icon: const Icon(Icons.sync),
                              label: Text(
                                _syncingOutbox ? 'Syncing…' : 'Sync now',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_loading && (_selectedTab == 0 || _selectedTab == 4))
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (widget.user.role == 'enumerator' && _selectedTab == 1)
                  Expanded(child: _buildDraftFolder())
                else if (widget.user.role == 'enumerator' && _selectedTab == 2)
                  Expanded(child: _buildQueueFolder())
                else if (widget.user.role == 'enumerator' && _selectedTab == 3)
                  Expanded(child: _buildSentFolder())
                else if (widget.user.role == 'enumerator' && _selectedTab == 4)
                  Expanded(child: _buildUpdatesFolder())
                else if (_assignments.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _assignmentRefreshAttempted
                              ? 'No assignments are available for this account yet.'
                              : 'No assigned forms are saved on this device yet. Tap Refresh assignments when online to load your work.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else if (_selectedTab == 0 || _canManage)
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadAssignments,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount: _assignments.length,
                        itemBuilder: (context, index) {
                          final assignment = _assignments[index];
                          return AssignmentCard(
                            key: ValueKey(assignment.id),
                            assignment: assignment,
                            canManage: _canManage,
                            onOpenQuestionnaire: () =>
                                _openQuestionnaire(assignment),
                            onCaptureIdentity:
                                widget.user.role == 'enumerator' &&
                                    assignment.status == 'active'
                                ? () => _openIdentityVerification(assignment)
                                : null,
                            onSaveInstructions: (value) => _mutate(
                              () => widget.api.updateAssignment(
                                assignment.id,
                                instructions: value,
                              ),
                              successMessage: 'Assignment instructions saved.',
                            ),
                            onAcknowledge: () => _mutate(
                              () => widget.api.acknowledgeInstructions(
                                assignment.id,
                              ),
                              successMessage: 'Instructions acknowledged.',
                            ),
                            onChangeStatus: (status) => _mutate(
                              () => widget.api.updateAssignment(
                                assignment.id,
                                status: status,
                              ),
                              successMessage: 'Assignment status updated.',
                            ),
                            onChangeTarget: (count) => _mutate(
                              () => widget.api.updateAssignment(
                                assignment.id,
                                targetCount: count,
                              ),
                              successMessage: 'Interview target updated.',
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Text(
                    'Android stores assigned forms, drafts, GPS metadata, and queued submissions in an encrypted local database. Browser offline storage is not enabled. Location sharing depends on device permissions and is not guaranteed after the app is killed.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftAssignment {
  const _DraftAssignment({required this.assignment, required this.draft});

  final Assignment assignment;
  final InterviewDraft draft;
}

class FieldTelemetryHeader extends StatelessWidget {
  const FieldTelemetryHeader({
    super.key,
    required this.gpsStatus,
    required this.gpsAccuracy,
    required this.gpsLocked,
    required this.gpsAcquiring,
    required this.vaultReady,
    required this.syncConfigured,
    required this.syncing,
    required this.pendingCount,
    this.onOpenFieldMap,
  });

  final String gpsStatus;
  final double? gpsAccuracy;
  final bool gpsLocked;
  final bool gpsAcquiring;
  final bool vaultReady;
  final bool syncConfigured;
  final bool syncing;
  final int pendingCount;
  final VoidCallback? onOpenFieldMap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final gpsColor = gpsLocked ? cmrgEmerald : colors.primary;
    final syncLabel = !syncConfigured
        ? 'Sync unavailable'
        : syncing
        ? 'Sync in progress'
        : pendingCount > 0
        ? '$pendingCount queued'
        : 'All caught up';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withAlpha(20),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 38,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (gpsAcquiring)
                      const CmrgDataMatrix(squareSize: 5, gap: 2),
                    Icon(
                      gpsLocked ? Icons.gps_fixed : Icons.gps_not_fixed,
                      color: gpsColor,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FIELD TELEMETRY',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        gpsAccuracy != null
                            ? '$gpsStatus · ±${gpsAccuracy!.toStringAsFixed(0)} m'
                            : gpsStatus,
                        key: ValueKey('$gpsStatus-$gpsAccuracy'),
                        style: TextStyle(
                          color: gpsColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _TelemetryStatusBadge(
                icon: vaultReady ? Icons.shield_outlined : Icons.shield,
                label: vaultReady ? 'VAULT SECURED' : 'VAULT UNAVAILABLE',
                color: vaultReady ? cmrgEmerald : colors.error,
              ),
              if (onOpenFieldMap != null)
                IconButton(
                  tooltip: 'Open live field map',
                  onPressed: onOpenFieldMap,
                  icon: const Icon(Icons.map_outlined),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _TelemetryStatusBadge(
                icon: gpsLocked ? Icons.gps_fixed : Icons.gps_not_fixed,
                label: gpsAccuracy == null
                    ? gpsStatus
                    : 'GPS ±${gpsAccuracy!.toStringAsFixed(0)} m',
                color: gpsColor,
              ),
              _TelemetryStatusBadge(
                icon: syncing ? Icons.sync : Icons.cloud_done_outlined,
                label: syncLabel,
                color: !syncConfigured
                    ? colors.onSurfaceVariant
                    : syncing || pendingCount > 0
                    ? cmrgCoral
                    : cmrgEmerald,
              ),
            ],
          ),
          if (syncing)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: CmrgDataMatrixIndicator(
                label: 'Pushing field data',
                squareSize: 6,
              ),
            ),
        ],
      ),
    );
  }
}

class _TelemetryStatusBadge extends StatelessWidget {
  const _TelemetryStatusBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        border: Border.all(color: color.withAlpha(71)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.api, required this.user});

  final CmrgApi api;
  final UserProfile user;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  static const _statuses = [
    'draft',
    'active',
    'paused',
    'completed',
    'archived',
  ];

  List<Project> _projects = const [];
  int _total = 0;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  bool _creating = false;

  bool get _canManage => const {
    'org_admin',
    'research_manager',
    'platform_admin',
    'super_admin',
  }.contains(widget.user.role);

  bool get _hasMore => _projects.length < _total;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  Future<void> _loadProjects({bool append = false}) async {
    if (append) {
      setState(() {
        _loadingMore = true;
        _error = null;
      });
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final page = await widget.api.projects(
        offset: append ? _projects.length : 0,
      );
      if (!mounted) return;
      setState(() {
        _projects = append ? [..._projects, ...page.items] : page.items;
        _total = page.total;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _createProject() async {
    final draft = await showDialog<_ProjectDraft>(
      context: context,
      builder: (_) => const _CreateProjectDialog(),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      await widget.api.createProject(
        name: draft.name,
        projectCode: draft.code,
        description: draft.description,
        clientName: draft.clientName,
        clientOrganization: draft.clientOrganization,
        clientContact: draft.clientContact,
        objectives: draft.objectives,
        startDate: draft.startDate,
        endDate: draft.endDate,
      );
      if (!mounted) return;
      await _loadProjects();
      if (mounted && _error == null) {
        _showMessage('Research project created.');
      } else if (mounted) {
        _showMessage(
          'Project was created, but the refreshed list could not be loaded.',
          isError: true,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _copyProjectCode(Project project) async {
    try {
      await Clipboard.setData(ClipboardData(text: project.projectCode));
      if (mounted) _showMessage('Project access code copied.');
    } catch (error) {
      if (mounted) {
        _showMessage('Could not copy the project code: $error', isError: true);
      }
    }
  }

  Future<void> _shareProjectCode(Project project) async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'CMRG project access code',
          text:
              'CMRG Data Collect project access code: ${project.projectCode}\n'
              'Project: ${project.name}\n'
              'Workspace: ${widget.user.organizationName}\n'
              'This code identifies the project. An approved CMRG account and '
              'an explicit assignment are still required.',
        ),
      );
      if (mounted && result.status == ShareResultStatus.unavailable) {
        _showMessage('Sharing is unavailable. Use Copy access code instead.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not share the project code: $error', isError: true);
      }
    }
  }

  Future<void> _updateStatus(Project project, String status) async {
    try {
      final updated = await widget.api.updateProject(
        project.id,
        status: status,
      );
      if (!mounted) return;
      setState(() {
        _projects = _projects
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
      _showMessage('Project status updated.');
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    }
  }

  Future<void> _openQuestionnaires(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProjectQuestionnairesScreen(
          api: widget.api,
          project: project,
          user: widget.user,
        ),
      ),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Research projects'),
        actions: [
          IconButton(
            tooltip: 'Refresh projects',
            onPressed: _loading ? null : _loadProjects,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Text(
                    'Projects in ${widget.user.organizationName}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: _MessageBox(message: _error!, isError: true),
                  ),
                if (_loading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_projects.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No research projects are available in this workspace.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadProjects,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount: _projects.length,
                        itemBuilder: (context, index) => _ProjectCard(
                          project: _projects[index],
                          canManage: _canManage,
                          statuses: _statuses,
                          onCopyAccessCode: () =>
                              _copyProjectCode(_projects[index]),
                          onShareAccessCode: () =>
                              _shareProjectCode(_projects[index]),
                          onStatusChanged: (status) =>
                              _updateStatus(_projects[index], status),
                          onManageQuestionnaires: () =>
                              _openQuestionnaires(_projects[index]),
                        ),
                      ),
                    ),
                  ),
                if (!_loading && _hasMore)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: OutlinedButton.icon(
                      onPressed: _loadingMore
                          ? null
                          : () => _loadProjects(append: true),
                      icon: _loadingMore
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.expand_more),
                      label: Text(
                        _loadingMore ? 'Loading…' : 'Load more projects',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _canManage
          ? FloatingActionButton.extended(
              key: const Key('project-create'),
              onPressed: _creating ? null : _createProject,
              icon: const Icon(Icons.add),
              label: Text(_creating ? 'Creating…' : 'Create project'),
            )
          : null,
    );
  }
}

class ProjectQuestionnairesScreen extends StatefulWidget {
  const ProjectQuestionnairesScreen({
    super.key,
    required this.api,
    required this.project,
    required this.user,
  });

  final CmrgApi api;
  final Project project;
  final UserProfile user;

  @override
  State<ProjectQuestionnairesScreen> createState() =>
      _ProjectQuestionnairesScreenState();
}

class _ProjectQuestionnairesScreenState
    extends State<ProjectQuestionnairesScreen> {
  List<QuestionnaireVersion> _questionnaires = const [];
  List<ProjectEnumerator> _enumerators = const [];
  List<Assignment> _assignments = const [];
  List<QuestionnaireDraftRecord> _questionnaireDrafts = const [];
  String? _error;
  bool _loading = true;
  bool _busy = false;
  final _reviewNoteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadQuestionnaires();
  }

  @override
  void dispose() {
    _reviewNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadQuestionnaires({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final questionnaires = await widget.api.projectQuestionnaires(
        widget.project.id,
      );
      final enumerators = await widget.api.projectEnumerators(
        widget.project.id,
      );
      final assignments = await widget.api.assignments();
      final questionnaireDrafts = await widget.api.questionnaireDrafts();
      if (mounted) {
        setState(() {
          _questionnaires = questionnaires;
          _enumerators = enumerators;
          _assignments = assignments;
          _questionnaireDrafts = questionnaireDrafts
              .where((draft) => draft.projectId == widget.project.id)
              .toList(growable: false);
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted && showLoading) setState(() => _loading = false);
    }
  }

  Future<void> _createQuestionnaire() async {
    final draft = await showDialog<_QuestionnaireDraft>(
      context: context,
      builder: (_) => const _QuestionnaireBuilderDialog(),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final questionnaire = await widget.api.createQuestionnaire(
        projectId: widget.project.id,
        title: draft.title,
        schema: draft.schema,
      );
      await _loadQuestionnaires(showLoading: false);
      if (!mounted) return;
      _showMessage(
        'Saved ${questionnaire.title} as a draft. Submit it for independent review before publication.',
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importQuestionnaire() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Questionnaire spreadsheets',
          extensions: ['xlsx', 'xls', 'csv'],
        ),
      ],
    );
    if (file == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final length = await file.length();
      if (length <= 0) {
        throw const ApiException('The selected questionnaire file is empty.');
      }
      if (length > CmrgApi.maxQuestionnaireImportBytes) {
        throw const ApiException(
          'Questionnaire files must be 20 MB or smaller.',
        );
      }
      final bytes = await file.readAsBytes();
      if (bytes.length != length) {
        throw const ApiException(
          'The selected questionnaire changed while it was being read. Select it again.',
        );
      }
      final questionnaire = await widget.api.importQuestionnaire(
        projectId: widget.project.id,
        filename: file.name,
        bytes: bytes,
      );
      await _loadQuestionnaires(showLoading: false);
      if (!mounted) return;
      _showMessage(
        'Imported ${questionnaire.title} as a draft. Review and approve it before publication.',
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitQuestionnaireDraft(QuestionnaireDraftRecord draft) async {
    await _runDraftAction(
      () => widget.api.submitQuestionnaireDraft(draft.id),
      'Questionnaire submitted for independent review.',
    );
  }

  Future<void> _reviewQuestionnaireDraft(
    QuestionnaireDraftRecord draft, {
    bool requestChanges = false,
  }) async {
    final note = _reviewNoteController.text.trim();
    if (requestChanges && note.isEmpty) {
      _showMessage(
        'Add a review note before requesting changes.',
        isError: true,
      );
      return;
    }
    await _runDraftAction(
      () => widget.api.reviewQuestionnaireDraft(
        draft.id,
        requestChangesNote: requestChanges ? note : null,
      ),
      requestChanges
          ? 'Questionnaire returned to its author.'
          : 'Questionnaire approved for publication.',
    );
    if (mounted) _reviewNoteController.clear();
  }

  Future<void> _publishQuestionnaireDraft(
    QuestionnaireDraftRecord draft,
  ) async {
    await _runDraftAction(
      () => widget.api.publishQuestionnaireDraft(draft.id),
      'Approved questionnaire published. Existing assignments remain pinned to their versions.',
    );
  }

  Future<void> _runDraftAction(
    Future<QuestionnaireDraftRecord> Function() action,
    String successMessage,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await _loadQuestionnaires(showLoading: false);
      if (mounted) _showMessage(successMessage);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assignQuestionnaire(QuestionnaireVersion questionnaire) async {
    final draft = await showDialog<_AssignmentDraft>(
      context: context,
      builder: (_) => _AssignQuestionnaireDialog(enumerators: _enumerators),
    );
    if (draft == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.createAssignment(
        projectId: widget.project.id,
        formId: questionnaire.id,
        enumeratorId: draft.enumeratorId,
        targetCount: draft.targetCount,
        dueAt: draft.dueAt,
      );
      await _loadQuestionnaires(showLoading: false);
      if (mounted) {
        _showMessage(
          'Assigned ${questionnaire.title} to ${draft.enumeratorName}.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
        _showMessage(error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.name)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Questionnaire studio',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Create a basic questionnaire or import an XLSForm for ${widget.project.name}.',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const Key('questionnaire-create'),
                        onPressed: _busy ? null : _createQuestionnaire,
                        icon: const Icon(Icons.add),
                        label: const Text('Create questionnaire'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('questionnaire-import'),
                        onPressed: _busy ? null : _importQuestionnaire,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Import XLSForm / CSV'),
                      ),
                    ],
                  ),
                ),
                if (_busy)
                  const LinearProgressIndicator(minHeight: 2)
                else
                  const SizedBox(height: 2),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: _MessageBox(message: _error!, isError: true),
                  ),
                if (_loading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_questionnaires.isEmpty &&
                    _questionnaireDrafts.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No questionnaires are attached to this project yet.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadQuestionnaires,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount:
                            _questionnaires.length +
                            _questionnaireDrafts.length,
                        itemBuilder: (context, index) {
                          if (index >= _questionnaires.length) {
                            final draft =
                                _questionnaireDrafts[index -
                                    _questionnaires.length];
                            final canReview =
                                const {
                                  'supervisor',
                                  'research_manager',
                                  'org_admin',
                                  'platform_admin',
                                  'super_admin',
                                }.contains(widget.user.role) &&
                                draft.createdBy != widget.user.id;
                            final canPublish = const {
                              'research_manager',
                              'org_admin',
                              'platform_admin',
                              'super_admin',
                            }.contains(widget.user.role);
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      draft.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      'Draft #${draft.id} · ${draft.status.replaceAll('_', ' ')}',
                                    ),
                                    if (draft.reviewNote.isNotEmpty)
                                      Text('Review note: ${draft.reviewNote}'),
                                    if (draft.createdBy == widget.user.id &&
                                        const {
                                          'draft',
                                          'changes_requested',
                                        }.contains(draft.status))
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: OutlinedButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _submitQuestionnaireDraft(
                                                  draft,
                                                ),
                                          child: const Text(
                                            'Submit for review',
                                          ),
                                        ),
                                      ),
                                    if (draft.status == 'pending_review' &&
                                        canReview) ...[
                                      TextField(
                                        controller: _reviewNoteController,
                                        maxLength: 2000,
                                        decoration: const InputDecoration(
                                          labelText: 'Review note (required to request changes)',
                                        ),
                                      ),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          OutlinedButton(
                                            onPressed: _busy
                                                ? null
                                                : () =>
                                                      _reviewQuestionnaireDraft(
                                                        draft,
                                                        requestChanges: true,
                                                      ),
                                            child: const Text(
                                              'Request changes',
                                            ),
                                          ),
                                          FilledButton(
                                            onPressed: _busy
                                                ? null
                                                : () =>
                                                      _reviewQuestionnaireDraft(
                                                        draft,
                                                      ),
                                            child: const Text('Approve'),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (draft.status == 'approved' &&
                                        canPublish)
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: FilledButton(
                                          onPressed: _busy
                                              ? null
                                              : () =>
                                                    _publishQuestionnaireDraft(
                                                      draft,
                                                    ),
                                          child: const Text(
                                            'Publish approved questionnaire',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }
                          final questionnaire = _questionnaires[index];
                          final fields = questionnaire.schema['fields'] as List;
                          final assignments = _assignments
                              .where(
                                (assignment) =>
                                    assignment.projectId == widget.project.id &&
                                    assignment.formId == questionnaire.id,
                              )
                              .toList(growable: false);
                          return Card(
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ListTile(
                                    title: Text(questionnaire.title),
                                    subtitle: Text(
                                      'Version ${questionnaire.versionNumber} · ${fields.length} top-level questions',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            QuestionnairePreviewScreen(
                                              api: widget.api,
                                              formId: questionnaire.id,
                                              versionId:
                                                  questionnaire.versionId,
                                            ),
                                      ),
                                    ),
                                  ),
                                  ...assignments.map(
                                    (assignment) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        '${assignment.enumeratorName} · ${assignment.status} · target ${assignment.targetCount}',
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: OutlinedButton.icon(
                                      key: Key(
                                        'assign-questionnaire-${questionnaire.id}',
                                      ),
                                      onPressed: _busy || _enumerators.isEmpty
                                          ? null
                                          : () => _assignQuestionnaire(
                                              questionnaire,
                                            ),
                                      icon: const Icon(Icons.person_add_alt_1),
                                      label: const Text('Assign enumerator'),
                                    ),
                                  ),
                                  if (_enumerators.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Text(
                                        'No active enumerators are available in this workspace.',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Text(
                    'The visual builder supports basic flat question types. Imported XLSForms may contain features this client cannot collect yet; review before assignment.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssignmentDraft {
  const _AssignmentDraft({
    required this.enumeratorId,
    required this.enumeratorName,
    required this.targetCount,
    required this.dueAt,
  });

  final int enumeratorId;
  final String enumeratorName;
  final int targetCount;
  final DateTime? dueAt;
}

class _AssignQuestionnaireDialog extends StatefulWidget {
  const _AssignQuestionnaireDialog({required this.enumerators});

  final List<ProjectEnumerator> enumerators;

  @override
  State<_AssignQuestionnaireDialog> createState() =>
      _AssignQuestionnaireDialogState();
}

class _AssignQuestionnaireDialogState
    extends State<_AssignQuestionnaireDialog> {
  final _formKey = GlobalKey<FormState>();
  final _targetController = TextEditingController(text: '0');
  final _deadlineController = TextEditingController();
  int? _enumeratorId;

  @override
  void dispose() {
    _targetController.dispose();
    _deadlineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Assign questionnaire'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                key: const Key('assignment-enumerator'),
                initialValue: _enumeratorId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Enumerator'),
                items: widget.enumerators
                    .map(
                      (enumerator) => DropdownMenuItem(
                        value: enumerator.id,
                        child: Text(
                          '${enumerator.name} · ${enumerator.email}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(growable: false),
                validator: (value) =>
                    value == null ? 'Select an enumerator.' : null,
                onChanged: (value) => setState(() => _enumeratorId = value),
              ),
              TextFormField(
                key: const Key('assignment-target'),
                controller: _targetController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Interview target (0 = not set)',
                ),
                validator: (value) {
                  final count = int.tryParse(value ?? '');
                  if (count == null || count < 0 || count > 1000000) {
                    return 'Enter a whole number from 0 to 1,000,000.';
                  }
                  return null;
                },
              ),
              TextFormField(
                key: const Key('assignment-deadline'),
                controller: _deadlineController,
                decoration: const InputDecoration(
                  labelText: 'Deadline (ISO date-time with timezone, optional)',
                  hintText: '2026-11-30T12:00:00+01:00',
                ),
                validator: (value) {
                  final raw = value?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  if (!RegExp(r'(?:Z|[+-]\d{2}:\d{2})$').hasMatch(raw) ||
                      DateTime.tryParse(raw) == null) {
                    return 'Include a valid timezone, such as +01:00 or Z.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('assignment-create-submit'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final enumerator = widget.enumerators.firstWhere(
              (item) => item.id == _enumeratorId,
            );
            Navigator.pop(
              context,
              _AssignmentDraft(
                enumeratorId: enumerator.id,
                enumeratorName: enumerator.name,
                targetCount: int.parse(_targetController.text),
                dueAt: _deadlineController.text.trim().isEmpty
                    ? null
                    : DateTime.parse(_deadlineController.text.trim()).toUtc(),
              ),
            );
          },
          child: const Text('Assign'),
        ),
      ],
    );
  }
}

class _QuestionnaireDraft {
  const _QuestionnaireDraft({required this.title, required this.schema});

  final String title;
  final Map<String, dynamic> schema;
}

class _QuestionDraft {
  _QuestionDraft()
    : label = TextEditingController(),
      labelTranslations = TextEditingController(),
      hintTranslations = TextEditingController(),
      choices = TextEditingController(),
      choiceTranslations = TextEditingController(),
      hint = TextEditingController(),
      relevant = TextEditingController(),
      constraint = TextEditingController(),
      calculation = TextEditingController();

  final TextEditingController label;
  final TextEditingController labelTranslations;
  final TextEditingController hintTranslations;
  final TextEditingController choices;
  final TextEditingController choiceTranslations;
  final TextEditingController hint;
  final TextEditingController relevant;
  final TextEditingController constraint;
  final TextEditingController calculation;
  String sectionId = '';
  String type = 'text';
  bool required = true;
  bool showAdvanced = false;

  void dispose() {
    label.dispose();
    labelTranslations.dispose();
    hintTranslations.dispose();
    choices.dispose();
    choiceTranslations.dispose();
    hint.dispose();
    relevant.dispose();
    constraint.dispose();
    calculation.dispose();
  }
}

class _SectionDraft {
  _SectionDraft({required this.id, required this.label})
    : labelTranslations = TextEditingController(),
      relevant = TextEditingController();

  final String id;
  final TextEditingController label;
  final TextEditingController labelTranslations;
  final TextEditingController relevant;
  final TextEditingController repeatCount = TextEditingController();
  String type = 'group';
  String parentId = '';

  void dispose() {
    label.dispose();
    labelTranslations.dispose();
    relevant.dispose();
    repeatCount.dispose();
  }
}

class _QuestionnaireBuilderDialog extends StatefulWidget {
  const _QuestionnaireBuilderDialog();

  @override
  State<_QuestionnaireBuilderDialog> createState() =>
      _QuestionnaireBuilderDialogState();
}

class _QuestionnaireBuilderDialogState
    extends State<_QuestionnaireBuilderDialog> {
  static const _questionTypes = <String, String>{
    'text': 'Short text',
    'number': 'Number',
    'date': 'Date',
    'time': 'Time',
    'datetime': 'Date and time',
    'gps': 'GPS location',
    'select': 'Single choice',
    'select_multiple': 'Multiple choice',
    'photo': 'Photo',
    'audio': 'Audio recording',
    'note': 'Information text',
  };

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _defaultLanguageController = TextEditingController();
  final List<_QuestionDraft> _questions = [_QuestionDraft()];
  final _sectionTitleController = TextEditingController();
  final List<_SectionDraft> _sections = [];
  var _nextSectionId = 0;
  String? _sectionTitleError;

  @override
  void dispose() {
    _titleController.dispose();
    _defaultLanguageController.dispose();
    _sectionTitleController.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    for (final section in _sections) {
      section.dispose();
    }
    super.dispose();
  }

  bool get _hasChoiceQuestion =>
      _questions.any((question) => _isChoice(question.type));

  bool _isChoice(String type) => type == 'select' || type == 'select_multiple';

  void _moveQuestion(int oldIndex, int newIndex) {
    if (newIndex < 0 || newIndex >= _questions.length || oldIndex == newIndex) {
      return;
    }
    setState(() {
      final question = _questions.removeAt(oldIndex);
      _questions.insert(newIndex, question);
    });
  }

  void _addSection() {
    final label = _sectionTitleController.text.trim();
    if (label.isEmpty) {
      setState(() => _sectionTitleError = 'Enter a section title.');
      return;
    }
    setState(() {
      _sections.add(
        _SectionDraft(
          id: 'section_${_nextSectionId++}',
          label: TextEditingController(text: label),
        ),
      );
      _sectionTitleController.clear();
      _sectionTitleError = null;
    });
  }

  void _removeSection(_SectionDraft section) {
    setState(() {
      final replacementParent = section.parentId;
      _sections.remove(section);
      for (final question in _questions) {
        if (question.sectionId == section.id) question.sectionId = '';
      }
      for (final child in _sections) {
        if (child.parentId == section.id) child.parentId = replacementParent;
      }
      section.dispose();
    });
  }

  bool _isDescendantOf(_SectionDraft candidate, _SectionDraft ancestor) {
    var parentId = candidate.parentId;
    final visited = <String>{};
    while (parentId.isNotEmpty && visited.add(parentId)) {
      if (parentId == ancestor.id) return true;
      var parent = '';
      for (final section in _sections) {
        if (section.id == parentId) {
          parent = section.parentId;
          break;
        }
      }
      parentId = parent;
    }
    return false;
  }

  bool _sectionContainsQuestion(_SectionDraft section) {
    if (_questions.any((question) => question.sectionId == section.id)) {
      return true;
    }
    return _sections
        .where((candidate) => candidate.parentId == section.id)
        .any(_sectionContainsQuestion);
  }

  String? _validateChoices(String? value) {
    final lines = (value ?? '')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'Add at least one choice.';

    final values = <String>[];
    for (final line in lines) {
      final pieces = line.split('|');
      final label = pieces.first.trim();
      final choiceValue = pieces.length > 1
          ? pieces.sublist(1).join('|').trim()
          : _questionName(label, 1);
      if (label.isEmpty || choiceValue.isEmpty) {
        return 'Each choice needs a label and a stored value.';
      }
      values.add(choiceValue);
    }
    if (values.toSet().length != values.length) {
      return 'Stored choice values must be unique.';
    }
    return null;
  }

  String _questionName(String label, int index) {
    var value = label
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (value.isEmpty) value = 'question_$index';
    if (RegExp(r'^[0-9]').hasMatch(value)) value = 'question_$value';
    return value;
  }

  Map<String, String> _parseTranslations(String text) {
    final translations = <String, String>{};
    for (final line in text.split('\n')) {
      final separator = line.indexOf('|');
      if (separator <= 0) continue;
      final language = line.substring(0, separator).trim();
      final value = line.substring(separator + 1).trim();
      if (language.isNotEmpty && value.isNotEmpty) {
        translations[language] = value;
      }
    }
    return translations;
  }

  Map<String, Map<String, String>> _parseChoiceTranslations(String text) {
    final translations = <String, Map<String, String>>{};
    for (final line in text.split('\n')) {
      final pieces = line.split('|');
      if (pieces.length < 3) continue;
      final value = pieces.first.trim();
      final language = pieces[1].trim();
      final label = pieces.sublist(2).join('|').trim();
      if (value.isEmpty || language.isEmpty || label.isEmpty) continue;
      translations.putIfAbsent(value, () => {})[language] = label;
    }
    return translations;
  }

  Map<String, dynamic> _buildSchema() {
    final usedNames = <String>{};
    final fields = <Map<String, dynamic>>[];
    for (var index = 0; index < _questions.length; index++) {
      final question = _questions[index];
      final label = question.label.text.trim();
      var name = _questionName(label, index + 1);
      var suffix = 2;
      while (usedNames.contains(name)) {
        name = '${_questionName(label, index + 1)}_$suffix';
        suffix++;
      }
      usedNames.add(name);
      final field = <String, dynamic>{
        'name': name,
        'label': label,
        'type': question.type,
        'required': question.type != 'note' && question.required,
      };
      final hint = question.hint.text.trim();
      final relevant = question.relevant.text.trim();
      final constraint = question.constraint.text.trim();
      final calculation = question.calculation.text.trim();
      if (hint.isNotEmpty) field['hint'] = hint;
      final labelTranslations = _parseTranslations(
        question.labelTranslations.text,
      );
      final hintTranslations = _parseTranslations(
        question.hintTranslations.text,
      );
      if (labelTranslations.isNotEmpty) {
        field['label_translations'] = labelTranslations;
      }
      if (hintTranslations.isNotEmpty) {
        field['hint_translations'] = hintTranslations;
      }
      if (relevant.isNotEmpty) field['relevant'] = relevant;
      if (constraint.isNotEmpty) field['constraint'] = constraint;
      if (calculation.isNotEmpty) field['calculation'] = calculation;
      if (_isChoice(question.type)) {
        final choiceTranslations = _parseChoiceTranslations(
          question.choiceTranslations.text,
        );
        field['choices'] = question.choices.text
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .map((line) {
              final pieces = line.split('|');
              final choiceLabel = pieces.first.trim();
              final value = pieces.length > 1
                  ? pieces.sublist(1).join('|').trim()
                  : _questionName(choiceLabel, 1);
              return {
                'label': choiceLabel,
                'value': value,
                if (choiceTranslations[value]?.isNotEmpty == true)
                  'label_translations': choiceTranslations[value],
              };
            })
            .toList(growable: false);
      }
      fields.add(field);
    }

    final sectionsById = {for (final section in _sections) section.id: section};
    int firstQuestionIndex(_SectionDraft section) {
      final directIndexes = <int>[
        for (var index = 0; index < _questions.length; index++)
          if (_questions[index].sectionId == section.id) index,
      ];
      for (final child in _sections.where(
        (candidate) => candidate.parentId == section.id,
      )) {
        directIndexes.add(firstQuestionIndex(child));
      }
      directIndexes.removeWhere((index) => index < 0);
      return directIndexes.isEmpty
          ? -1
          : directIndexes.reduce((left, right) => left < right ? left : right);
    }

    Map<String, dynamic>? buildGroup(_SectionDraft section, int sectionIndex) {
      final memberIndexes = <int>[
        for (var index = 0; index < _questions.length; index++)
          if (_questions[index].sectionId == section.id) index,
      ];
      final children = _sections
          .asMap()
          .entries
          .where((entry) => entry.value.parentId == section.id)
          .map((entry) => buildGroup(entry.value, entry.key))
          .whereType<Map<String, dynamic>>()
          .toList();
      if (memberIndexes.isEmpty && children.isEmpty) return null;
      final label = section.label.text.trim();
      final baseName = _questionName(label, sectionIndex + 1);
      var name = baseName;
      var suffix = 2;
      while (usedNames.contains(name)) {
        name = '${baseName}_$suffix';
        suffix++;
      }
      usedNames.add(name);
      final childFields = [
        for (final index in memberIndexes)
          Map<String, dynamic>.from(fields[index])..['source_order'] = index,
      ];
      final childNodes =
          <({Map<String, dynamic> node, bool isGroup, int order})>[
            for (var index = 0; index < childFields.length; index++)
              (
                node: childFields[index],
                isGroup: false,
                order: childFields[index]['source_order'] as int,
              ),
            for (var index = 0; index < children.length; index++)
              (
                node: children[index],
                isGroup: true,
                order: children[index]['source_order'] as int,
              ),
          ];
      childNodes.sort((left, right) => left.order.compareTo(right.order));
      for (var index = 0; index < childNodes.length; index++) {
        childNodes[index].node['source_order'] = index;
      }
      final translations = _parseTranslations(section.labelTranslations.text);
      final relevant = section.relevant.text.trim();
      final group = <String, dynamic>{
        'name': name,
        'label': label,
        if (translations.isNotEmpty) 'label_translations': translations,
        if (relevant.isNotEmpty) 'relevant': relevant,
        'type': section.type,
        'fields': childFields,
        'groups': children,
        'source_order': firstQuestionIndex(section),
      };
      final repeatCount = section.repeatCount.text.trim();
      if (section.type == 'repeat' && repeatCount.isNotEmpty) {
        group['repeat_count'] = int.parse(repeatCount);
      }
      return group;
    }

    final groups =
        _sections
            .asMap()
            .entries
            .where(
              (entry) =>
                  !entry.value.parentId.isNotEmpty ||
                  !sectionsById.containsKey(entry.value.parentId),
            )
            .map((entry) => buildGroup(entry.value, entry.key))
            .whereType<Map<String, dynamic>>()
            .toList()
          ..sort(
            (left, right) => (left['source_order'] as int).compareTo(
              right['source_order'] as int,
            ),
          );
    final rootFields = <Map<String, dynamic>>[];
    for (var index = 0; index < fields.length; index++) {
      if (_questions[index].sectionId.isNotEmpty) continue;
      final field = fields[index];
      if (groups.isNotEmpty) field['source_order'] = index;
      rootFields.add(field);
    }
    if (rootFields.isNotEmpty && groups.isNotEmpty) {
      final rootNodes = <Map<String, dynamic>>[...rootFields, ...groups]
        ..sort((left, right) {
          return (left['source_order'] as int).compareTo(
            right['source_order'] as int,
          );
        });
      for (var index = 0; index < rootNodes.length; index++) {
        rootNodes[index]['source_order'] = index;
      }
    }
    return {
      'schema_version': 1,
      if (_defaultLanguageController.text.trim().isNotEmpty)
        'default_language': _defaultLanguageController.text.trim(),
      'fields': rootFields,
      'groups': groups,
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create questionnaire'),
      content: SizedBox(
        width: 620,
        height: MediaQuery.of(context).size.height * 0.62,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('questionnaire-title'),
                controller: _titleController,
                maxLength: 240,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (value) {
                  final title = value?.trim() ?? '';
                  return title.length < 2 || title.length > 240
                      ? 'Use 2 to 240 characters.'
                      : null;
                },
              ),
              TextFormField(
                key: const Key('questionnaire-default-language'),
                controller: _defaultLanguageController,
                decoration: const InputDecoration(
                  labelText: 'Default language (optional)',
                  hintText: 'en or English',
                ),
              ),
              const Text(
                'Create questions and nested sections or repeat groups. Translation fallback uses the default language, then the base label.',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  key: const Key('question-list'),
                  padding: EdgeInsets.zero,
                  findChildIndexCallback: (key) {
                    if (key is ObjectKey) {
                      final sectionIndex = _sections.indexWhere(
                        (section) => identical(section, key.value),
                      );
                      if (sectionIndex >= 0) return sectionIndex + 1;
                      final questionIndex = _questions.indexWhere(
                        (question) => identical(question, key.value),
                      );
                      return questionIndex < 0
                          ? null
                          : _sections.length + questionIndex + 1;
                    }
                    return null;
                  },
                  itemCount: _sections.length + _questions.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Card(
                        key: const Key('sections-editor'),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  key: const Key('section-add-label'),
                                  controller: _sectionTitleController,
                                  maxLength: 100,
                                  decoration: InputDecoration(
                                    labelText: 'New section title',
                                    errorText: _sectionTitleError,
                                  ),
                                  onChanged: (_) {
                                    if (_sectionTitleError != null) {
                                      setState(() => _sectionTitleError = null);
                                    }
                                  },
                                  onFieldSubmitted: (_) => _addSection(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                key: const Key('section-add'),
                                onPressed: _addSection,
                                child: const Text('Add section'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final sectionIndex = index - 1;
                    if (sectionIndex < _sections.length) {
                      final section = _sections[sectionIndex];
                      return Card(
                        key: ObjectKey(section),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              TextFormField(
                                key: Key('section-label-${section.id}'),
                                controller: section.label,
                                maxLength: 100,
                                decoration: const InputDecoration(
                                  labelText: 'Section title',
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (value) {
                                  final used = _sectionContainsQuestion(
                                    section,
                                  );
                                  return used && (value?.trim().isEmpty ?? true)
                                      ? 'Enter a section title.'
                                      : null;
                                },
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      key: Key('section-type-${section.id}'),
                                      initialValue: section.type,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Group type',
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'group',
                                          child: Text(
                                            'Section',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        DropdownMenuItem(
                                          value: 'repeat',
                                          child: Text(
                                            'Repeat group',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                      onChanged: (value) {
                                        if (value != null) {
                                          setState(() => section.type = value);
                                        }
                                      },
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    key: Key('section-remove-${section.id}'),
                                    tooltip: 'Remove section',
                                    onPressed: () => _removeSection(section),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                              DropdownButtonFormField<String>(
                                key: Key('section-parent-${section.id}'),
                                initialValue: section.parentId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Parent section',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('Top level'),
                                  ),
                                  ..._sections
                                      .where(
                                        (candidate) =>
                                            candidate.id != section.id &&
                                            !_isDescendantOf(
                                              candidate,
                                              section,
                                            ),
                                      )
                                      .map(
                                        (candidate) => DropdownMenuItem(
                                          value: candidate.id,
                                          child: Text(candidate.label.text),
                                        ),
                                      ),
                                ],
                                onChanged: (value) => setState(
                                  () => section.parentId = value ?? '',
                                ),
                              ),
                              TextFormField(
                                key: Key('section-translations-${section.id}'),
                                controller: section.labelTranslations,
                                minLines: 1,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Translated section labels',
                                  helperText: 'One per line: language | translated text.',
                                ),
                              ),
                              TextFormField(
                                key: Key('section-relevant-${section.id}'),
                                controller: section.relevant,
                                decoration: const InputDecoration(
                                  labelText: 'Show section when (relevant)',
                                  hintText: "\${consent} = 'yes'",
                                ),
                              ),
                              if (section.type == 'repeat')
                                TextFormField(
                                  key: Key(
                                    'section-repeat-count-${section.id}',
                                  ),
                                  controller: section.repeatCount,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Fixed repeat rows (optional)',
                                    helperText: 'Leave blank for enumerator-controlled rows; maximum 100.',
                                  ),
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty) return null;
                                    final count = int.tryParse(text);
                                    return count == null ||
                                            count < 0 ||
                                            count > 100
                                        ? 'Use a whole number from 0 to 100.'
                                        : null;
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    }
                    final questionIndex = index - _sections.length - 1;
                    final question = _questions[questionIndex];
                    return Card(
                      key: ObjectKey(question),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Question ${questionIndex + 1}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                IconButton(
                                  key: Key(
                                    'question-move-up-${questionIndex + 1}',
                                  ),
                                  tooltip:
                                      'Move question ${questionIndex + 1} up',
                                  onPressed: questionIndex == 0
                                      ? null
                                      : () => _moveQuestion(
                                          questionIndex,
                                          questionIndex - 1,
                                        ),
                                  icon: const Icon(Icons.arrow_upward),
                                ),
                                IconButton(
                                  key: Key(
                                    'question-move-down-${questionIndex + 1}',
                                  ),
                                  tooltip:
                                      'Move question ${questionIndex + 1} down',
                                  onPressed:
                                      questionIndex == _questions.length - 1
                                      ? null
                                      : () => _moveQuestion(
                                          questionIndex,
                                          questionIndex + 1,
                                        ),
                                  icon: const Icon(Icons.arrow_downward),
                                ),
                                if (_questions.length > 1)
                                  IconButton(
                                    tooltip:
                                        'Remove question ${questionIndex + 1}',
                                    onPressed: () {
                                      setState(() {
                                        _questions
                                            .removeAt(questionIndex)
                                            .dispose();
                                      });
                                    },
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                              ],
                            ),
                            if (_sections.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  ChoiceChip(
                                    key: Key(
                                      'question-section-none-${questionIndex + 1}',
                                    ),
                                    label: const Text('No section'),
                                    selected: question.sectionId.isEmpty,
                                    onSelected: (_) =>
                                        setState(() => question.sectionId = ''),
                                  ),
                                  ..._sections.map(
                                    (section) => ChoiceChip(
                                      key: Key(
                                        'question-section-${questionIndex + 1}-${section.id}',
                                      ),
                                      label: Text(section.label.text),
                                      selected:
                                          question.sectionId == section.id,
                                      onSelected: (_) => setState(
                                        () => question.sectionId = section.id,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            TextFormField(
                              key: Key('question-label-${questionIndex + 1}'),
                              controller: question.label,
                              maxLength: 500,
                              decoration: const InputDecoration(
                                labelText: 'Question label',
                              ),
                              validator: (value) =>
                                  value?.trim().isNotEmpty == true
                                  ? null
                                  : 'Enter a question label.',
                            ),
                            DropdownButtonFormField<String>(
                              key: Key('question-type-${questionIndex + 1}'),
                              initialValue: question.type,
                              decoration: const InputDecoration(
                                labelText: 'Question type',
                              ),
                              items: _questionTypes.entries
                                  .map(
                                    (entry) => DropdownMenuItem(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => question.type = value);
                                }
                              },
                            ),
                            if (_isChoice(question.type))
                              TextFormField(
                                key: Key(
                                  'question-choices-${questionIndex + 1}',
                                ),
                                controller: question.choices,
                                minLines: 2,
                                maxLines: 5,
                                decoration: const InputDecoration(
                                  labelText: 'Choices',
                                  helperText: 'One choice per line. Optional format: Label | stored_value',
                                ),
                                validator: _validateChoices,
                              ),
                            if (_isChoice(question.type))
                              TextFormField(
                                key: Key(
                                  'question-choice-translations-${questionIndex + 1}',
                                ),
                                controller: question.choiceTranslations,
                                minLines: 1,
                                maxLines: 4,
                                decoration: const InputDecoration(
                                  labelText: 'Translated choice labels',
                                  helperText: 'One per line: stored_value | language | translated label.',
                                ),
                              ),
                            TextButton(
                              onPressed: () => setState(
                                () => question.showAdvanced =
                                    !question.showAdvanced,
                              ),
                              child: Text(
                                question.showAdvanced
                                    ? 'Hide logic and validation'
                                    : 'Show logic and validation',
                              ),
                            ),
                            if (question.showAdvanced)
                              Column(
                                children: [
                                  TextFormField(
                                    key: Key(
                                      'question-hint-${questionIndex + 1}',
                                    ),
                                    controller: question.hint,
                                    maxLength: 500,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Hint / interviewer instruction',
                                    ),
                                  ),
                                  TextFormField(
                                    key: Key(
                                      'question-label-translations-${questionIndex + 1}',
                                    ),
                                    controller: question.labelTranslations,
                                    minLines: 1,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Translated question labels',
                                      helperText: 'One per line: language | translated text.',
                                    ),
                                  ),
                                  TextFormField(
                                    key: Key(
                                      'question-hint-translations-${questionIndex + 1}',
                                    ),
                                    controller: question.hintTranslations,
                                    minLines: 1,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                      labelText: 'Translated hints',
                                      helperText: 'One per line: language | translated text.',
                                    ),
                                  ),
                                  TextFormField(
                                    key: Key(
                                      'question-relevant-${questionIndex + 1}',
                                    ),
                                    controller: question.relevant,
                                    decoration: const InputDecoration(
                                      labelText: 'Show when (relevant)',
                                      hintText: "\${consent} = 'yes'",
                                    ),
                                  ),
                                  TextFormField(
                                    key: Key(
                                      'question-constraint-${questionIndex + 1}',
                                    ),
                                    controller: question.constraint,
                                    decoration: const InputDecoration(
                                      labelText: 'Constraint expression',
                                      hintText: '. >= 18',
                                    ),
                                  ),
                                  TextFormField(
                                    key: Key(
                                      'question-calculation-${questionIndex + 1}',
                                    ),
                                    controller: question.calculation,
                                    decoration: const InputDecoration(
                                      labelText: 'Calculation expression',
                                      hintText: '\${quantity} * \${unit_price}',
                                    ),
                                  ),
                                ],
                              ),
                            if (question.type != 'note')
                              CheckboxListTile(
                                key: Key(
                                  'question-required-${questionIndex + 1}',
                                ),
                                contentPadding: EdgeInsets.zero,
                                value: question.required,
                                title: const Text('Required'),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                onChanged: (value) => setState(
                                  () => question.required = value ?? false,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('question-add'),
                  onPressed: _questions.length >= 100
                      ? null
                      : () => setState(() => _questions.add(_QuestionDraft())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add question'),
                ),
              ),
              if (_hasChoiceQuestion)
                const Text(
                  'Choice stored values are generated from labels unless you enter them explicitly.',
                  style: TextStyle(fontSize: 12),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('questionnaire-create-submit'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(
                context,
                _QuestionnaireDraft(
                  title: _titleController.text.trim(),
                  schema: _buildSchema(),
                ),
              );
            }
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class QuestionnairePreviewScreen extends StatefulWidget {
  const QuestionnairePreviewScreen({
    super.key,
    required this.api,
    required this.formId,
    required this.versionId,
    this.assignmentId,
    this.userId,
    this.draftStore,
    this.offlineCollectionStore,
    this.submissionOutbox,
    this.mediaOutbox,
    this.submissionSyncService,
  });

  final CmrgApi api;
  final int formId;
  final int versionId;
  final int? assignmentId;
  final int? userId;
  final InterviewDraftStore? draftStore;
  final OfflineCollectionStore? offlineCollectionStore;
  final SubmissionOutboxStore? submissionOutbox;
  final OfflineMediaOutboxStore? mediaOutbox;
  final SubmissionSyncService? submissionSyncService;

  @override
  State<QuestionnairePreviewScreen> createState() =>
      _QuestionnairePreviewScreenState();
}

class _QuestionnairePreviewScreenState extends State<QuestionnairePreviewScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  late Future<QuestionnaireVersion> _questionnaire;
  final Map<String, Object?> _answers = {};
  final Map<String, TextEditingController> _controllers = {};
  late InterviewTimingClock _timingClock;
  bool _lifecyclePaused = false;
  final List<InterviewTimingEvent> _timingEvents = [];
  final Set<String> _answerActivityKeys = {};
  Timer? _timingCheckpointTimer;
  late String _instanceId;
  InterviewDraftStore? _draftStore;
  Future<void> _draftWriteQueue = Future<void>.value();
  bool _submitting = false;
  bool _draftRestored = false;
  bool _draftRestorationComplete = false;
  String? _draftStatus;
  String? _offlineCacheNotice;
  String? _error;
  String? _receipt;
  bool _openedFromOfflineCache = false;
  bool _submissionQueued = false;
  bool _capturingLocation = false;
  bool _pickingMedia = false;
  final Map<String, bool> _audioConsentConfirmed = {};
  final Map<String, String> _audioRecordingKeys = {};
  AudioRecorder? _audioRecorder;
  StreamSubscription<Uint8List>? _audioStreamSubscription;
  AudioPlayer? _audioPlayer;
  StreamSubscription<void>? _audioPlaybackCompletion;
  Timer? _audioFlushTimer;
  BytesBuilder _audioPendingBytes = BytesBuilder(copy: false);
  String? _activeAudioQuestion;
  String? _playingAudioQuestion;
  int _audioNextChunkIndex = 0;
  int _audioPersistedBytes = 0;
  int _audioInFlightBytes = 0;
  bool _audioRecording = false;
  bool _audioPaused = false;
  bool _audioBusy = false;
  bool _audioFlushInProgress = false;
  bool _audioStorageFailed = false;
  Completer<void>? _audioFlushCompletion;
  Position? _capturedPosition;
  final Map<String, bool> _photoConsentConfirmed = {};
  final Map<String, String> _photoFileNames = {};
  final Map<String, QueuedOfflineMediaStatus> _mediaUploadStatuses = {};
  final Map<String, Future<QueuedOfflineMedia?>> _photoPreviewFutures = {};
  bool _runtimeInitialized = false;
  final Map<String, String> _repeatErrors = {};
  String? _runtimeExpressionError;
  String? _selectedLanguage;

  static const _supportedTypes = {
    'text',
    'number',
    'gps',
    'date',
    'time',
    'datetime',
    'select',
    'select_multiple',
    'photo',
    'audio',
    'note',
  };

  String _localizedText(
    Map<String, dynamic> node,
    String key,
    Map<String, dynamic> schema,
  ) {
    final fallback = node[key] as String? ?? '';
    final translations = node['${key}_translations'];
    if (_selectedLanguage != null && translations is Map) {
      final translated = translations[_selectedLanguage!];
      if (translated is String && translated.trim().isNotEmpty) {
        return translated;
      }
    }
    final defaultLanguage = schema['default_language'];
    if (defaultLanguage is String && translations is Map) {
      final translated = translations[defaultLanguage];
      if (translated is String && translated.trim().isNotEmpty) {
        return translated;
      }
    }
    return fallback;
  }

  Set<String> _availableLanguages(Map<String, dynamic> schema) {
    final languages = <String>{};
    void walk(List? fields, List? groups) {
      for (final raw in fields ?? const []) {
        if (raw is Map) {
          for (final key in const ['label_translations', 'hint_translations']) {
            final translations = raw[key];
            if (translations is Map) {
              languages.addAll(translations.keys.whereType<String>());
            }
          }
          for (final rawChoice in (raw['choices'] as List? ?? const [])) {
            if (rawChoice is Map && rawChoice['label_translations'] is Map) {
              languages.addAll(
                (rawChoice['label_translations'] as Map).keys
                    .whereType<String>(),
              );
            }
          }
        }
      }
      for (final raw in groups ?? const []) {
        if (raw is Map) {
          final translations = raw['label_translations'];
          if (translations is Map) {
            languages.addAll(translations.keys.whereType<String>());
          }
          walk(raw['fields'] as List?, raw['groups'] as List?);
        }
      }
    }

    walk(schema['fields'] as List?, schema['groups'] as List?);
    final defaultLanguage = schema['default_language'];
    if (defaultLanguage is String && defaultLanguage.trim().isNotEmpty) {
      languages.add(defaultLanguage);
    }
    return languages;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audioPlayer = AudioPlayer();
    _audioPlaybackCompletion = _audioPlayer!.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingAudioQuestion = null);
    });
    final startedAt = DateTime.now().toUtc();
    _timingClock = InterviewTimingClock(startedAt: startedAt);
    _instanceId = _newInstanceId();
    _recordTimingEvent('questionnaire_opened', occurredAt: startedAt);
    _recordTimingEvent('interview_started', occurredAt: startedAt);
    _timingCheckpointTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _queueDraftSave(),
    );
    _draftStore = kIsWeb ? null : widget.draftStore;
    _questionnaire = _loadQuestionnaireAndDraft();
  }

  String _newTimingEventId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  InterviewTimingEvent _newTimingEvent(
    String eventType, {
    DateTime? occurredAt,
    String? context,
  }) => InterviewTimingEvent(
    eventId: _newTimingEventId(),
    eventType: eventType,
    occurredAt: (occurredAt ?? DateTime.now()).toUtc(),
    context: context,
  );

  void _recordTimingEvent(
    String eventType, {
    DateTime? occurredAt,
    String? context,
  }) {
    _timingEvents.add(
      _newTimingEvent(eventType, occurredAt: occurredAt, context: context),
    );
  }

  int _activeDurationAt(DateTime at) {
    return _timingClock.activeSecondsAt(at);
  }

  int _elapsedDurationAt(DateTime at) => _timingClock.elapsedSecondsAt(at);

  int get _pauseCount => _timingEvents
      .where(
        (event) => const {
          'interview_paused',
          'app_backgrounded',
        }.contains(event.eventType),
      )
      .length;

  void _pauseInterview(String eventType) {
    if (_timingClock.isPaused || _receipt != null) return;
    final now = DateTime.now().toUtc();
    if (!_timingClock.pause(now)) return;
    _recordTimingEvent(eventType, occurredAt: now);
    unawaited(_saveDraft());
    if (mounted) setState(() {});
  }

  void _resumeInterview(String eventType) {
    if (!_timingClock.isPaused || _receipt != null) return;
    final now = DateTime.now().toUtc();
    if (!_timingClock.resume(now)) return;
    _recordTimingEvent(eventType, occurredAt: now);
    _lifecyclePaused = false;
    unawaited(_saveDraft());
    if (mounted) setState(() {});
  }

  InterviewDraftKey? get _draftKey {
    final assignmentId = widget.assignmentId;
    final userId = widget.userId;
    if (_draftStore == null || assignmentId == null || userId == null) {
      return null;
    }
    return InterviewDraftKey(
      userId: userId,
      assignmentId: assignmentId,
      formId: widget.formId,
      versionId: widget.versionId,
    );
  }

  Future<QuestionnaireVersion> _loadQuestionnaireAndDraft() async {
    final key = _draftKey;
    late final QuestionnaireVersion questionnaire;
    try {
      questionnaire = await widget.api.assignedQuestionnaire(
        widget.formId,
        widget.versionId,
      );
      if (key != null && widget.offlineCollectionStore != null) {
        try {
          await widget.offlineCollectionStore!.writeQuestionnaire(
            userId: key.userId,
            assignmentId: key.assignmentId,
            questionnaire: questionnaire,
          );
        } catch (error) {
          _offlineCacheNotice =
              'Questionnaire opened online but could not be saved for offline use: $error';
        }
      }
    } on ApiException catch (error) {
      if (!error.isConnectivityFailure ||
          key == null ||
          widget.offlineCollectionStore == null) {
        rethrow;
      }
      final cached = await widget.offlineCollectionStore!.readQuestionnaire(
        userId: key.userId,
        assignmentId: key.assignmentId,
        formId: key.formId,
        versionId: key.versionId,
      );
      if (cached == null) {
        throw ApiException(
          '${error.message} No saved copy of this pinned questionnaire is available; connect and open it before collecting offline.',
          isConnectivityFailure: true,
        );
      }
      _openedFromOfflineCache = true;
      questionnaire = cached;
    }

    if (key == null) {
      _draftRestorationComplete = true;
      return questionnaire;
    }

    final draft = await _draftStore!.read(key);
    if (draft != null) {
      _answers.addAll(draft.answers);
      _instanceId = draft.instanceId;
      _timingClock = InterviewTimingClock(
        startedAt: draft.startedAt,
        accumulatedActiveSeconds: draft.activeDurationSeconds,
        paused: true,
      );
      _timingEvents
        ..clear()
        ..addAll(draft.timingEvents);
      _answerActivityKeys.addAll(
        draft.timingEvents
            .where(
              (event) =>
                  event.eventType == 'answer_activity' && event.context != null,
            )
            .map((event) => event.context!),
      );
      _recordTimingEvent('draft_recovered');
      for (final entry in draft.answers.entries) {
        if (entry.value is String) {
          _controllerFor(entry.key).text = entry.value as String;
        }
        if (entry.value is Map &&
            (entry.value as Map)['consent_confirmed'] == true) {
          _photoConsentConfirmed[entry.key] = true;
          _audioConsentConfirmed[entry.key] = true;
        }
        if (entry.value is Map &&
            (entry.value as Map)['offline_recording_id'] is String) {
          _audioRecordingKeys[entry.key] =
              (entry.value as Map)['offline_recording_id'] as String;
        }
      }
      _draftRestored = true;
    }
    _draftRestorationComplete = true;
    return questionnaire;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_pauseAudioCapture());
      if (!_timingClock.isPaused) {
        _lifecyclePaused = true;
        _pauseInterview('app_backgrounded');
      }
      unawaited(_saveDraft());
    } else if (state == AppLifecycleState.resumed && _submissionQueued) {
      unawaited(_retryQueuedSubmission());
      if (_lifecyclePaused) _resumeInterview('app_resumed');
    } else if (state == AppLifecycleState.resumed && _lifecyclePaused) {
      _resumeInterview('app_resumed');
    }
  }

  Future<void> _retryQueuedSubmission() async {
    final service = widget.submissionSyncService;
    final userId = widget.userId;
    if (service == null || userId == null || !_submissionQueued) return;
    try {
      final result = await service.synchronize(userId);
      await _refreshMediaUploadStatuses();
      if (!mounted) return;
      final receiptId = result.acceptedReceipts[_instanceId];
      final failure = result.failuresByInstance[_instanceId];
      if (receiptId != null) {
        setState(() {
          _submissionQueued = false;
          _receipt = 'Interview submitted. Receipt #$receiptId.';
        });
      } else if (result.needsAttentionInstances.contains(_instanceId)) {
        setState(() {
          _submissionQueued = false;
          _receipt =
              'Interview saved in the encrypted queue, but the server rejected it: $failure. Do not edit or resubmit this interview; contact a supervisor.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Submission sync failed: $error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timingCheckpointTimer?.cancel();
    _audioFlushTimer?.cancel();
    unawaited(_disposeAudioCapture());
    unawaited(_audioPlaybackCompletion?.cancel());
    unawaited(_audioPlayer?.dispose());
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _disposeAudioCapture() async {
    await _pauseAudioCapture();
    await _audioStreamSubscription?.cancel();
    await _audioRecorder?.dispose();
  }

  Future<void> _saveDraft() {
    final key = _draftKey;
    if (key == null ||
        !_draftRestorationComplete ||
        _submitting ||
        _receipt != null) {
      return Future<void>.value();
    }
    final draft = InterviewDraft(
      formId: widget.formId,
      versionId: widget.versionId,
      assignmentId: key.assignmentId,
      instanceId: _instanceId,
      startedAt: _timingClock.startedAt,
      activeDurationSeconds: _activeDurationAt(DateTime.now().toUtc()),
      isPaused: _timingClock.isPaused,
      timingEvents: List.unmodifiable(_timingEvents),
      answers: _answerSnapshot(),
    );
    _draftWriteQueue = _draftWriteQueue.then((_) async {
      try {
        await _draftStore!.write(key, draft);
        if (mounted) {
          setState(
            () => _draftStatus = 'Draft saved in secure device storage.',
          );
        }
      } catch (error) {
        if (mounted) {
          setState(() => _draftStatus = 'Draft save failed: $error');
        }
      }
    });
    return _draftWriteQueue;
  }

  Future<bool> _writeDraftSnapshot(Map<String, Object?> answers) async {
    final key = _draftKey;
    if (key == null || !_draftRestorationComplete) return false;
    final draft = InterviewDraft(
      formId: widget.formId,
      versionId: widget.versionId,
      assignmentId: key.assignmentId,
      instanceId: _instanceId,
      startedAt: _timingClock.startedAt,
      activeDurationSeconds: _activeDurationAt(DateTime.now().toUtc()),
      isPaused: _timingClock.isPaused,
      timingEvents: List.unmodifiable(_timingEvents),
      answers: {
        for (final entry in answers.entries)
          entry.key: _copyAnswerValue(entry.value),
      },
    );
    try {
      await _draftWriteQueue;
      await _draftStore!.write(key, draft);
      if (mounted) {
        setState(() => _draftStatus = 'Draft saved in secure device storage.');
      }
      return true;
    } catch (error) {
      if (mounted) setState(() => _draftStatus = 'Draft save failed: $error');
      return false;
    }
  }

  void _queueDraftSave() {
    if (_draftKey == null || _submitting || _receipt != null) return;
    unawaited(_saveDraft());
  }

  Map<String, Object?> _answerSnapshot() => {
    for (final entry in _answers.entries)
      entry.key: _copyAnswerValue(entry.value),
  };

  Object? _copyAnswerValue(Object? value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          if (entry.key is String)
            entry.key as String: _copyAnswerValue(entry.value),
      };
    }
    if (value is List) {
      return value.map(_copyAnswerValue).toList(growable: true);
    }
    return value;
  }

  Future<Position> _readCurrentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Enable location services and try again.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw StateError('Location permission was denied.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is blocked. Enable it in the device settings.',
      );
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw StateError('The device has not granted location access.');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        timeLimit: Duration(seconds: 25),
      ),
    );
  }

  Future<void> _captureLocation() async {
    setState(() {
      _capturingLocation = true;
      _capturedPosition = null;
      _error = null;
    });
    try {
      final position = await _readCurrentPosition();
      if (!mounted) return;
      setState(() => _capturedPosition = position);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not capture GPS: $error');
    } finally {
      if (mounted) setState(() => _capturingLocation = false);
    }
  }

  Future<void> _pickPhoto(
    String name,
    FormFieldState<Map<String, Object?>> state,
  ) async {
    final consentConfirmed =
        _photoConsentConfirmed[name] == true ||
        state.value?['consent_confirmed'] == true;
    if (!consentConfirmed) {
      setState(
        () =>
            _error = 'Confirm study-protocol consent before capturing a photo.',
      );
      return;
    }

    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a study photo'),
        content: const Text(
          'Only photograph when permitted by the approved study consent protocol. Photos are stored encrypted on this device until the interview is acknowledged by the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            child: const Text('Choose photo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            child: const Text('Take photo'),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;

    setState(() {
      _pickingMedia = true;
      _error = null;
    });
    XFile? selectedFile;
    try {
      selectedFile = await ImagePicker().pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 2560,
        maxHeight: 2560,
      );
      if (selectedFile == null) return;

      final expectedLength = await selectedFile.length();
      if (expectedLength <= 0 || expectedLength > CmrgApi.maxMediaUploadBytes) {
        throw const ApiException(
          'Photos must be non-empty and 50 MB or smaller.',
        );
      }
      final bytes = await selectedFile.readAsBytes();
      if (bytes.length != expectedLength) {
        throw const ApiException(
          'The selected photo changed while it was being read. Select it again.',
        );
      }
      final contentType = _photoContentType(selectedFile.name, bytes);
      final userId = widget.userId;
      final mediaOutbox = widget.mediaOutbox;
      if (userId == null || mediaOutbox == null) {
        throw const ApiException(
          'Encrypted photo storage is unavailable for this interview.',
        );
      }
      final queuedMedia = await mediaOutbox.enqueue(
        userId: userId,
        instanceId: _instanceId,
        mediaKey: _newMediaKey(),
        questionName: name,
        fileName: selectedFile.name,
        contentType: contentType,
        bytes: bytes,
      );
      final previousMediaKey = state.value?['offline_media_id'];
      final answer = <String, Object?>{
        'offline_media_id': queuedMedia.mediaKey,
        'consent_confirmed': true,
        'consent_confirmed_at': DateTime.now().toUtc().toIso8601String(),
      };
      final updatedAnswers = _answerSnapshot()..[name] = answer;
      if (!await _writeDraftSnapshot(updatedAnswers)) {
        await mediaOutbox.deleteMedia(
          userId: userId,
          mediaKey: queuedMedia.mediaKey,
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _photoConsentConfirmed[name] = true;
        _photoFileNames[name] = queuedMedia.fileName;
        _answers[name] = answer;
      });
      _photoPreviewFutures[queuedMedia.mediaKey] = Future.value(queuedMedia);
      state.didChange(answer);
      if (previousMediaKey is String) {
        _photoPreviewFutures.remove(previousMediaKey);
        _mediaUploadStatuses.remove(previousMediaKey);
      }
      if (previousMediaKey is String) {
        try {
          await mediaOutbox.deleteMedia(
            userId: userId,
            mediaKey: previousMediaKey,
          );
        } catch (error) {
          if (mounted) {
            setState(
              () =>
                  _error = 'Photo saved, but old media cleanup failed: $error',
            );
          }
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save photo securely: $error');
      }
    } finally {
      if (selectedFile != null) {
        try {
          await cleanupPickedMedia(selectedFile.path);
        } catch (error) {
          if (mounted) {
            setState(() {
              _error =
                  'Photo is in the encrypted queue, but its temporary picker copy could not be removed: $error';
            });
          }
        }
      }
      if (mounted) setState(() => _pickingMedia = false);
    }
  }

  String _photoContentType(String fileName, List<int> bytes) {
    final extension = fileName.split('.').last.toLowerCase();
    final isJpeg = extension == 'jpg' || extension == 'jpeg';
    if (isJpeg &&
        bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (extension == 'png' &&
        bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return 'image/png';
    }
    if (extension == 'webp' &&
        bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    throw const ApiException('Choose a valid JPEG, PNG, or WebP photo.');
  }

  String _newMediaKey() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> _removePhoto(
    String name,
    FormFieldState<Map<String, Object?>> state,
  ) async {
    final mediaKey = state.value?['offline_media_id'];
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    final updatedAnswers = _answerSnapshot()..remove(name);
    if (!await _writeDraftSnapshot(updatedAnswers) || !mounted) return;
    setState(() {
      _answers.remove(name);
      _photoFileNames.remove(name);
      _photoConsentConfirmed[name] = false;
    });
    state.didChange(null);
    if (mediaKey is String) {
      _photoPreviewFutures.remove(mediaKey);
      _mediaUploadStatuses.remove(mediaKey);
    }
    try {
      if (mediaKey is String && userId != null && mediaOutbox != null) {
        await mediaOutbox.deleteMedia(userId: userId, mediaKey: mediaKey);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              'Photo was removed from the draft, but encrypted media cleanup failed: $error';
        });
      }
    }
  }

  Future<void> _startAudioCapture(
    String name,
    FormFieldState<Map<String, Object?>> state,
  ) async {
    if (_audioConsentConfirmed[name] != true &&
        state.value?['consent_confirmed'] != true) {
      setState(
        () => _error =
            'Confirm study-protocol consent before recording interview audio.',
      );
      return;
    }
    if (_activeAudioQuestion != null && _activeAudioQuestion != name) {
      setState(() => _error = 'Finish or pause the current audio recording.');
      return;
    }
    final recorder = _audioRecorder ??= AudioRecorder();
    setState(() {
      _audioBusy = true;
      _error = null;
    });
    try {
      if (await recorder.isPaused()) {
        await recorder.resume();
        _beginAudioFlushTimer();
        if (mounted) {
          setState(() {
            _audioRecording = true;
            _audioPaused = false;
          });
        }
        return;
      }

      final userId = widget.userId;
      final mediaOutbox = widget.mediaOutbox;
      if (userId == null || mediaOutbox == null) {
        throw const ApiException(
          'Encrypted audio storage is unavailable for this interview.',
        );
      }
      if (!await recorder.hasPermission()) {
        throw const ApiException(
          'Microphone permission was not granted. Enable it in device settings to record audio.',
        );
      }
      if (!await recorder.isEncoderSupported(AudioEncoder.aacLc)) {
        throw const ApiException(
          'This device does not support secure streaming audio capture.',
        );
      }
      final savedRecordingKey = state.value?['offline_recording_id'];
      final recordingKey =
          _audioRecordingKeys[name] ??
          (savedRecordingKey is String ? savedRecordingKey : _newMediaKey());
      final chunks = await mediaOutbox.readRecordingChunks(
        userId: userId,
        instanceId: _instanceId,
        questionName: name,
      );
      final savedBytes = chunks.fold<int>(
        0,
        (total, chunk) => total + chunk.length,
      );
      if (savedBytes >= maxAudioPayloadBytes) {
        throw const ApiException(
          'This audio recording reached the 25 MB limit. Save or remove it before continuing.',
        );
      }
      final consentConfirmedAt =
          state.value?['consent_confirmed_at'] as String? ??
          DateTime.now().toUtc().toIso8601String();
      final recordingAnswer = <String, Object?>{
        'offline_recording_id': recordingKey,
        'consent_confirmed': true,
        'consent_confirmed_at': consentConfirmedAt,
      };
      final updatedAnswers = _answerSnapshot()..[name] = recordingAnswer;
      if (!await _writeDraftSnapshot(updatedAnswers)) return;

      _audioRecordingKeys[name] = recordingKey;
      _audioNextChunkIndex = chunks.length;
      _audioPersistedBytes = savedBytes;
      _audioInFlightBytes = 0;
      _audioPendingBytes = BytesBuilder(copy: false);
      _audioStorageFailed = false;
      _activeAudioQuestion = name;
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: audioBitRate,
          sampleRate: audioSampleRate,
          numChannels: audioChannels,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );
      _audioStreamSubscription = stream.listen(
        (bytes) => _receiveAudioChunk(name, bytes),
        onError: (Object error) {
          if (mounted) {
            setState(
              () => _error = 'Audio recording stopped unexpectedly: $error',
            );
          }
          unawaited(_pauseAudioCapture());
        },
      );
      _beginAudioFlushTimer();
      if (mounted) {
        setState(() {
          _answers[name] = recordingAnswer;
          _audioRecording = true;
          _audioPaused = false;
        });
      }
      state.didChange(recordingAnswer);
    } catch (error) {
      if (_activeAudioQuestion == name &&
          !await recorder.isRecording().catchError((_) => false)) {
        _activeAudioQuestion = null;
        _audioFlushTimer?.cancel();
      }
      if (mounted) {
        setState(() => _error = 'Could not start audio recording: $error');
      }
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  void _beginAudioFlushTimer() {
    _audioFlushTimer?.cancel();
    _audioFlushTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_flushAudioPending());
      if (mounted && _audioRecording) setState(() {});
    });
  }

  void _receiveAudioChunk(String name, Uint8List bytes) {
    if (_activeAudioQuestion != name ||
        bytes.isEmpty ||
        _audioPendingBytes.length +
                _audioPersistedBytes +
                _audioInFlightBytes +
                bytes.length >
            maxAudioPayloadBytes) {
      if (_activeAudioQuestion == name) {
        if (mounted) {
          setState(
            () => _error = 'The 25 MB audio limit was reached. Stop and save the current recording.',
          );
        }
        unawaited(_pauseAudioCapture());
      }
      return;
    }
    _audioPendingBytes.add(bytes);
    if (_audioPendingBytes.length >= 32 * 1024) {
      unawaited(_flushAudioPending());
    }
  }

  Future<void> _pauseRecorderAfterStorageFailure() async {
    final recorder = _audioRecorder;
    if (recorder == null) return;
    try {
      if (await recorder.isRecording() && !await recorder.isPaused()) {
        await recorder.pause();
      }
      if (mounted) {
        setState(() {
          _audioRecording = false;
          _audioPaused = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Audio could not be paused safely: $error');
      }
    }
  }

  Future<void> _flushAudioPending() async {
    if (_audioFlushInProgress) {
      await _audioFlushCompletion?.future;
      return;
    }
    if (_audioPendingBytes.length == 0) return;
    final name = _activeAudioQuestion;
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    if (name == null || userId == null || mediaOutbox == null) return;
    _audioFlushInProgress = true;
    final completion = Completer<void>();
    _audioFlushCompletion = completion;
    final bytes = _audioPendingBytes.takeBytes();
    _audioInFlightBytes = bytes.length;
    try {
      await mediaOutbox.saveRecordingChunk(
        userId: userId,
        instanceId: _instanceId,
        questionName: name,
        chunkIndex: _audioNextChunkIndex,
        bytes: bytes,
      );
      _audioNextChunkIndex++;
      _audioPersistedBytes += bytes.length;
      _audioStorageFailed = false;
    } catch (error) {
      _audioPendingBytes.add(bytes);
      _audioStorageFailed = true;
      if (mounted) {
        setState(() => _error = 'Could not save audio securely: $error');
      }
      _audioFlushTimer?.cancel();
      unawaited(_pauseRecorderAfterStorageFailure());
    } finally {
      _audioInFlightBytes = 0;
      _audioFlushInProgress = false;
      completion.complete();
      _audioFlushCompletion = null;
    }
    if (_audioPendingBytes.length >= 32 * 1024) {
      unawaited(_flushAudioPending());
    }
  }

  Future<void> _pauseAudioCapture() async {
    final name = _activeAudioQuestion;
    final recorder = _audioRecorder;
    if (name == null || recorder == null) return;
    try {
      if (await recorder.isRecording() && !await recorder.isPaused()) {
        await recorder.pause();
      }
      _audioFlushTimer?.cancel();
      while (_audioPendingBytes.length > 0) {
        await _flushAudioPending();
        if (_audioStorageFailed) break;
      }
      if (mounted) {
        setState(() {
          _audioRecording = false;
          _audioPaused = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not safely pause audio recording: $error',
        );
      }
    }
  }

  Future<void> _finishAudioCapture(
    String name,
    FormFieldState<Map<String, Object?>> state,
  ) async {
    final recorder = _audioRecorder;
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    final recordingKey = _audioRecordingKeys[name];
    if (recorder == null ||
        userId == null ||
        mediaOutbox == null ||
        recordingKey == null ||
        _activeAudioQuestion != name) {
      return;
    }
    setState(() {
      _audioBusy = true;
      _error = null;
    });
    try {
      if (await recorder.isRecording()) await recorder.stop();
      await _audioStreamSubscription?.cancel();
      _audioStreamSubscription = null;
      _audioFlushTimer?.cancel();
      while (_audioPendingBytes.length > 0) {
        await _flushAudioPending();
        if (_audioStorageFailed) {
          throw StateError(
            'Some recorded audio could not be persisted. Retry saving before stopping.',
          );
        }
      }
      final chunks = await mediaOutbox.readRecordingChunks(
        userId: userId,
        instanceId: _instanceId,
        questionName: name,
      );
      final audioBuilder = BytesBuilder(copy: false);
      for (final chunk in chunks) {
        audioBuilder.add(chunk);
      }
      final audioBytes = audioBuilder.takeBytes();
      if (audioBytes.isEmpty || audioBytes.length > maxAudioPayloadBytes) {
        throw const ApiException(
          'The audio recording is empty or exceeds the 25 MB per-recording limit.',
        );
      }
      final fileName = 'recording-${recordingKey.substring(0, 12)}.aac';
      final queuedMedia = await mediaOutbox.enqueue(
        userId: userId,
        instanceId: _instanceId,
        mediaKey: recordingKey,
        questionName: name,
        fileName: fileName,
        contentType: 'audio/aac',
        bytes: audioBytes,
      );
      final answer = <String, Object?>{
        'offline_media_id': queuedMedia.mediaKey,
        'consent_confirmed': true,
        'consent_confirmed_at':
            state.value?['consent_confirmed_at'] ??
            DateTime.now().toUtc().toIso8601String(),
        'duration_seconds': estimatedAudioDurationSeconds(audioBytes.length),
      };
      final updatedAnswers = _answerSnapshot()..[name] = answer;
      if (!await _writeDraftSnapshot(updatedAnswers)) {
        await mediaOutbox.deleteMedia(
          userId: userId,
          mediaKey: queuedMedia.mediaKey,
        );
        return;
      }
      await mediaOutbox.deleteRecordingChunks(
        userId: userId,
        instanceId: _instanceId,
        questionName: name,
      );
      final previousMediaKey = state.value?['offline_media_id'];
      await recorder.dispose();
      _audioRecorder = null;
      _activeAudioQuestion = null;
      _audioRecordingKeys.remove(name);
      _audioPersistedBytes = 0;
      _audioNextChunkIndex = 0;
      if (mounted) {
        setState(() {
          _answers[name] = answer;
          _audioRecording = false;
          _audioPaused = false;
        });
      }
      state.didChange(answer);
      if (previousMediaKey is String && previousMediaKey != recordingKey) {
        try {
          await mediaOutbox.deleteMedia(
            userId: userId,
            mediaKey: previousMediaKey,
          );
        } catch (error) {
          if (mounted) {
            setState(
              () =>
                  _error = 'Audio saved, but old media cleanup failed: $error',
            );
          }
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save the audio recording: $error');
      }
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  Future<void> _discardAudioRecording(
    String name,
    FormFieldState<Map<String, Object?>> state,
  ) async {
    if (_activeAudioQuestion == name) {
      await _pauseAudioCapture();
      await _audioStreamSubscription?.cancel();
      _audioStreamSubscription = null;
      await _audioRecorder?.cancel();
      await _audioRecorder?.dispose();
      _audioRecorder = null;
      _activeAudioQuestion = null;
    }
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    final mediaKey = state.value?['offline_media_id'];
    final updatedAnswers = _answerSnapshot()..remove(name);
    if (!await _writeDraftSnapshot(updatedAnswers) || !mounted) return;
    setState(() {
      _answers.remove(name);
      _audioConsentConfirmed[name] = false;
      _audioRecordingKeys.remove(name);
      _audioRecording = false;
      _audioPaused = false;
    });
    state.didChange(null);
    if (userId != null && mediaOutbox != null) {
      try {
        await mediaOutbox.deleteRecordingChunks(
          userId: userId,
          instanceId: _instanceId,
          questionName: name,
        );
        if (mediaKey is String) {
          await mediaOutbox.deleteMedia(userId: userId, mediaKey: mediaKey);
        }
      } catch (error) {
        if (mounted) {
          setState(
            () => _error =
                'Audio was removed from the draft, but encrypted media cleanup failed: $error',
          );
        }
      }
    }
  }

  Future<void> _playAudio(String name, Map<String, Object?>? answer) async {
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    final mediaKey = answer?['offline_media_id'];
    if (userId == null || mediaOutbox == null || mediaKey is! String) return;
    try {
      final media = await mediaOutbox.mediaByKey(
        userId: userId,
        mediaKey: mediaKey,
      );
      if (media == null) {
        throw const ApiException(
          'The encrypted local recording is unavailable for preview.',
        );
      }
      final player = _audioPlayer ??= AudioPlayer();
      if (_playingAudioQuestion == name) {
        await player.stop();
        if (mounted) setState(() => _playingAudioQuestion = null);
      } else {
        await player.play(BytesSource(media.bytes, mimeType: 'audio/aac'));
        if (mounted) setState(() => _playingAudioQuestion = name);
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not preview audio: $error');
    }
  }

  Future<void> _refreshMediaUploadStatuses() async {
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    if (userId == null || mediaOutbox == null) return;
    try {
      final statuses = await mediaOutbox.statusForSubmission(
        userId: userId,
        instanceId: _instanceId,
      );
      if (!mounted) return;
      setState(() {
        _mediaUploadStatuses
          ..clear()
          ..addEntries(
            statuses.map((status) => MapEntry(status.mediaKey, status)),
          );
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not refresh queued media upload status: $error',
        );
      }
    }
  }

  String _mediaUploadStatusText(Object? mediaKey) {
    if (_receipt?.startsWith('Interview submitted.') == true) {
      return 'Uploaded and acknowledged by the server.';
    }
    if (mediaKey is! String) return 'Media status is unavailable.';
    final status = _mediaUploadStatuses[mediaKey];
    if (status == null) {
      return 'Encrypted on this device; upload starts before interview submission.';
    }
    if (status.serverMediaId != null) {
      return 'Uploaded securely; waiting for interview acknowledgement.';
    }
    final lastError = status.lastError;
    if (lastError != null && lastError.isNotEmpty) {
      return 'Upload attempt ${status.attemptCount} needs retry: $lastError';
    }
    return status.attemptCount > 0
        ? 'Upload attempt ${status.attemptCount} is pending retry.'
        : 'Encrypted on this device; waiting to upload.';
  }

  Widget _photoPreview(Object? mediaKey) {
    final userId = widget.userId;
    final mediaOutbox = widget.mediaOutbox;
    if (mediaKey is! String || userId == null || mediaOutbox == null) {
      return const SizedBox.shrink();
    }
    final future = _photoPreviewFutures.putIfAbsent(
      mediaKey,
      () => mediaOutbox.mediaByKey(userId: userId, mediaKey: mediaKey),
    );
    return FutureBuilder<QueuedOfflineMedia?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('The encrypted photo preview is unavailable.');
        }
        final media = snapshot.data;
        if (media == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: Image.memory(
              media.bytes,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const Text('The saved photo could not be displayed.'),
            ),
          ),
        );
      },
    );
  }

  Future<void> _captureGpsAnswer(
    String name,
    FormFieldState<Map<String, Object?>> state,
    Map<String, dynamic> schema, {
    List<(String, int)> path = const [],
  }) async {
    setState(() {
      _capturingLocation = true;
      _error = null;
    });
    try {
      final position = await _readCurrentPosition();
      if (!mounted) return;
      final answer = <String, Object?>{
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'captured_at': position.timestamp.toUtc().toIso8601String(),
      };
      state.didChange(answer);
      setState(() => _capturedPosition = position);
      _answerChanged(name, answer, path, schema);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not capture GPS: $error');
    } finally {
      if (mounted) setState(() => _capturingLocation = false);
    }
  }

  bool _canCollectOnline(QuestionnaireVersion questionnaire) {
    final schema = questionnaire.schema;
    final fields = schema['fields'];
    final groups = schema['groups'];
    if (fields is! List || groups is! List) return false;
    return _canCollectQuestionNodes(fields, groups, <String>{});
  }

  bool _canCollectQuestionNodes(
    List fields,
    List groups,
    Set<String> names, {
    bool insideRepeat = false,
  }) {
    if (fields.isNotEmpty && groups.isNotEmpty) {
      final sourceOrders = <int>{};
      for (final node in [...fields, ...groups]) {
        if (node is! Map<String, dynamic> ||
            node['source_order'] is! int ||
            !sourceOrders.add(node['source_order'] as int)) {
          return false;
        }
      }
    }
    for (final rawField in fields) {
      if (rawField is! Map<String, dynamic>) return false;
      final type = rawField['type'];
      if (type is! String ||
          (!_supportedTypes.contains(type) && type != 'calculated')) {
        return false;
      }
      if ((type == 'photo' || type == 'audio') &&
          (insideRepeat ||
              _draftKey == null ||
              widget.mediaOutbox == null ||
              widget.submissionOutbox == null ||
              widget.submissionSyncService == null)) {
        return false;
      }
      final name = rawField['name'];
      if (name is! String || name.isEmpty) return false;
      if (rawField['label'] != null && rawField['label'] is! String) {
        return false;
      }
      if (rawField['hint'] != null && rawField['hint'] is! String) return false;
      if (rawField['required'] != null &&
          rawField['required'] is! bool &&
          rawField['required'] is! String) {
        return false;
      }
      for (final rule in [
        'relevant',
        'required_expression',
        'constraint',
        'calculation',
        'choice_filter',
        'appearance',
      ]) {
        final value = rawField[rule];
        if (value != null && value is! String) return false;
        if (value is String &&
            value.trim().isNotEmpty &&
            (rule == 'appearance' || !isSupportedXlsFormExpression(value))) {
          return false;
        }
      }
      final readOnly = rawField['read_only'];
      if (readOnly != null &&
          (readOnly is! bool && readOnly is String ||
              readOnly == true ||
              readOnly is String &&
                  const {
                    'yes',
                    'true',
                    '1',
                  }.contains(readOnly.toLowerCase()))) {
        return false;
      }
      if ((type == 'select' || type == 'select_multiple') &&
          !_hasValidChoices(rawField['choices'])) {
        return false;
      }
      if (!names.add(name)) return false;
    }

    for (final rawGroup in groups) {
      if (rawGroup is! Map<String, dynamic> ||
          (rawGroup['type'] != 'group' && rawGroup['type'] != 'repeat') ||
          rawGroup['name'] is! String ||
          (rawGroup['name'] as String).isEmpty ||
          rawGroup['label'] != null && rawGroup['label'] is! String) {
        return false;
      }
      final groupName = rawGroup['name'] as String;
      final isRepeat = rawGroup['type'] == 'repeat';
      if (isRepeat && !names.add(groupName)) return false;
      final rawRepeatCount = rawGroup['repeat_count'];
      if (isRepeat) {
        final fixedCount = rawRepeatCount is num
            ? rawRepeatCount.toInt()
            : rawRepeatCount is String
            ? int.tryParse(rawRepeatCount.trim())
            : null;
        if (fixedCount != null && (fixedCount < 0 || fixedCount > 100)) {
          return false;
        }
      }
      final groupRequired = rawGroup['required'];
      if (groupRequired != null &&
          groupRequired is! bool &&
          groupRequired is! String) {
        return false;
      }
      if (isRepeat && insideRepeat && groupName.isEmpty) return false;
      for (final rule in [
        'relevant',
        'required_expression',
        'appearance',
        if (isRepeat) 'repeat_count',
      ]) {
        final value = rawGroup[rule];
        if (value != null) {
          if (value is! String) {
            if (rule == 'repeat_count' && value is num) continue;
            return false;
          }
          if (value.trim().isNotEmpty) {
            if (rule == 'appearance' ||
                (rule == 'repeat_count' &&
                    int.tryParse(value.trim()) != null)) {
              continue;
            }
            if (!isSupportedXlsFormExpression(value)) return false;
          }
        }
      }
      final childFields = rawGroup['fields'];
      final childGroups = rawGroup['groups'];
      if (childFields is! List ||
          childGroups is! List ||
          !_canCollectQuestionNodes(
            childFields,
            childGroups,
            isRepeat ? <String>{} : names,
            insideRepeat: insideRepeat || isRepeat,
          )) {
        return false;
      }
    }
    return true;
  }

  bool _hasValidChoices(Object? rawChoices) {
    if (rawChoices is! List || rawChoices.isEmpty) return false;
    final values = <String>{};
    for (final choice in rawChoices) {
      if (choice is! Map<String, dynamic> ||
          choice['value'] is! String ||
          choice['label'] is! String ||
          !values.add(choice['value'] as String)) {
        return false;
      }
    }
    return true;
  }

  bool _isRequired(Map<String, dynamic> field, [Map<String, Object?>? scope]) {
    final value = field['required'];
    final required =
        value == true ||
        (value is String &&
            const {'yes', 'true', '1'}.contains(value.trim().toLowerCase()));
    final expression = field['required_expression'];
    if (expression is! String || expression.trim().isEmpty) return required;
    try {
      return required ||
          xlsFormExpressionTruth(
            evaluateXlsFormExpression(expression, scope ?? const {}),
          );
    } catch (_) {
      _runtimeExpressionError ??=
          'A required expression could not be evaluated.';
      return true;
    }
  }

  String _scopeKey(String name, List<(String, int)> path) {
    if (path.isEmpty) return name;
    return '${path.map((entry) => '${entry.$1}[${entry.$2}]').join('.')}:$name';
  }

  TextEditingController _controllerFor(
    String name, [
    List<(String, int)> path = const [],
  ]) => _controllers.putIfAbsent(
    _scopeKey(name, path),
    () => TextEditingController(),
  );

  Map<String, Object?> _rowMap(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map && value.keys.every((key) => key is String)) {
      return Map<String, Object?>.from(value);
    }
    return <String, Object?>{};
  }

  Map<String, Object?> _scopeAt(List<(String, int)> path) {
    var current = _answers;
    final scope = <String, Object?>{..._answers};
    for (final entry in path) {
      final rows = current[entry.$1];
      if (rows is! List ||
          entry.$2 < 0 ||
          entry.$2 >= rows.length ||
          rows[entry.$2] is! Map) {
        break;
      }
      current = _rowMap(rows[entry.$2]);
      scope.addAll(current);
    }
    return scope;
  }

  Object? _answerAt(String name, List<(String, int)> path) =>
      _scopeAt(path)[name];

  void _setAnswerAt(String name, Object? value, List<(String, int)> path) {
    if (path.isEmpty) {
      _answers[name] = value;
      return;
    }
    var current = _answers;
    for (final entry in path) {
      final rows = current[entry.$1];
      if (rows is! List || entry.$2 < 0 || entry.$2 >= rows.length) return;
      final row = _rowMap(rows[entry.$2]);
      rows[entry.$2] = row;
      current = row;
    }
    current[name] = value;
  }

  void _removeAnswerAt(String name, List<(String, int)> path) {
    if (path.isEmpty) {
      _answers.remove(name);
      return;
    }
    var current = _answers;
    for (final entry in path) {
      final rows = current[entry.$1];
      if (rows is! List || entry.$2 < 0 || entry.$2 >= rows.length) return;
      final row = _rowMap(rows[entry.$2]);
      rows[entry.$2] = row;
      current = row;
    }
    current.remove(name);
  }

  Object? _evaluate(
    String expression,
    Map<String, Object?> scope, {
    Object? currentValue,
    int position = 1,
  }) {
    try {
      return evaluateXlsFormExpression(
        expression,
        scope,
        currentValue: currentValue,
        position: position,
      );
    } catch (_) {
      _runtimeExpressionError ??=
          'An XLSForm expression could not be evaluated.';
      return null;
    }
  }

  bool _isRelevant(
    Object? expression,
    Map<String, Object?> scope, [
    int position = 1,
  ]) {
    if (expression is! String || expression.trim().isEmpty) return true;
    return xlsFormExpressionTruth(
      _evaluate(expression, scope, position: position),
    );
  }

  void _initializeRuntime(Map<String, dynamic> schema) {
    if (_runtimeInitialized) return;
    _runtimeInitialized = true;
    _refreshRuntime(schema);
  }

  void _refreshRuntime(Map<String, dynamic> schema) {
    _runtimeExpressionError = null;
    final fields = schema['fields'];
    final groups = schema['groups'];
    if (fields is! List || groups is! List) return;

    void walk(
      List rawFields,
      List rawGroups,
      Map<String, Object?> values,
      Map<String, Object?> parentScope,
      List<(String, int)> path,
      int position,
    ) {
      var scope = <String, Object?>{...parentScope, ...values};
      for (final rawField in rawFields.whereType<Map<String, dynamic>>()) {
        final name = rawField['name'];
        if (name is! String) continue;
        final calculation = rawField['calculation'];
        if (calculation is String &&
            calculation.trim().isNotEmpty &&
            _isRelevant(rawField['relevant'], scope, position)) {
          final calculationScope = Map<String, Object?>.from(scope)
            ..remove(name);
          final result = _evaluate(
            calculation,
            calculationScope,
            position: position,
          );
          if (result != null) {
            values[name] = result;
            scope[name] = result;
          }
        }
        final filter = rawField['choice_filter'];
        final rawChoices = rawField['choices'];
        if (filter is String &&
            filter.trim().isNotEmpty &&
            rawChoices is List) {
          final allowed = <String>{};
          for (final choice in rawChoices.whereType<Map<String, dynamic>>()) {
            final result = _evaluate(filter, <String, Object?>{
              ...scope,
              ...choice,
            }, position: position);
            if (result != null &&
                xlsFormExpressionTruth(result) &&
                choice['value'] is String) {
              allowed.add(choice['value'] as String);
            }
          }
          final value = values[name];
          if (value is String && value.isNotEmpty && !allowed.contains(value)) {
            values.remove(name);
            scope.remove(name);
          } else if (value is List) {
            final filtered = value
                .where((item) => item is String && allowed.contains(item))
                .toList();
            if (filtered.length != value.length) {
              values[name] = filtered;
              scope[name] = filtered;
            }
          }
        }
      }

      for (final rawGroup in rawGroups.whereType<Map<String, dynamic>>()) {
        final groupName = rawGroup['name'];
        final childFields = rawGroup['fields'];
        final childGroups = rawGroup['groups'];
        if (groupName is! String ||
            childFields is! List ||
            childGroups is! List ||
            !_isRelevant(rawGroup['relevant'], scope, position)) {
          continue;
        }
        if (rawGroup['type'] != 'repeat') {
          walk(childFields, childGroups, values, parentScope, path, position);
          scope = <String, Object?>{...parentScope, ...values};
          continue;
        }

        final repeatCount = rawGroup['repeat_count'];
        final dynamicCount =
            repeatCount is String &&
            repeatCount.trim().isNotEmpty &&
            int.tryParse(repeatCount.trim()) == null;
        int? targetCount;
        if (repeatCount is num) {
          targetCount = repeatCount.toInt();
        } else if (repeatCount is String && repeatCount.trim().isNotEmpty) {
          final fixed = int.tryParse(repeatCount.trim());
          if (fixed != null) {
            targetCount = fixed;
          } else {
            final evaluated = _evaluate(repeatCount, scope, position: position);
            final number = evaluated == null || evaluated == ''
                ? 0.0
                : evaluated is num
                ? evaluated.toDouble()
                : double.tryParse(evaluated.toString());
            if (number == null ||
                !number.isFinite ||
                number < 0 ||
                number != number.floorToDouble()) {
              _runtimeExpressionError ??=
                  'A dynamic repeat count must be a non-negative whole number.';
            } else if (number <= 100) {
              targetCount = number.toInt();
            } else {
              _runtimeExpressionError ??=
                  'A repeat count exceeded the 100-row device limit.';
            }
          }
        }
        if (targetCount != null && (targetCount < 0 || targetCount > 100)) {
          _runtimeExpressionError ??=
              'A repeat count exceeded the 100-row device limit.';
          targetCount = null;
        }
        var rows = values[groupName] is List
            ? List<Object?>.from(values[groupName] as List)
            : <Object?>[];
        rows = rows.map<Object?>((row) => _rowMap(row)).toList();
        if (targetCount != null) {
          if (dynamicCount) {
            if (rows.length > targetCount) {
              rows = rows.take(targetCount).toList();
            }
            while (rows.length < targetCount) {
              rows.add(<String, Object?>{});
            }
          } else {
            while (rows.length < targetCount) {
              rows.add(<String, Object?>{});
            }
          }
        }
        if (rows.isNotEmpty ||
            values.containsKey(groupName) ||
            targetCount != null) {
          values[groupName] = rows;
        }
        for (var index = 0; index < rows.length; index++) {
          final row = _rowMap(rows[index]);
          rows[index] = row;
          walk(childFields, childGroups, row, scope, [
            ...path,
            (groupName, index),
          ], index + 1);
        }
        scope = <String, Object?>{...parentScope, ...values};
      }
    }

    walk(fields, groups, _answers, const {}, const [], 1);
  }

  void _answerChanged(
    String name,
    Object? value,
    List<(String, int)> path,
    Map<String, dynamic> schema,
  ) {
    final activityKey = _scopeKey(name, path);
    if (_answerActivityKeys.add(activityKey)) {
      _recordTimingEvent(
        'answer_activity',
        context: activityKey.length <= 160
            ? activityKey
            : activityKey.substring(0, 160),
      );
    }
    setState(() {
      _repeatErrors.clear();
      if (value == null || value == '') {
        _removeAnswerAt(name, path);
      } else {
        _setAnswerAt(name, value, path);
      }
      _refreshRuntime(schema);
    });
    _queueDraftSave();
  }

  List<Widget> _onlineQuestionTree(
    List fields,
    List groups,
    Map<String, dynamic> schema, {
    List<(String, int)> path = const [],
    int position = 1,
  }) {
    final nodes = <({Map<String, dynamic> node, bool isGroup})>[
      ...fields.whereType<Map<String, dynamic>>().map(
        (node) => (node: node, isGroup: false),
      ),
      ...groups.whereType<Map<String, dynamic>>().map(
        (node) => (node: node, isGroup: true),
      ),
    ];
    if (fields.isNotEmpty && groups.isNotEmpty) {
      nodes.sort(
        (left, right) => (left.node['source_order'] as int).compareTo(
          right.node['source_order'] as int,
        ),
      );
    }

    final widgets = <Widget>[];
    for (final entry in nodes) {
      final node = entry.node;
      if (!entry.isGroup) {
        widgets.addAll(
          _onlineQuestionFields([node], schema, path: path, position: position),
        );
        continue;
      }

      final name = node['name'] as String;
      final label = _localizedText(node, 'label', schema);
      final scope = _scopeAt(path);
      if (!_isRelevant(node['relevant'], scope, position)) continue;
      final childFields = node['fields'] as List;
      final childGroups = node['groups'] as List;
      if (node['type'] != 'repeat') {
        widgets.add(
          Card(
            key: ValueKey('group-${_scopeKey(name, path)}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ..._onlineQuestionTree(
                    childFields,
                    childGroups,
                    schema,
                    path: path,
                    position: position,
                  ),
                ],
              ),
            ),
          ),
        );
        continue;
      }

      final rows = _answerAt(name, path) is List
          ? List<Object?>.from(_answerAt(name, path) as List)
          : <Object?>[];
      final count = node['repeat_count'];
      final fixedCount = count is num
          ? count.toInt()
          : count is String
          ? int.tryParse(count.trim())
          : null;
      final dynamicCount =
          count is String && count.trim().isNotEmpty && fixedCount == null;
      final repeatKey = _scopeKey(name, path);
      final required = _isRequired(node, scope);
      widgets.add(
        Card(
          key: ValueKey('repeat-$repeatKey'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleMedium),
                if (required)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('At least one row is required.'),
                  ),
                ...List<Widget>.generate(rows.length, (index) {
                  final rowPath = [...path, (name, index)];
                  return Card(
                    key: ValueKey('repeat-row-$repeatKey-$index'),
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text('Row ${index + 1}')),
                              if (!dynamicCount &&
                                  rows.length > (fixedCount ?? 0))
                                IconButton(
                                  key: ValueKey(
                                    'remove-repeat-$repeatKey-$index',
                                  ),
                                  tooltip: 'Remove row ${index + 1}',
                                  onPressed: _submitting || _receipt != null
                                      ? null
                                      : () {
                                          final updated = List<Object?>.from(
                                            rows,
                                          )..removeAt(index);
                                          _answerChanged(
                                            name,
                                            updated,
                                            path,
                                            schema,
                                          );
                                        },
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                          ..._onlineQuestionTree(
                            childFields,
                            childGroups,
                            schema,
                            path: rowPath,
                            position: index + 1,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (_repeatErrors[repeatKey] case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!dynamicCount)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: ValueKey('add-repeat-$repeatKey'),
                      onPressed:
                          _submitting || _receipt != null || rows.length >= 100
                          ? null
                          : () => _answerChanged(
                              name,
                              [...rows, <String, Object?>{}],
                              path,
                              schema,
                            ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add row'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  bool _validateRepeatRequirements(Map<String, dynamic> schema) {
    _repeatErrors.clear();
    final fields = schema['fields'];
    final groups = schema['groups'];
    if (fields is! List || groups is! List) return false;
    var valid = true;

    void walk(
      List rawGroups,
      Map<String, Object?> values,
      Map<String, Object?> parentScope,
      List<(String, int)> path,
      int position,
    ) {
      final scope = <String, Object?>{...parentScope, ...values};
      for (final group in rawGroups.whereType<Map<String, dynamic>>()) {
        final name = group['name'];
        final childFields = group['fields'];
        final childGroups = group['groups'];
        if (name is! String ||
            childFields is! List ||
            childGroups is! List ||
            !_isRelevant(group['relevant'], scope, position)) {
          continue;
        }
        if (group['type'] != 'repeat') {
          walk(childGroups, values, parentScope, path, position);
          continue;
        }
        final rows = values[name] is List
            ? values[name] as List
            : const <Object?>[];
        final repeatKey = _scopeKey(name, path);
        if (_isRequired(group, scope) && rows.isEmpty) {
          _repeatErrors[repeatKey] = '$name requires at least one row.';
          valid = false;
        }
        final count = group['repeat_count'];
        final fixedCount = count is num
            ? count.toInt()
            : count is String
            ? int.tryParse(count.trim())
            : null;
        if (fixedCount != null && rows.length < fixedCount) {
          _repeatErrors[repeatKey] =
              '$name requires at least $fixedCount rows.';
          valid = false;
        }
        for (var index = 0; index < rows.length; index++) {
          final row = _rowMap(rows[index]);
          walk(childGroups, row, scope, [...path, (name, index)], index + 1);
        }
      }
    }

    walk(groups, _answers, const {}, const [], 1);
    return valid;
  }

  Future<void> _pickTemporalAnswer(
    String type,
    String name,
    FormFieldState<String> state, {
    required List<(String, int)> path,
    required Map<String, dynamic> schema,
  }) async {
    DateTime? date;
    if (type != 'time') {
      final current = DateTime.tryParse(_answerAt(name, path) as String? ?? '');
      date = await showDatePicker(
        context: context,
        initialDate: current ?? DateTime.now(),
        firstDate: DateTime(1900),
        lastDate: DateTime(2100),
      );
      if (!mounted || date == null) return;
      if (type == 'date') {
        final value = date.toIso8601String().substring(0, 10);
        state.didChange(value);
        _answerChanged(name, value, path, schema);
        return;
      }
    }

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(date ?? DateTime.now()),
    );
    if (!mounted || time == null) return;
    final value = type == 'time'
        ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'
        : DateTime(
            date!.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          ).toIso8601String();
    state.didChange(value);
    _answerChanged(name, value, path, schema);
  }

  bool _isEmptyAnswer(Object? value) =>
      value == null ||
      value == '' ||
      value is List && value.isEmpty ||
      value is String && value.trim().isEmpty;

  String? _fieldValidationError(
    Map<String, dynamic> field,
    Object? value,
    List<(String, int)> path,
    int position,
  ) {
    final name = field['name'] as String;
    final type = field['type'] as String? ?? 'text';
    final scope = _scopeAt(path);
    final required =
        _isRequired(field, scope) && type != 'note' && type != 'calculated';
    if (required && _isEmptyAnswer(value)) {
      return switch (type) {
        'gps' => 'Capture a GPS answer.',
        'photo' => 'Attach a photo.',
        'audio' => 'Attach an audio recording.',
        'select_multiple' => 'Select at least one answer.',
        _ => 'Answer this question.',
      };
    }
    if (_isEmptyAnswer(value)) return null;
    if (type == 'number') {
      final number = value is num
          ? value.toDouble()
          : double.tryParse('$value');
      if (number == null || !number.isFinite) {
        return 'Enter a valid number.';
      }
    }
    final constraint = field['constraint'];
    if (constraint is String && constraint.trim().isNotEmpty) {
      final values = <String, Object?>{...scope, name: value};
      final result = _evaluate(
        constraint,
        values,
        currentValue: value,
        position: position,
      );
      if (result == null) return 'This answer could not be validated.';
      if (!xlsFormExpressionTruth(result)) {
        final message = field['constraint_message'];
        return message is String && message.trim().isNotEmpty
            ? message
            : 'This answer does not satisfy the validation rule.';
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _visibleChoices(
    Map<String, dynamic> field,
    List<(String, int)> path,
    int position,
  ) {
    final rawChoices = field['choices'];
    if (rawChoices is! List) return const [];
    final filter = field['choice_filter'];
    final choices = <Map<String, dynamic>>[];
    for (final rawChoice in rawChoices.whereType<Map<String, dynamic>>()) {
      if (filter is String && filter.trim().isNotEmpty) {
        final scope = <String, Object?>{..._scopeAt(path), ...rawChoice};
        final result = _evaluate(filter, scope, position: position);
        if (result == null || !xlsFormExpressionTruth(result)) continue;
      }
      choices.add(rawChoice);
    }
    return choices;
  }

  List<Widget> _onlineQuestionFields(
    List fields,
    Map<String, dynamic> schema, {
    List<(String, int)> path = const [],
    int position = 1,
  }) {
    return fields
        .whereType<Map<String, dynamic>>()
        .map((field) {
          if (field['_section_heading'] == true) {
            return Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 8),
              child: Text(
                field['label'] as String,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            );
          }
          final name = field['name'] as String;
          final label = _localizedText(field, 'label', schema);
          final type = field['type'] as String;
          final scope = _scopeAt(path);
          if (!_isRelevant(field['relevant'], scope, position)) {
            return const SizedBox.shrink();
          }
          final required = _isRequired(field, scope);
          final hint = field['hint'] as String?;
          final answer = _answerAt(name, path);
          final fieldKey = _scopeKey(name, path);
          if (type == 'calculated' ||
              field['calculation'] is String &&
                  (field['calculation'] as String).trim().isNotEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: label,
                  helperText: hint,
                  border: const OutlineInputBorder(),
                ),
                child: Text(answer?.toString() ?? '—'),
              ),
            );
          }
          if (type == 'note') {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            );
          }
          if (type == 'audio') {
            final savedAnswer = answer;
            final initialValue = savedAnswer is Map
                ? Map<String, Object?>.from(savedAnswer)
                : null;
            return FormField<Map<String, Object?>>(
              key: ValueKey('question-$fieldKey'),
              initialValue: initialValue,
              validator: (value) {
                final issue = _fieldValidationError(
                  field,
                  value,
                  path,
                  position,
                );
                if (issue != null) return issue;
                if (value == null) return null;
                if (value['consent_confirmed'] != true) {
                  return 'Confirm consent under the approved study protocol.';
                }
                if (value['offline_media_id'] is! String &&
                    value['media_id'] is! int) {
                  return 'Record and save the audio answer.';
                }
                return null;
              },
              builder: (state) {
                final value = state.value;
                final consentConfirmed =
                    _audioConsentConfirmed[name] == true ||
                    value?['consent_confirmed'] == true;
                final isActive = _activeAudioQuestion == name;
                final hasRecording =
                    value?['offline_media_id'] is String ||
                    value?['media_id'] is int;
                final hasRecoverableRecording =
                    _audioRecordingKeys.containsKey(name) ||
                    value?['offline_recording_id'] is String;
                final progressBytes = isActive
                    ? _audioPersistedBytes + _audioPendingBytes.length
                    : 0;
                final durationSeconds = hasRecording
                    ? (value?['duration_seconds'] as int? ?? 0)
                    : estimatedAudioDurationSeconds(progressBytes);
                final status = isActive
                    ? '${_audioPaused ? 'Paused' : 'Recording'} · approximately $durationSeconds sec · saved encrypted on this device'
                    : hasRecording
                    ? 'Audio saved encrypted on this device · approximately $durationSeconds sec'
                    : hasRecoverableRecording
                    ? 'Paused recording recovered from encrypted storage. Resume to continue.'
                    : 'No audio attached.';
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      required ? '$label *' : label,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (hint != null && hint.isNotEmpty) Text(hint),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consentConfirmed,
                      title: const Text(
                        'Consent confirmed under the approved study protocol',
                      ),
                      onChanged: _submitting || _receipt != null || _audioBusy
                          ? null
                          : (confirmed) {
                              final hasConsent = confirmed == true;
                              setState(() {
                                _audioConsentConfirmed[name] = hasConsent;
                                if (value != null) {
                                  final updated = {
                                    ...value,
                                    'consent_confirmed': hasConsent,
                                  };
                                  _answers[name] = updated;
                                  state.didChange(updated);
                                }
                              });
                              _queueDraftSave();
                            },
                    ),
                    Text(status),
                    if (hasRecording)
                      Text(_mediaUploadStatusText(value?['offline_media_id'])),
                    if (hasRecording)
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _audioBusy || _submitting
                                ? null
                                : () => _playAudio(name, value),
                            icon: Icon(
                              _playingAudioQuestion == name
                                  ? Icons.stop
                                  : Icons.play_arrow,
                            ),
                            label: Text(
                              _playingAudioQuestion == name
                                  ? 'Stop preview'
                                  : 'Preview recording',
                            ),
                          ),
                        ],
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed:
                              _submitting ||
                                  _receipt != null ||
                                  _audioBusy ||
                                  !consentConfirmed ||
                                  _activeAudioQuestion != null && !isActive
                              ? null
                              : isActive && !_audioPaused
                              ? _pauseAudioCapture
                              : () => _startAudioCapture(name, state),
                          icon: Icon(
                            isActive && !_audioPaused ? Icons.pause : Icons.mic,
                          ),
                          label: Text(
                            _audioBusy
                                ? 'Saving audio…'
                                : isActive && !_audioPaused
                                ? 'Pause recording'
                                : hasRecoverableRecording
                                ? 'Resume recording'
                                : hasRecording
                                ? 'Replace recording'
                                : 'Record audio',
                          ),
                        ),
                        if (isActive)
                          FilledButton.icon(
                            onPressed: _audioBusy || _submitting
                                ? null
                                : () => _finishAudioCapture(name, state),
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('Stop and save'),
                          ),
                        if (hasRecording || hasRecoverableRecording)
                          TextButton.icon(
                            onPressed:
                                _audioBusy ||
                                    _submitting ||
                                    isActive && !_audioPaused
                                ? null
                                : () => _discardAudioRecording(name, state),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remove audio'),
                          ),
                      ],
                    ),
                    if (state.hasError)
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                );
              },
            );
          }
          if (type == 'photo') {
            final savedAnswer = answer;
            final initialValue = savedAnswer is Map
                ? Map<String, Object?>.from(savedAnswer)
                : null;
            return FormField<Map<String, Object?>>(
              key: ValueKey('question-$fieldKey'),
              initialValue: initialValue,
              validator: (value) {
                final issue = _fieldValidationError(
                  field,
                  value,
                  path,
                  position,
                );
                if (issue != null) return issue;
                if (value == null) return null;
                if (value['consent_confirmed'] != true) {
                  return 'Confirm consent under the approved study protocol.';
                }
                if (value['offline_media_id'] is! String &&
                    value['media_id'] is! int) {
                  return 'Capture or choose a photo.';
                }
                return null;
              },
              builder: (state) {
                final value = state.value;
                final consentConfirmed =
                    _photoConsentConfirmed[name] == true ||
                    value?['consent_confirmed'] == true;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      required ? '$label *' : label,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (hint != null && hint.isNotEmpty) Text(hint),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: consentConfirmed,
                      title: const Text(
                        'Consent confirmed under the approved study protocol',
                      ),
                      onChanged: _submitting || _receipt != null
                          ? null
                          : (confirmed) {
                              final hasConsent = confirmed == true;
                              setState(() {
                                _photoConsentConfirmed[name] = hasConsent;
                                if (value != null) {
                                  final updated = {
                                    ...value,
                                    'consent_confirmed': hasConsent,
                                  };
                                  _answers[name] = updated;
                                  state.didChange(updated);
                                }
                              });
                              _queueDraftSave();
                            },
                    ),
                    Text(
                      value == null
                          ? 'No photo attached.'
                          : 'Photo: ${_photoFileNames[name] ?? 'attached'}',
                    ),
                    if (value != null) ...[
                      _photoPreview(value['offline_media_id']),
                      Text(_mediaUploadStatusText(value['offline_media_id'])),
                    ],
                    OutlinedButton.icon(
                      onPressed:
                          _submitting ||
                              _receipt != null ||
                              _pickingMedia ||
                              !consentConfirmed
                          ? null
                          : () => _pickPhoto(name, state),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(
                        _pickingMedia
                            ? 'Saving photo…'
                            : 'Take photo or choose image',
                      ),
                    ),
                    if (value != null)
                      TextButton.icon(
                        onPressed:
                            _submitting || _receipt != null || _pickingMedia
                            ? null
                            : () => _removePhoto(name, state),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Remove photo'),
                      ),
                    if (state.hasError)
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                );
              },
            );
          }
          if (type == 'gps') {
            final savedAnswer = answer;
            final initialValue = savedAnswer is Map
                ? Map<String, Object?>.from(savedAnswer)
                : null;
            return FormField<Map<String, Object?>>(
              key: ValueKey('question-$fieldKey'),
              initialValue: initialValue,
              validator: (value) =>
                  _fieldValidationError(field, value, path, position),
              builder: (state) {
                final value = state.value;
                final hasCoordinates =
                    value?['latitude'] is num && value?['longitude'] is num;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      required ? '$label *' : label,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (hint != null && hint.isNotEmpty) Text(hint),
                    Text(
                      hasCoordinates
                          ? '${(value!['latitude'] as num).toStringAsFixed(6)}, ${(value['longitude'] as num).toStringAsFixed(6)} · accuracy ${(value['accuracy'] as num?)?.toStringAsFixed(1) ?? 'unknown'} m'
                          : 'Capture the current device location for this answer.',
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _submitting || _receipt != null || _capturingLocation
                          ? null
                          : () => _captureGpsAnswer(
                              name,
                              state,
                              schema,
                              path: path,
                            ),
                      icon: _capturingLocation
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                      label: Text(
                        _capturingLocation
                            ? 'Capturing…'
                            : hasCoordinates
                            ? 'Refresh GPS answer'
                            : 'Capture GPS answer',
                      ),
                    ),
                    if (state.hasError)
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                );
              },
            );
          }
          if (type == 'select') {
            final choices = _visibleChoices(field, path, position);
            final choiceRevision =
                field['choice_filter'] is String &&
                    (field['choice_filter'] as String).trim().isNotEmpty
                ? '-${choices.map((choice) => choice['value']).join('|')}'
                : '';
            return DropdownButtonFormField<String>(
              key: ValueKey('question-$fieldKey$choiceRevision'),
              initialValue: answer as String?,
              decoration: InputDecoration(
                labelText: required ? '$label *' : label,
                helperText: hint,
              ),
              items: choices
                  .map(
                    (choice) => DropdownMenuItem<String>(
                      value: choice['value'] as String,
                      child: Text(_localizedText(choice, 'label', schema)),
                    ),
                  )
                  .toList(growable: false),
              validator: (value) =>
                  _fieldValidationError(field, value, path, position),
              onChanged: _submitting || _receipt != null
                  ? null
                  : (value) => _answerChanged(name, value, path, schema),
            );
          }
          if (type == 'select_multiple') {
            final choices = _visibleChoices(field, path, position);
            final selected = (answer as List<Object?>? ?? const [])
                .cast<String>();
            return FormField<List<String>>(
              key: ValueKey('question-$fieldKey'),
              initialValue: selected,
              validator: (value) =>
                  _fieldValidationError(field, value, path, position),
              builder: (state) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    required ? '$label *' : label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (hint != null && hint.isNotEmpty) Text(hint),
                  ...choices.map((choice) {
                    final value = choice['value'] as String;
                    final current = state.value ?? selected;
                    return CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: current.contains(value),
                      title: Text(_localizedText(choice, 'label', schema)),
                      onChanged: _submitting || _receipt != null
                          ? null
                          : (checked) {
                              final updated = [...current];
                              if (checked == true && !updated.contains(value)) {
                                updated.add(value);
                              } else if (checked != true) {
                                updated.remove(value);
                              }
                              state.didChange(updated);
                              _answerChanged(name, updated, path, schema);
                            },
                    );
                  }),
                  if (state.hasError)
                    Text(
                      state.errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            );
          }
          if (type == 'date' || type == 'time' || type == 'datetime') {
            return FormField<String>(
              key: ValueKey('question-$fieldKey'),
              initialValue: answer as String?,
              validator: (value) =>
                  _fieldValidationError(field, value, path, position),
              builder: (state) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    required ? '$label *' : label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (hint != null && hint.isNotEmpty) Text(hint),
                  OutlinedButton.icon(
                    onPressed: _submitting || _receipt != null
                        ? null
                        : () => _pickTemporalAnswer(
                            type,
                            name,
                            state,
                            path: path,
                            schema: schema,
                          ),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      state.value ??
                          'Select ${type == 'datetime' ? 'date and time' : type}',
                    ),
                  ),
                  if (state.hasError)
                    Text(
                      state.errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            );
          }
          final controller = _controllerFor(name, path);
          final textValue = answer?.toString() ?? '';
          if (controller.text != textValue) {
            controller.value = TextEditingValue(
              text: textValue,
              selection: TextSelection.collapsed(offset: textValue.length),
            );
          }
          return TextFormField(
            key: ValueKey('question-$fieldKey'),
            controller: controller,
            enabled: !_submitting && _receipt == null,
            keyboardType: type == 'number'
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            decoration: InputDecoration(
              labelText: required ? '$label *' : label,
              helperText: hint,
            ),
            validator: (value) =>
                _fieldValidationError(field, value, path, position),
            onChanged: (value) {
              _answerChanged(name, value, path, schema);
            },
          );
        })
        .toList(growable: false);
  }

  String _newInstanceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _submit(QuestionnaireVersion questionnaire) async {
    if (_activeAudioQuestion != null || _audioBusy) {
      setState(() {
        _error = 'Pause or save the active audio recording before submitting.';
      });
      return;
    }
    _refreshRuntime(questionnaire.schema);
    final repeatsValid = _validateRepeatRequirements(questionnaire.schema);
    if (!repeatsValid || _runtimeExpressionError != null) {
      setState(() {
        _error =
            _runtimeExpressionError ??
            'Complete the required repeat groups before submitting.';
      });
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_runtimeExpressionError != null) {
      setState(() => _error = _runtimeExpressionError);
      return;
    }
    if (questionnaire.geofenceEnabled && _capturedPosition == null) {
      setState(() {
        _error = 'Capture a current GPS position before submitting this form.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _draftWriteQueue;
      final outbox = widget.submissionOutbox;
      final userId = widget.userId;
      final assignmentId = widget.assignmentId;
      if (outbox != null && userId != null && assignmentId != null) {
        final finishedAt = DateTime.now().toUtc();
        final activeDurationSeconds = _activeDurationAt(finishedAt);
        final elapsedDurationSeconds = _elapsedDurationAt(finishedAt);
        final completionEvents = [
          ..._timingEvents,
          _newTimingEvent('interview_completed', occurredAt: finishedAt),
          _newTimingEvent('submission_queued', occurredAt: finishedAt),
        ];
        final queued = await outbox.enqueue(
          userId: userId,
          assignmentId: assignmentId,
          formId: questionnaire.id,
          versionId: questionnaire.versionId,
          instanceId: _instanceId,
          answers: _answerSnapshot(),
          durationSeconds: activeDurationSeconds,
          startedAt: _timingClock.startedAt,
          finishedAt: finishedAt,
          deviceSubmittedAt: finishedAt,
          elapsedDurationSeconds: elapsedDurationSeconds,
          activeDurationSeconds: activeDurationSeconds,
          timingEvents: completionEvents,
          latitude: _capturedPosition?.latitude,
          longitude: _capturedPosition?.longitude,
          gpsAccuracy: _capturedPosition?.accuracy,
          gpsCapturedAt: _capturedPosition?.timestamp,
        );
        _timingClock.pause(finishedAt);
        _timingEvents
          ..clear()
          ..addAll(completionEvents);
        final key = _draftKey;
        if (key != null) await _draftStore!.delete(key);

        final syncService = widget.submissionSyncService;
        if (syncService == null) {
          throw StateError(
            'The durable submission queue is unavailable for synchronization.',
          );
        }
        final result = await syncService.synchronize(userId);
        await _refreshMediaUploadStatuses();
        final receiptId = result.acceptedReceipts[_instanceId];
        final failure = result.failuresByInstance[_instanceId];
        if (!mounted) return;
        setState(() {
          _submissionQueued =
              receiptId == null &&
              !result.needsAttentionInstances.contains(_instanceId);
          _receipt = receiptId != null
              ? 'Interview submitted. Receipt #$receiptId.'
              : result.needsAttentionInstances.contains(_instanceId)
              ? 'Interview saved in the encrypted queue, but the server rejected it: $failure. Do not edit or resubmit this interview; contact a supervisor.'
              : 'Interview saved in the encrypted queue and will retry when connectivity returns${failure == null ? '.' : ': $failure'}';
          _draftStatus = queued.attemptCount > 0
              ? 'This interview instance was already queued and retained its original answers.'
              : 'The final interview snapshot is saved in the encrypted submission queue.';
        });
        return;
      }

      final finishedAt = DateTime.now().toUtc();
      final activeDurationSeconds = _activeDurationAt(finishedAt);
      final elapsedDurationSeconds = _elapsedDurationAt(finishedAt);
      final completionEvents = [
        ..._timingEvents,
        _newTimingEvent('interview_completed', occurredAt: finishedAt),
      ];
      final receipt = await widget.api.submitQuestionnaire(
        formId: questionnaire.id,
        versionId: questionnaire.versionId,
        instanceId: _instanceId,
        answers: _answerSnapshot(),
        durationSeconds: activeDurationSeconds,
        startedAt: _timingClock.startedAt,
        finishedAt: finishedAt,
        deviceSubmittedAt: finishedAt,
        elapsedDurationSeconds: elapsedDurationSeconds,
        activeDurationSeconds: activeDurationSeconds,
        pauseCount: _pauseCount,
        timingEvents: completionEvents,
        latitude: _capturedPosition?.latitude,
        longitude: _capturedPosition?.longitude,
        gpsAccuracy: _capturedPosition?.accuracy,
        gpsCapturedAt: _capturedPosition?.timestamp,
      );
      if (!mounted) return;
      _timingClock.pause(finishedAt);
      _timingEvents
        ..clear()
        ..addAll(completionEvents);
      final key = _draftKey;
      if (key != null) {
        try {
          await _draftStore!.delete(key);
          _draftStatus = 'Submitted draft removed from secure device storage.';
        } catch (error) {
          _draftStatus =
              'Submission was accepted, but local draft cleanup failed: $error';
        }
      }
      setState(
        () => _receipt = 'Interview submitted. Receipt #${receipt['id']}.',
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned questionnaire'),
        actions: [
          if (_draftRestorationComplete && _receipt == null && _error == null)
            IconButton(
              key: const Key('interview-timing-toggle'),
              tooltip: _timingClock.isPaused
                  ? 'Resume interview'
                  : 'Pause interview',
              onPressed: _submitting
                  ? null
                  : () => _timingClock.isPaused
                        ? _resumeInterview('interview_resumed')
                        : _pauseInterview('interview_paused'),
              icon: Icon(
                _timingClock.isPaused ? Icons.play_arrow : Icons.pause,
              ),
            ),
        ],
      ),
      body: FutureBuilder<QuestionnaireVersion>(
        future: _questionnaire,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _MessageBox(
                  message: snapshot.error.toString(),
                  isError: true,
                ),
              ),
            );
          }
          final questionnaire = snapshot.requireData;
          final schema = questionnaire.schema;
          _initializeRuntime(schema);
          final languages = _availableLanguages(schema).toList()..sort();
          final defaultLanguage = schema['default_language'];
          final language =
              _selectedLanguage ??
              (defaultLanguage is String && languages.contains(defaultLanguage)
                  ? defaultLanguage
                  : languages.isNotEmpty
                  ? languages.first
                  : null);
          final canCollect = _canCollectOnline(questionnaire);
          final hasSecureDraftStorage = _draftKey != null;
          if (_timingClock.isPaused && canCollect && _receipt == null) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            questionnaire.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Interview paused. Active interview time is not accumulating. Resume when you are ready to continue.',
                          ),
                          if (_draftRestored)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'A saved draft for this assignment and questionnaire version was restored.',
                                  ),
                                  Text(
                                    'Recovered interviews remain paused until you resume them.',
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            key: const Key('resume-interview'),
                            onPressed: () =>
                                _resumeInterview('interview_resumed'),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Resume interview'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  FieldTelemetryHeader(
                    gpsStatus: _capturingLocation
                        ? 'Acquiring GPS position'
                        : _capturedPosition != null
                        ? _capturedPosition!.accuracy < 15
                              ? 'GPS lock acquired'
                              : 'GPS fix captured · improve precision if possible'
                        : 'GPS not captured',
                    gpsAccuracy: _capturedPosition?.accuracy,
                    gpsLocked:
                        (_capturedPosition?.accuracy ?? double.infinity) < 15,
                    gpsAcquiring: _capturingLocation,
                    vaultReady: hasSecureDraftStorage,
                    syncConfigured: widget.submissionOutbox != null,
                    syncing: _submitting,
                    pendingCount: _submissionQueued ? 1 : 0,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    questionnaire.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text('Version ${questionnaire.versionNumber}'),
                  if (languages.length > 1)
                    DropdownButtonFormField<String>(
                      key: const Key('questionnaire-language'),
                      initialValue: language,
                      decoration: const InputDecoration(
                        labelText: 'Interview language',
                      ),
                      items: languages
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedLanguage = value);
                        }
                      },
                    ),
                  const SizedBox(height: 12),
                  if (canCollect) ...[
                    _MessageBox(
                      message: hasSecureDraftStorage
                          ? widget.submissionOutbox != null
                                ? 'Drafts and queued submissions are stored in the encrypted device database. Offline retries run when connectivity returns; Android device-level security and recovery tests remain required.'
                                : 'Answers autosave to platform secure storage on this device. Offline submission sync is not configured; device-level security and recovery tests are still required.'
                          : 'Online-only interview for basic forms. Answers are held in memory until submitted and will be lost if this screen closes. Offline draft persistence and media are not supported here. Supported repeat groups and XLSForm logic run locally; unsupported features remain read-only.',
                      isError: !hasSecureDraftStorage,
                    ),
                    if (questionnaire.geofenceEnabled)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Required interview location',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (questionnaire.targetLatitude != null &&
                                  questionnaire.targetLongitude != null)
                                Text(
                                  'Authorized site: ${questionnaire.targetLatitude!.toStringAsFixed(5)}, ${questionnaire.targetLongitude!.toStringAsFixed(5)} · radius ${questionnaire.radiusMeters?.round() ?? 'unspecified'} m',
                                ),
                              if (_capturedPosition case final position?)
                                Text(
                                  'Captured ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)} · estimated accuracy ${position.accuracy.toStringAsFixed(1)} m · ${position.timestamp.toLocal()}',
                                )
                              else
                                const Text(
                                  'Capture GPS before submitting. Poor accuracy or an out-of-area position will be rejected by the server.',
                                ),
                              const SizedBox(height: 8),
                              const Text(
                                'GPS accuracy is a device estimate, not proof of identity or resistance to location spoofing.',
                                style: TextStyle(color: Colors.black54),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  key: const Key('capture-gps'),
                                  onPressed:
                                      _submitting ||
                                          _receipt != null ||
                                          _capturingLocation
                                      ? null
                                      : _captureLocation,
                                  icon: _capturingLocation
                                      ? const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.my_location),
                                  label: Text(
                                    _capturingLocation
                                        ? 'Capturing…'
                                        : _capturedPosition == null
                                        ? 'Capture GPS'
                                        : 'Refresh GPS',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.my_location),
                          title: const Text('Optional interview location'),
                          subtitle: Text(
                            _capturedPosition != null
                                ? '${_capturedPosition!.latitude.toStringAsFixed(6)}, ${_capturedPosition!.longitude.toStringAsFixed(6)} · accuracy ${_capturedPosition!.accuracy.toStringAsFixed(1)} m'
                                : 'GPS estimate only; not proof against spoofing.',
                          ),
                          trailing: TextButton(
                            key: const Key('capture-gps'),
                            onPressed:
                                _submitting ||
                                    _receipt != null ||
                                    _capturingLocation
                                ? null
                                : _captureLocation,
                            child: Text(
                              _capturingLocation
                                  ? 'Capturing…'
                                  : _capturedPosition == null
                                  ? 'Capture'
                                  : 'Refresh',
                            ),
                          ),
                        ),
                      ),
                    if (_draftRestored)
                      const _MessageBox(
                        message: 'A saved draft for this assignment and questionnaire version was restored.',
                        isError: false,
                      ),
                    if (_openedFromOfflineCache)
                      const _MessageBox(
                        message: 'Offline copy of this assignment’s pinned questionnaire. Draft answers and final submissions are stored in the encrypted device database and submitted when connectivity returns.',
                        isError: false,
                      )
                    else if (_offlineCacheNotice != null)
                      _MessageBox(message: _offlineCacheNotice!, isError: true),
                    if (_draftStatus != null)
                      _MessageBox(
                        message: _draftStatus!,
                        isError: _draftStatus!.contains('failed'),
                      ),
                    const SizedBox(height: 12),
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._onlineQuestionTree(
                            schema['fields'] as List,
                            schema['groups'] as List,
                            schema,
                          ),
                          if (_runtimeExpressionError != null)
                            _MessageBox(
                              message: _runtimeExpressionError!,
                              isError: true,
                            ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            _MessageBox(message: _error!, isError: true),
                          ],
                          if (_receipt != null) ...[
                            const SizedBox(height: 12),
                            _MessageBox(message: _receipt!, isError: false),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            key: const Key('questionnaire-submit'),
                            onPressed:
                                _submitting ||
                                    _receipt != null ||
                                    (questionnaire.geofenceEnabled &&
                                        _capturedPosition == null)
                                ? null
                                : () => _submit(questionnaire),
                            child: Text(
                              _submitting ? 'Submitting…' : 'Submit interview',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const _MessageBox(
                      message: 'This questionnaire uses features not supported by this Flutter build. It is shown as a read-only preview; do not use it for interviews.',
                      isError: true,
                    ),
                    const SizedBox(height: 12),
                    ..._questionnairePreviewNodes(
                      schema['fields'] as List,
                      schema['groups'] as List,
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

List<Widget> _questionnairePreviewNodes(List fields, List groups) {
  final widgets = <Widget>[];
  for (final item in fields) {
    if (item is! Map<String, dynamic>) continue;
    final label =
        item['label'] as String? ?? item['name'] as String? ?? 'Question';
    final type = item['type'] as String? ?? 'text';
    final choices = item['choices'];
    widgets.add(
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Question type: $type'),
              if (item['hint'] is String && (item['hint'] as String).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(item['hint'] as String),
                ),
              if (choices is List)
                ...choices.whereType<Map<String, dynamic>>().map(
                  (choice) => Text(
                    '• ${choice['label'] ?? choice['value'] ?? 'Choice'}',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  for (final item in groups) {
    if (item is! Map<String, dynamic>) continue;
    final label =
        item['label'] as String? ?? item['name'] as String? ?? 'Group';
    widgets.add(
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
    final childFields = item['fields'];
    final childGroups = item['groups'];
    if (childFields is List && childGroups is List) {
      widgets.addAll(_questionnairePreviewNodes(childFields, childGroups));
    }
  }
  return widgets;
}

class _ProjectDraft {
  const _ProjectDraft({
    required this.name,
    required this.code,
    required this.description,
    required this.clientName,
    required this.clientOrganization,
    required this.clientContact,
    required this.objectives,
    required this.startDate,
    required this.endDate,
  });

  final String name;
  final String code;
  final String description;
  final String clientName;
  final String clientOrganization;
  final String clientContact;
  final String objectives;
  final String? startDate;
  final String? endDate;
}

class _CreateProjectDialog extends StatefulWidget {
  const _CreateProjectDialog();

  @override
  State<_CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<_CreateProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _clientNameController = TextEditingController();
  final _clientOrganizationController = TextEditingController();
  final _clientContactController = TextEditingController();
  final _objectivesController = TextEditingController();
  final _startDateController = TextEditingController();
  final _endDateController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _codeController.text = ProjectAccessCode.generate();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _descriptionController.dispose();
    _clientNameController.dispose();
    _clientOrganizationController.dispose();
    _clientContactController.dispose();
    _objectivesController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create research project'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const Key('project-name'),
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 240,
                  decoration: const InputDecoration(labelText: 'Project name'),
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.length < 2 || name.length > 240) {
                      return 'Use 2 to 240 characters.';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  key: const Key('project-code'),
                  controller: _codeController,
                  maxLength: 64,
                  decoration: InputDecoration(
                    labelText: 'Project access code',
                    helperText: 'Identifies this project; it does not grant account access.',
                    suffixIcon: IconButton(
                      tooltip: 'Generate another project code',
                      onPressed: () => setState(
                        () =>
                            _codeController.text = ProjectAccessCode.generate(),
                      ),
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                  validator: (value) {
                    final code = value?.trim() ?? '';
                    if (code.isNotEmpty &&
                        !RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(code)) {
                      return 'Use letters, numbers, underscores, or hyphens.';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  key: const Key('project-description'),
                  controller: _descriptionController,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                TextFormField(
                  key: const Key('project-client-name'),
                  controller: _clientNameController,
                  maxLength: 240,
                  decoration: const InputDecoration(
                    labelText: 'Client name (optional)',
                  ),
                ),
                TextFormField(
                  key: const Key('project-client-organization'),
                  controller: _clientOrganizationController,
                  maxLength: 240,
                  decoration: const InputDecoration(
                    labelText: 'Client organisation (optional)',
                  ),
                ),
                TextFormField(
                  key: const Key('project-client-contact'),
                  controller: _clientContactController,
                  maxLength: 240,
                  decoration: const InputDecoration(
                    labelText: 'Client contact (optional)',
                  ),
                ),
                TextFormField(
                  key: const Key('project-objectives'),
                  controller: _objectivesController,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Objectives (optional)',
                  ),
                ),
                TextFormField(
                  key: const Key('project-start-date'),
                  controller: _startDateController,
                  decoration: const InputDecoration(
                    labelText: 'Start date (YYYY-MM-DD, optional)',
                  ),
                  validator: _validateProjectDate,
                ),
                TextFormField(
                  key: const Key('project-end-date'),
                  controller: _endDateController,
                  decoration: const InputDecoration(
                    labelText: 'End date (YYYY-MM-DD, optional)',
                  ),
                  validator: (value) {
                    final dateError = _validateProjectDate(value);
                    if (dateError != null) return dateError;
                    final start = DateTime.tryParse(
                      _startDateController.text.trim(),
                    );
                    final end = DateTime.tryParse(value?.trim() ?? '');
                    if (start != null && end != null && end.isBefore(start)) {
                      return 'End date must not be before the start date.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('project-create-submit'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(
                context,
                _ProjectDraft(
                  name: _nameController.text.trim(),
                  code: _codeController.text.trim(),
                  description: _descriptionController.text.trim(),
                  clientName: _clientNameController.text.trim(),
                  clientOrganization: _clientOrganizationController.text.trim(),
                  clientContact: _clientContactController.text.trim(),
                  objectives: _objectivesController.text.trim(),
                  startDate: _startDateController.text.trim().isEmpty
                      ? null
                      : _startDateController.text.trim(),
                  endDate: _endDateController.text.trim().isEmpty
                      ? null
                      : _endDateController.text.trim(),
                ),
              );
            }
          },
          child: const Text('Create'),
        ),
      ],
    );
  }

  String? _validateProjectDate(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return null;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw) ||
        DateTime.tryParse(raw) == null) {
      return 'Use a valid YYYY-MM-DD date.';
    }
    return null;
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.canManage,
    required this.statuses,
    required this.onCopyAccessCode,
    required this.onShareAccessCode,
    required this.onStatusChanged,
    required this.onManageQuestionnaires,
  });

  final Project project;
  final bool canManage;
  final List<String> statuses;
  final VoidCallback onCopyAccessCode;
  final VoidCallback onShareAccessCode;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onManageQuestionnaires;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(project.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Situation Room project access code',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    project.projectCode,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'A code identifies the project only. Approved accounts and explicit enumerator assignments are required to access surveys.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: onCopyAccessCode,
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copy access code'),
                      ),
                      TextButton.icon(
                        onPressed: onShareAccessCode,
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Share access code'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (project.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(project.description),
            ],
            if (project.clientName.isNotEmpty)
              Text(
                'Client: ${project.clientName}${project.clientOrganization.isEmpty ? '' : ' · ${project.clientOrganization}'}',
              ),
            if (project.startDate != null || project.endDate != null)
              Text(
                'Dates: ${project.startDate?.toIso8601String().substring(0, 10) ?? 'not set'} – ${project.endDate?.toIso8601String().substring(0, 10) ?? 'not set'}',
              ),
            if (project.objectives.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Objectives: ${project.objectives}'),
            ],
            const SizedBox(height: 8),
            if (canManage)
              Align(
                alignment: Alignment.centerLeft,
                child: DropdownButton<String>(
                  key: Key('project-status-${project.id}'),
                  value: project.status,
                  isExpanded: false,
                  items: statuses
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (status) {
                    if (status != null && status != project.status) {
                      onStatusChanged(status);
                    }
                  },
                ),
              )
            else
              Text('Status: ${project.status.toUpperCase()}'),
            if (canManage) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: Key('project-questionnaires-${project.id}'),
                onPressed: onManageQuestionnaires,
                icon: const Icon(Icons.assignment_outlined),
                label: const Text('Manage questionnaires'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AssignmentCard extends StatefulWidget {
  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.canManage,
    required this.onOpenQuestionnaire,
    this.onCaptureIdentity,
    required this.onSaveInstructions,
    required this.onAcknowledge,
    required this.onChangeStatus,
    required this.onChangeTarget,
  });

  final Assignment assignment;
  final bool canManage;
  final VoidCallback onOpenQuestionnaire;
  final VoidCallback? onCaptureIdentity;
  final Future<void> Function(String) onSaveInstructions;
  final Future<void> Function() onAcknowledge;
  final Future<void> Function(String) onChangeStatus;
  final Future<void> Function(int) onChangeTarget;

  @override
  State<AssignmentCard> createState() => _AssignmentCardState();
}

class _AssignmentCardState extends State<AssignmentCard> {
  late final TextEditingController _instructionsController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _instructionsController = TextEditingController(
      text: widget.assignment.instructions,
    );
  }

  @override
  void didUpdateWidget(covariant AssignmentCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assignment.instructions != widget.assignment.instructions) {
      _instructionsController.text = widget.assignment.instructions;
    }
  }

  @override
  void dispose() {
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editTarget() async {
    final controller = TextEditingController(
      text: widget.assignment.targetCount == 0
          ? ''
          : '${widget.assignment.targetCount}',
    );
    final formKey = GlobalKey<FormState>();
    final target = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set interview target'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Number of interviews',
              hintText: '0 for no target',
            ),
            validator: (value) {
              final parsed = int.tryParse(value?.trim() ?? '');
              return parsed == null || parsed < 0
                  ? 'Enter a whole number greater than or equal to zero.'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(context, int.parse(controller.text.trim()));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (target != null) await _run(() => widget.onChangeTarget(target));
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.assignment;
    final statusColor = switch (assignment.status) {
      'active' => const Color(0xFF267344),
      'paused' => const Color(0xFF8A5B00),
      'completed' => const Color(0xFF4A5568),
      _ => Theme.of(context).colorScheme.error,
    };
    final title = assignment.formTitle.isEmpty
        ? 'Questionnaire #${assignment.formId}'
        : assignment.formTitle;

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${assignment.projectName.isEmpty ? 'Project #${assignment.projectId}' : assignment.projectName}'
                        '${assignment.formVersionNumber == null ? '' : ' · Version ${assignment.formVersionNumber}'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (widget.canManage &&
                          assignment.enumeratorName.isNotEmpty)
                        Text(
                          'Enumerator: ${assignment.enumeratorName}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(24),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    assignment.status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            if (assignment.status == 'active' &&
                assignment.formVersionId != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: Key('open-questionnaire-${assignment.id}'),
                  onPressed: () =>
                      _run(() async => widget.onOpenQuestionnaire()),
                  icon: const Icon(Icons.article_outlined),
                  label: const Text('Open assigned questionnaire'),
                ),
              ),
            if (widget.onCaptureIdentity != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: Key('capture-identity-${assignment.id}'),
                  onPressed: _busy ? null : widget.onCaptureIdentity,
                  icon: const Icon(Icons.face_retouching_natural_outlined),
                  label: const Text('Capture selfie for human review'),
                ),
              ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  assignment.targetCount == 0
                      ? 'Interview target: not set'
                      : 'Interview target: ${assignment.targetCount}',
                ),
                Text(
                  assignment.dueAt == null
                      ? 'Deadline: not set'
                      : 'Deadline: ${assignment.dueAt!.toLocal()}',
                ),
                if (widget.canManage)
                  TextButton.icon(
                    onPressed: _busy ? null : _editTarget,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Change target'),
                  ),
                if (widget.canManage && assignment.status != 'completed')
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => widget.onChangeStatus(
                              assignment.status == 'active'
                                  ? 'paused'
                                  : 'active',
                            ),
                          ),
                    child: Text(
                      assignment.status == 'active' ? 'Pause' : 'Activate',
                    ),
                  ),
                if (widget.canManage && assignment.status != 'completed')
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() => widget.onChangeStatus('completed')),
                    child: const Text('Complete assignment'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.canManage) ...[
              TextField(
                controller: _instructionsController,
                maxLength: 2000,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Field instructions',
                  hintText: 'Interview guidance, site access details, or safety reminders.',
                  alignLabelWithHint: true,
                ),
              ),
              Row(
                children: [
                  Expanded(child: _acknowledgementLabel(assignment)),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed:
                        _busy ||
                            _instructionsController.text ==
                                assignment.instructions
                        ? null
                        : () => _run(
                            () => widget.onSaveInstructions(
                              _instructionsController.text,
                            ),
                          ),
                    child: const Text('Save instructions'),
                  ),
                ],
              ),
            ] else if (assignment.instructions.isEmpty) ...[
              const Text('No field instructions have been added.'),
            ] else ...[
              const Text(
                'Field instructions',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              SelectableText(assignment.instructions),
              const SizedBox(height: 8),
              if (assignment.instructionsAcknowledgedAt != null)
                Text(
                  'Acknowledged ${_formatDate(assignment.instructionsAcknowledgedAt!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else if (assignment.status == 'active')
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    onPressed: _busy ? null : () => _run(widget.onAcknowledge),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(_busy ? 'Saving…' : 'Acknowledge instructions'),
                  ),
                )
              else
                Text(
                  'This assignment is not active; acknowledgement is unavailable.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _acknowledgementLabel(Assignment assignment) {
    final acknowledgedAt = assignment.instructionsAcknowledgedAt;
    final message = acknowledgedAt != null
        ? 'Acknowledged ${_formatDate(acknowledgedAt)}'
        : assignment.instructions.isNotEmpty
        ? 'Waiting for enumerator acknowledgement'
        : 'No instructions sent';
    return Text(message, style: Theme.of(context).textTheme.bodySmall);
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}
