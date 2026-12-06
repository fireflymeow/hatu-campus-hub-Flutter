import 'dart:math' as math;

import '../core/course.dart';

typedef CourseSpan = ({Course course, int start, int length});

class SpanCluster {
  SpanCluster(this.start, this.end, Iterable<CourseSpan> spans)
    : spans = List.unmodifiable(spans);

  final int start;
  final int end;
  final List<CourseSpan> spans;
}

Iterable<List<int>> consecutiveRuns(Iterable<int> values) sync* {
  var run = <int>[];
  for (final value in values) {
    if (run.isNotEmpty && value != run.last + 1) {
      yield run;
      run = [];
    }
    run.add(value);
  }
  if (run.isNotEmpty) yield run;
}

List<CourseSpan> courseSpans(Iterable<Course> courses, List<int> periods) {
  final rows = {
    for (var index = 0; index < periods.length; index++) periods[index]: index,
  };
  return [
    for (final course in courses)
      for (final run in consecutiveRuns(
        course.periods.map((period) => rows[period]).nonNulls.toList()..sort(),
      ))
        (course: course, start: run.first, length: run.length),
  ];
}

List<SpanCluster> spanClusters(Iterable<CourseSpan> spans) {
  final ordered = spans.toList()..sort((a, b) => a.start.compareTo(b.start));
  final clusters = <SpanCluster>[];
  var group = <CourseSpan>[];
  var end = 0;
  for (final span in ordered) {
    if (group.isNotEmpty && end <= span.start) {
      clusters.add(SpanCluster(group.first.start, end, group));
      group = [];
    }
    end = group.isEmpty
        ? span.start + span.length
        : math.max(end, span.start + span.length);
    group.add(span);
  }
  if (group.isNotEmpty) {
    clusters.add(SpanCluster(group.first.start, end, group));
  }
  return clusters;
}
