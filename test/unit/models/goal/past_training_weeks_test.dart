import 'package:flutter_test/flutter_test.dart';
import 'package:trainer_backend/trainer_backend.dart';

void main() {
  test('a page is read with its weeks, in the order of the server', () {
    Map<String, dynamic> week(String verdict, int streakLength) =>
        <String, dynamic>{
          'days': <Map<String, dynamic>>[
            <String, dynamic>{
              'day': '2026-11-23',
              'joker': null,
              'sessions': <Map<String, dynamic>>[],
            },
          ],
          'done_count': 1,
          'target_count': 1,
          'extra_count': 0,
          'verdict': verdict,
          'starts_next_week': false,
          'streak_length': streakLength,
        };

    final PastTrainingWeeks page = PastTrainingWeeks.fromJson(<String, dynamic>{
      'weeks': <Map<String, dynamic>>[week('met', 12), week('missed', 0)],
      'is_last_page': false,
    });

    expect(page.weeks.map((TrainingWeek w) => w.verdict), <TrainingWeekVerdict>[
      TrainingWeekVerdict.met,
      TrainingWeekVerdict.missed,
    ]);
    expect(page.weeks.first.streakLength, 12);
    expect(page.weeks.first.days.single.day, DateTime(2026, 11, 23));
    expect(page.isLastPage, isFalse);
  });

  test('a page without any week is the last one', () {
    final PastTrainingWeeks page = PastTrainingWeeks.fromJson(<String, dynamic>{
      'weeks': <Map<String, dynamic>>[],
      'is_last_page': true,
    });

    expect(page.weeks, isEmpty);
    expect(page.isLastPage, isTrue);
  });
}
