import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/theme/app_theme_mode_store.dart';
import 'data/cmrg_api.dart';
import 'data/interview_draft_store.dart';
import 'data/native_offline_collection_store_stub.dart'
    if (dart.library.io) 'data/native_offline_collection_store_io.dart'
    as offline;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final offlineStores = offline.createOfflineStores();
  final api = CmrgApi(
    baseUri: await _resolveApiBaseUri(),
    tokenStore: SecureTokenStore(),
    client: http.Client(),
  );
  runApp(
    CmrgDataCollectApp(
      api: api,
      draftStore:
          offlineStores?.draftStore ??
          (kIsWeb ? null : SecureInterviewDraftStore()),
      offlineCollectionStore: offlineStores?.collectionStore,
      submissionOutbox: offlineStores?.submissionOutbox,
      submittedInterviewArchive: offlineStores?.submittedInterviewArchive,
      mediaOutbox: offlineStores?.mediaOutbox,
      identityCaptureOutbox: offlineStores?.identityCaptureOutbox,
      locationHistoryStore: offlineStores?.locationHistoryStore,
      ensureOfflineKey: offlineStores?.ensureOfflineKey,
      readOfflineKey: offlineStores?.readOfflineKey,
      fieldMessengerStore: offlineStores?.fieldMessengerStore,
      offlineSessionStore: offlineStores?.offlineSessionStore,
      themeModeStore: const SecureAppThemeModeStore(),
    ),
  );
}

Future<Uri?> _resolveApiBaseUri() async {
  final storedOrigin = await SecureApiBaseUrlStore().read();
  if (storedOrigin != null && storedOrigin.trim().isNotEmpty) {
    try {
      return CmrgApi.parseBaseUri(storedOrigin);
    } on FormatException {
      // Allow the auth screen to replace an invalid locally stored server URL.
    }
  }
  const configuredOrigin = String.fromEnvironment('API_BASE_URL');
  if (configuredOrigin.trim().isNotEmpty) {
    try {
      return CmrgApi.parseBaseUri(configuredOrigin);
    } on FormatException {
      return null;
    }
  }
  if (kIsWeb) return Uri.parse('${Uri.base.origin}/api/');
  return null;
}
