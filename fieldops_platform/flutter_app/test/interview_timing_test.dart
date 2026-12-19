import 'package:cmrg_data_collect/data/interview_timing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final startedAt = DateTime.utc(2026, 11, 20, 12);

  test(
    'excludes paused time from active duration but retains elapsed time',
    () {
      final clock = InterviewTimingClock(startedAt: startedAt);

      expect(
        clock.activeSecondsAt(startedAt.add(const Duration(seconds: 90))),
        90,
      );
      expect(clock.pause(startedAt.add(const Duration(seconds: 90))), isTrue);
      expect(
        clock.activeSecondsAt(startedAt.add(const Duration(minutes: 10))),
        90,
      );
      expect(
        clock.elapsedSecondsAt(startedAt.add(const Duration(minutes: 10))),
        600,
      );

      expect(clock.resume(startedAt.add(const Duration(minutes: 10))), isTrue);
      expect(
        clock.activeSecondsAt(startedAt.add(const Duration(minutes: 11))),
        150,
      );
    },
  );

  test('pause and resume transitions are idempotent', () {
    final clock = InterviewTimingClock(startedAt: startedAt);
    final pauseAt = startedAt.add(const Duration(seconds: 20));

    expect(clock.pause(pauseAt), isTrue);
    expect(clock.pause(pauseAt.add(const Duration(seconds: 5))), isFalse);
    expect(clock.activeSecondsAt(pauseAt.add(const Duration(seconds: 5))), 20);
    expect(clock.resume(pauseAt.add(const Duration(minutes: 1))), isTrue);
    expect(clock.resume(pauseAt.add(const Duration(minutes: 2))), isFalse);
  });

  test(
    'restored interviews start paused with only checkpointed active time',
    () {
      final clock = InterviewTimingClock(
        startedAt: startedAt,
        accumulatedActiveSeconds: 125,
        paused: true,
      );

      expect(clock.isPaused, isTrue);
      expect(
        clock.activeSecondsAt(startedAt.add(const Duration(hours: 1))),
        125,
      );
      clock.resume(startedAt.add(const Duration(hours: 1)));
      expect(
        clock.activeSecondsAt(
          startedAt.add(const Duration(hours: 1, seconds: 8)),
        ),
        133,
      );
    },
  );

  test('clock changes cannot subtract previously recorded active time', () {
    final clock = InterviewTimingClock(
      startedAt: startedAt,
      accumulatedActiveSeconds: 40,
      activeSegmentStartedAt: startedAt.add(const Duration(minutes: 5)),
    );

    expect(clock.activeSecondsAt(startedAt), 40);
    expect(clock.elapsedSecondsAt(startedAt), 0);
  });
}
