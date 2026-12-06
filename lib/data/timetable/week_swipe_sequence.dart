class WeekSwipeSequence {
  int _direction = 0;
  int _firstAt = 0;

  bool register(int direction, int atMillis) {
    if (direction == 0) {
      _direction = 0;
      return false;
    }
    final elapsed = atMillis - _firstAt;
    if (direction == _direction && elapsed >= 0 && elapsed <= 2000) {
      _direction = 0;
      return true;
    }
    _direction = direction;
    _firstAt = atMillis;
    return false;
  }
}

int? adjacentTeachingWeek(List<int> weeks, int selected, int direction) {
  final current = weeks.indexOf(selected);
  final next = current + direction.sign;
  if (direction == 0 || current < 0 || next < 0 || next >= weeks.length) {
    return null;
  }
  return weeks[next];
}
