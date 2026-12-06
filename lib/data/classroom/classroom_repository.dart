import 'package:dio/dio.dart';

import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/response_meta.dart';
import '../core/school_errors.dart';
import '../core/week_date.dart';
import 'classroom_models.dart';
import 'classroom_parser.dart';
import 'classroom_query.dart';

class ClassroomRepository {
  const ClassroomRepository(this.reader);

  static const idlePath = '/student/getIdleClassroom';
  static const borrowRecordsPath = '/student/myBorrowingClassrooms';
  static const nodesPath = '/nodeLIst';
  static const campusesPath = '/campusList';
  static const buildingsPath = '/tchBuildingList';
  static const datesPath = '/getGgjxzlDate';
  static const typesPath = '/getzzdzdb';

  final FeatureReader reader;

  Future<ClassroomNodes> nodes({CancelToken? cancelToken}) => _read(
    nodesPath,
    ClassroomParser.nodes,
    realtime: true,
    cancelToken: cancelToken,
  );

  Future<List<ClassroomChoice>> campuses({CancelToken? cancelToken}) => _read(
    campusesPath,
    (body) => ClassroomParser.choices(body, 'campusId', 'campusName'),
    cancelToken: cancelToken,
  );

  Future<List<ClassroomChoice>> buildings(
    String campusId, {
    CancelToken? cancelToken,
  }) => _read(
    buildingsPath,
    (body) => ClassroomParser.choices(body, 'buildingId', 'buildingName'),
    params: {'xqid': campusId},
    cancelToken: cancelToken,
  );

  Future<List<ClassroomChoice>> roomTypes({CancelToken? cancelToken}) => _read(
    typesPath,
    (body) => ClassroomParser.choices(body, 'dm', 'dmmc'),
    params: const {'table': 'zzdjslx'},
    cancelToken: cancelToken,
  );

  Future<WeekDate?> endDate({CancelToken? cancelToken}) =>
      _read(datesPath, ClassroomParser.endDate, cancelToken: cancelToken);

  Future<List<AvailableClassroom>> idleRooms(
    ClassroomQuerySnapshot query, {
    CancelToken? cancelToken,
  }) => _read(
    idlePath,
    ClassroomParser.rooms,
    params: query.parameters(),
    realtime: true,
    cancelToken: cancelToken,
  );

  Future<({List<ClassroomBorrowRecord> records, ResponseMeta meta})>
  borrowRecords({CancelToken? cancelToken}) async {
    final response = await reader.requestFeature(
      borrowRecordsPath,
      const {},
      validate: ClassroomParser.records,
      cancelToken: cancelToken,
    );
    return (
      records: ClassroomParser.records(response.body),
      meta: response.meta,
    );
  }

  Future<T> _read<T>(
    String path,
    T Function(JsonObject) parse, {
    Map<String, String> params = const {},
    bool realtime = false,
    CancelToken? cancelToken,
  }) async {
    final response = await reader.requestFeature(
      path,
      params,
      validate: parse,
      allowFallback: !realtime,
      cancelToken: cancelToken,
    );
    if (realtime) {
      if (response.meta.authenticationFailed) {
        throw const SchoolAuthenticationException();
      }
      if (response.meta.cachedAt > 0 || response.meta.refreshFailed) {
        throw const SchoolResponseException.unavailable();
      }
    }
    return parse(response.body);
  }
}
