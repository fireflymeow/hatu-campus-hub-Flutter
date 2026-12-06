class ClassroomChoice {
  const ClassroomChoice(this.id, this.label);

  /// 空 id 是学校参数里的「全部」。可见文案由界面本地化，不放在这里。
  static const all = ClassroomChoice('', '');

  final String id;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is ClassroomChoice && id == other.id && label == other.label;

  @override
  int get hashCode => Object.hash(id, label);
}

class ClassroomNodes {
  ClassroomNodes(Iterable<int> nodes, {required this.studentCanBorrow})
    : nodes = List.unmodifiable(nodes);

  final List<int> nodes;
  final bool studentCanBorrow;
}

class AvailableClassroom {
  const AvailableClassroom({
    this.name = '',
    this.building = '',
    this.number = '',
    this.capacity = '',
    this.examCapacity = '',
    this.id = '',
    this.campus = '',
  });

  final String name;
  final String building;
  final String number;
  final String capacity;
  final String examCapacity;
  final String id;
  final String campus;
}

class ClassroomBorrowRecord {
  const ClassroomBorrowRecord({
    this.title = '',
    this.week = '',
    this.day = '',
    this.node = '',
    this.campus = '',
    this.building = '',
    this.capacity = '',
    this.status = '',
    this.room = '',
    this.remarks = '',
    this.contact = '',
  });

  final String title;
  final String week;
  final String day;
  final String node;
  final String campus;
  final String building;
  final String capacity;
  final String status;
  final String room;
  final String remarks;
  final String contact;
}

List<AvailableClassroom> filterAvailableClassrooms(
  Iterable<AvailableClassroom> rooms,
  String search,
) {
  final term = search.trim().toLowerCase();
  return List.unmodifiable(
    rooms.where(
      (room) =>
          term.isEmpty ||
          [
            room.name,
            room.number,
            room.building,
            room.campus,
          ].any((field) => field.toLowerCase().contains(term)),
    ),
  );
}

List<ClassroomBorrowRecord> filterClassroomBorrowRecords(
  Iterable<ClassroomBorrowRecord> records,
  String search,
  String? status,
) {
  final term = search.trim().toLowerCase();
  return List.unmodifiable(
    records.where(
      (record) =>
          (status == null || record.status == status) &&
          (term.isEmpty ||
              [
                record.title,
                record.room,
                record.campus,
                record.building,
                record.remarks,
              ].any((field) => field.toLowerCase().contains(term))),
    ),
  );
}
