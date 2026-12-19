class InterviewTimingClock {
  InterviewTimingClock({
    required DateTime startedAt,
    int accumulatedActiveSeconds = 0,
    DateTime? activeSegmentStartedAt,
    bool paused = false,
  }) : startedAt = startedAt.toUtc(),
       _accumulatedActiveSeconds = accumulatedActiveSeconds,
       _paused = paused,
       _activeSegmentStartedAt = paused
           ? null
           : (activeSegmentStartedAt ?? startedAt).toUtc() {
    if (accumulatedActiveSeconds < 0) {
      throw ArgumentError.value(
        accumulatedActiveSeconds,
        'accumulatedActiveSeconds',
        'Must not be negative.',
      );
    }
  }

  final DateTime startedAt;
  int _accumulatedActiveSeconds;
  DateTime? _activeSegmentStartedAt;
  bool _paused;

  bool get isPaused => _paused;

  int activeSecondsAt(DateTime at) {
    final segmentStart = _activeSegmentStartedAt;
    final segmentSeconds = segmentStart == null
        ? 0
        : at.toUtc().difference(segmentStart).inSeconds;
    return _accumulatedActiveSeconds +
        (segmentSeconds < 0 ? 0 : segmentSeconds);
  }

  int elapsedSecondsAt(DateTime at) {
    final seconds = at.toUtc().difference(startedAt).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  bool pause(DateTime at) {
    if (_paused) return false;
    _accumulatedActiveSeconds = activeSecondsAt(at);
    _activeSegmentStartedAt = null;
    _paused = true;
    return true;
  }

  bool resume(DateTime at) {
    if (!_paused) return false;
    _activeSegmentStartedAt = at.toUtc();
    _paused = false;
    return true;
  }
}
