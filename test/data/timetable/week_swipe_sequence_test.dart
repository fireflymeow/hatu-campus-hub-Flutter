import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/timetable/week_swipe_sequence.dart';

void main() {
  test('requiresTwoSameDirectionSwipesAndThenResets', () {
    final sequence = WeekSwipeSequence();
    expect(sequence.register(-1, 100), isFalse);
    expect(sequence.register(-1, 600), isTrue);
    expect(sequence.register(-1, 700), isFalse);
    expect(sequence.register(1, 800), isFalse);
    expect(sequence.register(1, 1000), isTrue);
  });

  test('expirationAndNonHorizontalGestureBreakThePair', () {
    final sequence = WeekSwipeSequence();
    expect(sequence.register(1, 100), isFalse);
    expect(sequence.register(1, 2201), isFalse);
    expect(sequence.register(0, 2300), isFalse);
    expect(sequence.register(1, 2400), isFalse);
    expect(sequence.register(1, 2500), isTrue);
    expect(sequence.register(1, 3000), isFalse);
    expect(sequence.register(1, 5000), isTrue);
  });

  test('相邻周使用学校提供的周次列表', () {
    const weeks = [1, 3, 6];
    expect(adjacentTeachingWeek(weeks, 3, 1), 6);
    expect(adjacentTeachingWeek(weeks, 3, -1), 1);
    expect(adjacentTeachingWeek(weeks, 6, 1), isNull);
    expect(adjacentTeachingWeek(weeks, 1, -1), isNull);
    expect(adjacentTeachingWeek(weeks, 5, 1), isNull);
    expect(adjacentTeachingWeek(weeks, 3, 0), isNull);
  });
}
