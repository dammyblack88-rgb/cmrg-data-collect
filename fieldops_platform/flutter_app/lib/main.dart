import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/cmrg_api.dart';
import 'data/interview_draft_store.dart';
import 'data/native_offline_collection_store_stub.dart'
    if (dart.library.io) 'data/native_offline_collection_store_io.dart'
    as offline;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final offlineStores = offline.createOfflineStores();
  final api = CmrgApi(
    baseUri: _resolveApiBaseUri(),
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
      mediaOutbox: offlineStores?.mediaOutbox,
      identityCaptureOutbox: offlineStores?.identityCaptureOutbox,
      locationHistoryStore: offlineStores?.locationHistoryStore,
      ensureOfflineKey: offlineStores?.ensureOfflineKey,
      readOfflineKey: offlineStores?.readOfflineKey,
      fieldMessengerStore: offlineStores?.fieldMessengerStore,
    ),
  );
}

Uri? _resolveApiBaseUri() {
  const configuredOrigin = String.fromEnvironment('API_BASE_URL');
  if (configuredOrigin.trim().isNotEmpty) {
    final origin = Uri.tryParse(configuredOrigin.trim());
    if (origin == null ||
        !origin.hasAuthority ||
        (origin.scheme != 'http' && origin.scheme != 'https') ||
        (kReleaseMode && origin.scheme != 'https')) {
      return null;
    }
    return origin.replace(path: '/api/', query: '', fragment: '');
  }
  if (kIsWeb) return Uri.parse('${Uri.base.origin}/api/');
  return null;
}
