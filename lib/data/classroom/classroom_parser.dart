import '../core/feature_response.dart';
import '../core/school_parser.dart';
import '../core/week_date.dart';
import 'classroom_models.dart';

/// 教室载荷不是对象数组。文案走 [classroomMalformed]。
final class ClassroomPayloadException implements Exception {
  const ClassroomPayloadException();
}

abstract final class ClassroomParser {
  static List<JsonObject> _rows(JsonObject body) {
    final data = body['data'];
    if (data is! List<Object?>) throw const ClassroomPayloadException();
    return [for (final item in data) _row(item)];
  }

  static JsonObject _row(Object? value) =>
      value is JsonObject ? value : throw const ClassroomPayloadException();

  static String _text(JsonObject value, String key) {
    final text = SchoolParser.text(value, key);
    return text == 'null' ? '' : text;
  }

  static String _roomText(JsonObject row, String primary, String fallback) {
    final text = _text(row, primary);
    return text.trim().isEmpty ? _text(row, fallback) : text;
  }

  static List<ClassroomChoice> choices(
    JsonObject body,
    String id,
    String label,
  ) {
    return List.unmodifiable(
      _rows(body)
          .map((row) => ClassroomChoice(_text(row, id), _text(row, label)))
          .where(
            (choice) =>
                choice.id.trim().isNotEmpty && choice.label.trim().isNotEmpty,
          ),
    );
  }

  static final _digits = RegExp(r'^[0-9]+$');

  static ClassroomNodes nodes(JsonObject body) {
    final numbers =
        _rows(body)
            .map((row) => _text(row, 'nodeName'))
            .where(_digits.hasMatch)
            .map(int.parse)
            .where((node) => node >= 1 && node <= 99)
            .toSet()
            .toList()
          ..sort();
    return ClassroomNodes(
      numbers,
      studentCanBorrow: _text(body, 'studentCanBorrow') == '1',
    );
  }

  static WeekDate? endDate(JsonObject body) {
    final rows = _rows(body);
    if (rows.isEmpty) return null;
    final text = _text(rows.first, 'endDate');
    if (text.length < 10) return null;
    try {
      return WeekDate.parse(text.substring(0, 10));
    } on FormatException {
      return null;
    }
  }

  static List<AvailableClassroom> rooms(JsonObject body) {
    final rooms = <AvailableClassroom>[];
    for (final row in _rows(body)) {
      final building = _text(row, 'teachingBuildingName');
      if (!row.containsKey('classroomList')) {
        rooms.add(
          AvailableClassroom(
            building: building,
            id: _text(row, 'classroomId'),
            name: _text(row, 'classroomName'),
            number: _text(row, 'classroomNumber'),
            capacity: _text(row, 'seatNumber'),
            examCapacity: _text(row, 'testSeatNumber'),
          ),
        );
        continue;
      }
      final children = row['classroomList'];
      if (children is! List<Object?>) throw const ClassroomPayloadException();
      for (final item in children) {
        final child = _row(item);
        rooms.add(
          AvailableClassroom(
            building: building,
            id: _text(child, 'classroomId'),
            name: _roomText(child, 'classroomname', 'classroomName'),
            number: _roomText(child, 'classroomnumber', 'classroomNumber'),
            capacity: _roomText(child, 'seatnumber', 'seatNumber'),
            examCapacity: _roomText(child, 'testseatnumber', 'testSeatNumber'),
            campus: _text(child, 'xqmc'),
          ),
        );
      }
    }
    return List.unmodifiable(rooms);
  }

  static List<ClassroomBorrowRecord> records(JsonObject body) =>
      List.unmodifiable(
        _rows(body).map(
          (row) => ClassroomBorrowRecord(
            title: _text(row, 'courseName'),
            week: _text(row, 'weekly'),
            day: _text(row, 'dayweek'),
            node: _text(row, 'node'),
            campus: _text(row, 'campus'),
            building: _text(row, 'tchBuilding'),
            capacity: _text(row, 'classroomCapacity'),
            status: _text(row, 'state'),
            room: _text(row, 'jsmc'),
            remarks: _text(row, 'remarks'),
            contact: _text(row, 'phone'),
          ),
        ),
      );
}
