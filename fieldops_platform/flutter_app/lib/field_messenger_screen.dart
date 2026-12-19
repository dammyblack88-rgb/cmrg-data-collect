import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'data/cmrg_api.dart';
import 'data/field_messenger_store.dart';
import 'data/messenger_socket_stub.dart'
    if (dart.library.io) 'data/messenger_socket_io.dart'
    as messenger_socket;
import 'data/messenger_sync_service.dart';
import 'data/models.dart';

class FieldMessengerScreen extends StatefulWidget {
  const FieldMessengerScreen({
    super.key,
    required this.api,
    required this.user,
    required this.store,
  });

  final CmrgApi api;
  final UserProfile user;
  final FieldMessengerStore store;

  @override
  State<FieldMessengerScreen> createState() => _FieldMessengerScreenState();
}

class _FieldMessengerScreenState extends State<FieldMessengerScreen> {
  late final MessengerSyncService _service = MessengerSyncService(
    api: widget.api,
    store: widget.store,
    userId: widget.user.id,
    userName: widget.user.name,
  );
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final Map<String, Future<Uint8List>> _photoCache = {};
  List<Map<String, dynamic>> _threads = const [];
  List<Map<String, dynamic>> _messages = const [];
  Map<String, dynamic>? _activeThread;
  List<int>? _photoBytes;
  String? _photoMime;
  double? _latitude;
  double? _longitude;
  String? _error;
  String? _connectionStatus;
  bool _loading = true;
  bool _sending = false;
  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<Map<String, dynamic>>? _socketSubscription;
  Timer? _refreshTimer;
  Timer? _reconnectTimer;
  messenger_socket.MessengerLiveConnection? _socket;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _loadThreads();
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      _connectivityChanged,
    );
    Connectivity().checkConnectivity().then(_connectivityChanged).catchError((
      Object error,
    ) {
      if (mounted) {
        setState(() => _error = 'Could not check network status: $error');
      }
    });
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => _refreshCurrentConversation(),
    );
    _connectLive();
  }

  @override
  void dispose() {
    _disposed = true;
    _messageController.dispose();
    _connectivitySubscription?.cancel();
    _socketSubscription?.cancel();
    _refreshTimer?.cancel();
    _reconnectTimer?.cancel();
    final socket = _socket;
    if (socket != null) unawaited(socket.close());
    super.dispose();
  }

  void _connectivityChanged(List<ConnectivityResult> results) {
    final online = results.any((result) => result != ConnectivityResult.none);
    if (!mounted) return;
    setState(() => _online = online);
    if (online) {
      _syncAndRefresh();
      _connectLive();
    }
  }

  Future<void> _connectLive() async {
    if (!_online || _disposed || _socket != null) return;
    try {
      final socket = await widget.api.connectMessengerLive(
        widget.user.organizationId,
      );
      if (_disposed) {
        await socket.close();
        return;
      }
      _socket = socket;
      if (mounted) {
        setState(() => _connectionStatus = 'Live dispatch connected');
      }
      _socketSubscription = socket.events.listen(
        _onLiveEvent,
        onError: (Object error) {
          if (mounted) {
            setState(() => _connectionStatus = 'Live channel reconnecting');
          }
          _scheduleReconnect();
        },
        onDone: () {
          _socket = null;
          if (mounted) {
            setState(() => _connectionStatus = 'Live channel reconnecting');
          }
          _scheduleReconnect();
        },
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _connectionStatus = 'Live channel unavailable; retrying',
        );
      }
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed || !_online || _reconnectTimer?.isActive == true) return;
    _reconnectTimer = Timer(const Duration(seconds: 12), _connectLive);
  }

  void _onLiveEvent(Map<String, dynamic> event) {
    if (event['type'] != 'messenger_message' &&
        event['type'] != 'messenger_read') {
      return;
    }
    unawaited(_loadThreads());
    final activeId = _activeThread?['id'];
    if (activeId != null && event['thread_id'] == activeId) {
      unawaited(_loadMessages(activeId as int, markRead: true));
    }
  }

  Future<void> _syncAndRefresh() async {
    try {
      await _service.syncPending();
      await _loadThreads();
      final id = _activeThread?['id'];
      if (id is int) await _loadMessages(id, markRead: true);
    } on ApiException catch (error) {
      if (!error.isConnectivityFailure && mounted) {
        setState(
          () => _error = 'Could not sync dispatch messages: ${error.message}',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not sync dispatch messages: $error');
      }
    }
  }

  Future<void> _loadThreads() async {
    try {
      final threads = await _service.loadThreads();
      if (!mounted) return;
      setState(() {
        _threads = threads;
        _loading = false;
        _error = null;
      });
      final activeId = _activeThread?['id'];
      if (activeId is int) {
        final updated = threads.where((thread) => thread['id'] == activeId);
        if (updated.isNotEmpty) {
          _activeThread = updated.first;
        } else {
          _activeThread = null;
          _messages = const [];
        }
      } else if (threads.isNotEmpty) {
        await _openThread(threads.first);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load dispatch messages: $error';
      });
    }
  }

  Future<void> _openThread(Map<String, dynamic> thread) async {
    final id = thread['id'];
    if (id is! int) return;
    setState(() {
      _activeThread = thread;
      _messages = const [];
      _error = null;
    });
    await _loadMessages(id, markRead: true);
  }

  Future<void> _loadMessages(int threadId, {bool markRead = false}) async {
    try {
      final messages = await _service.loadMessages(threadId);
      if (!mounted || _activeThread?['id'] != threadId) return;
      setState(() {
        _messages = messages;
        _error = null;
      });
      if (markRead && _online) {
        try {
          await widget.api.markMessengerThreadRead(threadId);
          await _loadThreads();
        } on ApiException catch (error) {
          if (!error.isConnectivityFailure) rethrow;
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not load conversation: $error');
      }
    }
  }

  Future<void> _refreshCurrentConversation() async {
    await _syncAndRefresh();
  }

  Future<void> _choosePhoto() async {
    try {
      final source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (context) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );
      if (source == null) return;
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024) {
        throw const FormatException('Choose an image smaller than 2 MB.');
      }
      final mime = _imageMime(bytes);
      if (mime == null) {
        throw const FormatException(
          'Only JPEG, PNG or WebP photos are supported.',
        );
      }
      setState(() {
        _photoBytes = bytes;
        _photoMime = mime;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not attach photo: $error');
    }
  }

  String? _imageMime(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes.take(8).join(',') == '137,80,78,71,13,10,26,10') {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  Future<void> _captureGps() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const FormatException(
          'Allow location access to attach a GPS pin.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not capture GPS pin: $error');
    }
  }

  Future<void> _send() async {
    final threadId = _activeThread?['id'];
    if (threadId is! int ||
        _sending ||
        (_messageController.text.trim().isEmpty &&
            _photoBytes == null &&
            _latitude == null)) {
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _service.queueMessage(
        threadId: threadId,
        body: _messageController.text,
        photoBytes: _photoBytes,
        photoMime: _photoMime,
        latitude: _latitude,
        longitude: _longitude,
      );
      _messageController.clear();
      setState(() {
        _photoBytes = null;
        _photoMime = null;
        _latitude = null;
        _longitude = null;
      });
      await _loadMessages(threadId);
      await _loadThreads();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Message is saved locally but needs attention: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages / Dispatch'),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: _refreshCurrentConversation,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _connectionBanner(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: _MessengerNotice(message: _error!, isError: true),
              ),
            if (_loading && _threads.isEmpty)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else ...[
              _threadSelector(),
              Expanded(
                child: _activeThread == null
                    ? const Center(
                        child: Text(
                          'No dispatch channels yet. Your supervisor can open a project channel or support chat.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : Column(
                        children: [
                          _conversationHeading(),
                          Expanded(child: _messageList()),
                          _composer(),
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _connectionBanner() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    color: _online ? const Color(0xFFE9F6EE) : const Color(0xFFFFF3DF),
    child: Row(
      children: [
        Icon(
          _online ? Icons.lock_outline : Icons.cloud_off_outlined,
          size: 16,
          color: _online ? const Color(0xFF28764A) : const Color(0xFF986213),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _online
                ? (_connectionStatus ??
                      'Encrypted dispatch; messages sync when online')
                : 'Offline — replies are encrypted and queued on this device',
            style: const TextStyle(fontSize: 11),
          ),
        ),
      ],
    ),
  );

  Widget _threadSelector() => SizedBox(
    height: 88,
    child: _threads.isEmpty
        ? const Center(child: Text('No project channels or support chats yet.'))
        : ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: _threads.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final thread = _threads[index];
              final selected = thread['id'] == _activeThread?['id'];
              final unread = thread['unread_count'] as int? ?? 0;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _openThread(thread),
                child: Container(
                  width: 210,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFFE7F1F7) : Colors.white,
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF4F7894)
                          : const Color(0xFFE2E6EA),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        thread['kind'] == 'project_broadcast'
                            ? Icons.campaign_outlined
                            : Icons.support_agent,
                        color: const Color(0xFFB4232F),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              thread['title'] as String? ?? 'Dispatch',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              thread['project_name'] as String? ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      if (unread > 0)
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: const Color(0xFF1F8A78),
                          child: Text(
                            '$unread',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
  );

  Widget _conversationHeading() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    color: const Color(0xFFF0F2F4),
    child: Text(
      '${_activeThread?['title'] ?? 'Dispatch'} · ${_activeThread?['project_name'] ?? ''}',
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
    ),
  );

  Widget _messageList() {
    if (_messages.isEmpty) {
      return const Center(
        child: Text('No messages yet. Send a text, photo or GPS pin.'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        final own = message['sender_id'] == widget.user.id;
        final queued = message['delivery_status'] == 'queued';
        final localBytes = message['local_photo_bytes'];
        final photoUrl = message['photo_url'] as String?;
        final latitude = (message['latitude'] as num?)?.toDouble();
        final longitude = (message['longitude'] as num?)?.toDouble();
        final submissionId = (message['submission_id'] as num?)?.toInt();
        return Align(
          alignment: own ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: own ? const Color(0xFFE8F4F2) : Colors.white,
              border: Border.all(color: const Color(0xFFE1E5E8)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message['sender_name'] as String? ?? 'Field team',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
                if ((message['body'] as String? ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(message['body'] as String),
                  ),
                if (submissionId != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Interview reference · Submission #$submissionId',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF986213),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (localBytes is Uint8List)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Image.memory(
                      localBytes,
                      height: 150,
                      fit: BoxFit.cover,
                    ),
                  )
                else if (photoUrl != null)
                  _remotePhoto(photoUrl),
                if (latitude != null && longitude != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '⌖ GPS pin · ${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF28776E),
                      ),
                    ),
                  ),
                if (queued)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Saved on device · waiting to send',
                      style: TextStyle(fontSize: 10, color: Color(0xFF986213)),
                    ),
                  )
                else if (own)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      (message['read_count'] as int? ?? 0) > 0
                          ? 'Read by ${message['read_count']}'
                          : 'Sent',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF28776E),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _remotePhoto(String path) => FutureBuilder<Uint8List>(
    future: _photoCache.putIfAbsent(
      path,
      () => widget.api.messengerPhotoBytes(path),
    ),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Photo could not be loaded.',
            style: TextStyle(fontSize: 10),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Padding(
          padding: EdgeInsets.only(top: 8),
          child: SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Image.memory(snapshot.data!, height: 150, fit: BoxFit.cover),
      );
    },
  );

  Widget _composer() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
    child: Column(
      children: [
        if (_photoBytes != null || _latitude != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              children: [
                if (_photoBytes != null)
                  Chip(
                    label: const Text('Photo attached'),
                    onDeleted: () => setState(() {
                      _photoBytes = null;
                      _photoMime = null;
                    }),
                  ),
                if (_latitude != null)
                  Chip(
                    label: const Text('GPS pin attached'),
                    onDeleted: () => setState(() {
                      _latitude = null;
                      _longitude = null;
                    }),
                  ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: 'Attach field photo',
              onPressed: _sending ? null : _choosePhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
            ),
            IconButton(
              tooltip: 'Attach current GPS',
              onPressed: _sending ? null : _captureGps,
              icon: const Icon(Icons.location_on_outlined),
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                maxLength: 4000,
                decoration: const InputDecoration(
                  hintText: 'Write a field update…',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              tooltip: _sending ? 'Sending' : 'Send message',
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ],
    ),
  );
}

class _MessengerNotice extends StatelessWidget {
  const _MessengerNotice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: isError ? const Color(0xFFFFECEC) : const Color(0xFFE9F6EE),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      message,
      style: TextStyle(
        color: isError ? const Color(0xFF9A1E2A) : const Color(0xFF28764A),
        fontSize: 11,
      ),
    ),
  );
}
