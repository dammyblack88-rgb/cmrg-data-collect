const audioSampleRate = 24000;
const audioChannels = 1;
const audioBitRate = 64000;
const maxAudioPayloadBytes = 25 * 1024 * 1024;

int estimatedAudioDurationSeconds(int aacByteLength) =>
    aacByteLength * 8 ~/ audioBitRate;
