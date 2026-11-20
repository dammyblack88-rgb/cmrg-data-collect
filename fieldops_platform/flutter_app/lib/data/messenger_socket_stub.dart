import 'dart:async';

class MessengerLiveConnection {
  Stream<Map<String, dynamic>> get events => const Stream.empty();

  Future<void> close() async {}
}

Future<MessengerLiveConnection?> connectMessengerLive(
  Uri? baseUri,
  int organizationId,
  String token,
) async => null;
