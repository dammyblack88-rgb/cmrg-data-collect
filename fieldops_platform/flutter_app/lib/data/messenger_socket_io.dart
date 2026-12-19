import 'dart:async';
import 'dart:convert';
import 'dart:io';

class MessengerLiveConnection {
  MessengerLiveConnection(this._socket);

  final WebSocket _socket;

  Stream<Map<String, dynamic>> get events => _socket
      .where((event) => event is String)
      .map((event) => jsonDecode(event as String))
      .where((event) => event is Map)
      .map((event) => (event as Map).cast<String, dynamic>());

  Future<void> close() => _socket.close();
}

Future<MessengerLiveConnection?> connectMessengerLive(
  Uri? baseUri,
  int organizationId,
  String token,
) async {
  if (baseUri == null) return null;
  final uri = baseUri
      .resolve('live/$organizationId')
      .replace(scheme: baseUri.scheme == 'https' ? 'wss' : 'ws');
  final socket = await WebSocket.connect(
    uri.toString(),
    protocols: ['cmrg-auth', token],
  ).timeout(const Duration(seconds: 8));
  if (socket.protocol != 'cmrg-auth') {
    await socket.close();
    throw const WebSocketException(
      'The server did not confirm the authenticated dispatch channel.',
    );
  }
  return MessengerLiveConnection(socket);
}
