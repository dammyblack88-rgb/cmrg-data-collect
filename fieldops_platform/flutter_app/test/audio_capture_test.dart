import 'package:cmrg_data_collect/data/audio_capture.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('estimates recording duration from configured AAC bitrate', () {
    expect(estimatedAudioDurationSeconds(audioBitRate * 10 ~/ 8), 10);
    expect(estimatedAudioDurationSeconds(0), 0);
    expect(maxAudioPayloadBytes, 25 * 1024 * 1024);
  });
}
