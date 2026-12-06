import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/feature_reader.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/classroom/classroom_query.dart';
import 'package:hatucampushub/data/classroom/classroom_repository.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';

class _Reader implements FeatureReader {
  _Reader(this.handler);

  final Future<FeatureResponse> Function(String path) handler;

  @override
  int get featureGeneration => 1;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => null;

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    final response = await handler(path);
    validate(response.body);
    return response;
  }
}

void main() {
  final query = ClassroomQuerySnapshot(
    date: WeekDate.parse('2026-11-24'),
    start: 1,
    end: 2,
  );

  test('idleAndNodesStayLiveAndRejectCache', () async {
    final cached = _Reader(
      (_) async => FeatureResponse(const {
        'data': <Object?>[],
      }, meta: const ResponseMeta(cachedAt: 5)),
    );
    await expectLater(
      ClassroomRepository(cached).idleRooms(query),
      throwsA(isA<SchoolResponseException>()),
    );
    final failed = _Reader(
      (_) async => FeatureResponse(const {
        'data': <Object?>[],
        'studentCanBorrow': '1',
      }, meta: const ResponseMeta(refreshFailed: true)),
    );
    await expectLater(
      ClassroomRepository(failed).nodes(),
      throwsA(isA<SchoolResponseException>()),
    );
    final authenticated = _Reader(
      (_) async => FeatureResponse(const {
        'data': <Object?>[],
      }, meta: const ResponseMeta(authenticationFailed: true)),
    );
    await expectLater(
      ClassroomRepository(authenticated).idleRooms(query),
      throwsA(isA<SchoolAuthenticationException>()),
    );
  });

  test('freshIdleRoomsAreReturnedAndBorrowRecheckUsesEmptyCampus', () async {
    Map<String, String>? asked;
    final reader = _Reader((path) async {
      return FeatureResponse(const {
        'data': [
          {'classroomId': 'room-1', 'classroomName': 'A101'},
        ],
      });
    });
    final repo = ClassroomRepository(
      _CapturingReader(reader, (params) => asked = params),
    );
    final rooms = await repo.idleRooms(query);
    expect(rooms.single.id, 'room-1');
    expect(asked?['campusId'], '');
    expect(asked?['buildingId'], '');
    expect(asked?['nodeId'], '12');
  });
}

class _CapturingReader implements FeatureReader {
  _CapturingReader(this._inner, this._capture);

  final _Reader _inner;
  final void Function(Map<String, String> params) _capture;

  @override
  int get featureGeneration => _inner.featureGeneration;

  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) => _inner.cachedFeature(path, params, validate: validate);

  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) {
    _capture(params);
    return _inner.requestFeature(
      path,
      params,
      validate: validate,
      allowFallback: allowFallback,
      cancelToken: cancelToken,
    );
  }
}
