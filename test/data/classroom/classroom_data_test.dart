import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_parser.dart';
import 'package:hatucampushub/data/classroom/classroom_query.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/week_date.dart';

void main() {
  final date = WeekDate.parse('2026-10-12');

  test('quickModesAndRoomTypesUseVerifiedSchoolContracts', () {
    for (final mode in ['M', 'A', 'E', 'allday']) {
      final query = ClassroomQuerySnapshot(
        date: date,
        start: 1,
        end: 1,
        campus: const ClassroomChoice('east', '东'),
        building: const ClassroomChoice('A', 'A栋'),
        quickMode: mode,
      );
      expect(query.parameters(), {
        'date': '2026-10-12',
        'nodeId': mode,
        'campusId': 'east',
        'buildingId': 'A',
      });
    }
    expect(
      () => ClassroomQuerySnapshot(
        date: date,
        start: 1,
        end: 1,
        quickMode: 'noon',
      ).parameters(),
      throwsArgumentError,
    );
    expect(
      ClassroomQuerySnapshot(
        date: date,
        start: 1,
        end: 1,
        roomType: const ClassroomChoice('lecture', '普通'),
      ).parameters()['jslx'],
      'lecture',
    );
    expect(
      ClassroomQuerySnapshot(date: date, start: 1, end: 1).parameters(),
      isNot(contains('jslx')),
    );
    expect(
      ClassroomParser.choices(
        const {
          'data': [
            {'dm': '1', 'dmmc': '普通教室'},
          ],
        },
        'dm',
        'dmmc',
      ),
      [const ClassroomChoice('1', '普通教室')],
    );
  });

  test('studentBuildingGroupsFlattenIntoRoomsWithActualApplicationIds', () {
    final rooms = ClassroomParser.rooms(const {
      'data': [
        {
          'teachingBuildingName': '合成楼',
          'classroomList': [
            {
              'classroomId': 'room1',
              'classroomname': '101',
              'classroomnumber': 'A101',
              'seatnumber': 50,
            },
            {'classroomId': 'room2', 'classroomname': '102'},
          ],
        },
        {'teachingBuildingName': '空楼', 'classroomList': <Object?>[]},
      ],
    });
    expect(rooms, hasLength(2));
    expect(rooms[0].id, 'room1');
    expect(rooms[0].name, '101');
    expect(rooms[0].building, '合成楼');
    expect(rooms[0].number, 'A101');
    expect(rooms[0].capacity, '50');
    expect(rooms[0].campus, '');
    expect(
      () => ClassroomParser.rooms(const {
        'data': [
          {'classroomList': <String, Object?>{}},
        ],
      }),
      throwsA(isA<ClassroomPayloadException>()),
    );
  });

  test('borrowerSearchAndStatusFiltersCombineWithoutInventingStates', () {
    final rows = ClassroomParser.records(const {
      'data': [
        {'courseName': '自习', 'jsmc': 'A101', 'state': '待审核', 'remarks': '社团活动'},
        {'courseName': '培训', 'jsmc': 'B201', 'state': '审核通过'},
        {'courseName': '无状态', 'state': null},
      ],
    });
    expect(filterClassroomBorrowRecords(rows, '', null), hasLength(3));
    expect(
      filterClassroomBorrowRecords(rows, ' a101 ', '待审核').single.title,
      '自习',
    );
    expect(filterClassroomBorrowRecords(rows, '社团', null).single.title, '自习');
    expect(filterClassroomBorrowRecords(rows, 'a101', '审核通过'), isEmpty);
    expect(filterClassroomBorrowRecords(rows, '', '').single.title, '无状态');
  });

  test('readOnlyDetailsPreserveSchoolValuesAndMissingFieldsStayEmpty', () {
    final records = ClassroomParser.records(const {
      'data': [
        {'jsmc': '合成教室', 'remarks': '合成备注', 'phone': 'synthetic-contact'},
        <String, Object?>{},
      ],
    });
    expect(records[0].room, '合成教室');
    expect(records[0].remarks, '合成备注');
    expect(records[0].contact, 'synthetic-contact');
    expect(records[1].room, '');
    final rooms = ClassroomParser.rooms(const {
      'data': [
        {'testSeatNumber': 40},
        <String, Object?>{},
      ],
    });
    expect(rooms[0].examCapacity, '40');
    expect(rooms[0].campus, '');
    expect(rooms[1].examCapacity, '');
  });

  test('studentRangeUsesOfficialConcatenatedNodeNames', () {
    final result = ClassroomQuerySnapshot(
      date: date,
      start: 1,
      end: 2,
      campus: const ClassroomChoice('campus', '校区'),
      building: const ClassroomChoice('building', '楼'),
    ).parameters();
    expect(result['nodeId'], '12');
    expect(result['date'], '2026-10-12');
    expect(result['campusId'], 'campus');
    expect(result['buildingId'], 'building');
    expect(
      ClassroomQuerySnapshot(
        date: date,
        start: 10,
        end: 12,
      ).parameters()['nodeId'],
      '1012',
    );
  });

  test('reversedRangeCannotReachSchool', () {
    expect(() => classroomNodeNumber(5, 3), throwsArgumentError);
  });

  test('classroomAndStudentRecordFieldsMatchFrontendAndPreserveStatus', () {
    final rooms = ClassroomParser.rooms(const {
      'data': [
        {
          'classroomName': 'A101',
          'teachingBuildingName': '教学楼',
          'classroomNumber': '001',
          'seatNumber': 80,
        },
      ],
    });
    final room = rooms.single;
    expect(room.name, 'A101');
    expect(room.building, '教学楼');
    expect(room.number, '001');
    expect(room.capacity, '80');
    expect(room.campus, '');
    final records = ClassroomParser.records(const {
      'data': [
        {
          'courseName': '自习',
          'weekly': '5',
          'dayweek': '三',
          'node': '3-4',
          'campus': '东校区',
          'tchBuilding': 'A栋',
          'classroomCapacity': 40,
          'state': '待审核',
        },
      ],
    });
    expect(records.single.status, '待审核');
    expect(records.single.node, '3-4');
    expect(records.single.capacity, '40');
    expect(
      ClassroomRepository.borrowRecordsPath.startsWith('/student/'),
      isTrue,
    );
  });

  test('malformedResponseIsNotMistakenForEmptyClassrooms', () {
    expect(
      () => ClassroomParser.rooms(const {'data': <String, Object?>{}}),
      throwsA(isA<ClassroomPayloadException>()),
    );
    expect(
      () => ClassroomParser.rooms(const {'code': '1'}),
      throwsA(isA<ClassroomPayloadException>()),
    );
    expect(ClassroomParser.rooms(const {'data': <Object?>[]}), isEmpty);
  });

  test('choicesIgnoreInvalidIdsAndNodesUseNamesInsteadOfOpaqueIds', () {
    final choices = ClassroomParser.choices(
      const {
        'data': [
          {'campusId': null, 'campusName': '无效'},
          {'campusId': 'null', 'campusName': '也无效'},
          {'campusId': 'c1', 'campusName': '东区'},
        ],
      },
      'campusId',
      'campusName',
    );
    expect(choices, [const ClassroomChoice('c1', '东区')]);
    final nodes = ClassroomParser.nodes(const {
      'data': [
        {'nodeId': 'opaque', 'nodeName': '2'},
        {'nodeName': '1'},
        {'nodeName': '2'},
        {'nodeName': '+3'},
        {'nodeName': '0'},
      ],
      'studentCanBorrow': '1',
    });
    expect(nodes.nodes, [1, 2]);
    expect(nodes.studentCanBorrow, isTrue);
    expect(
      ClassroomParser.nodes(const {
        'data': [
          {'nodeName': '1'},
        ],
        'studentCanBorrow': 'true',
      }).studentCanBorrow,
      isFalse,
    );
  });
}
