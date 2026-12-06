import 'package:dio/dio.dart';

import '../app/feature_reader.dart';
import '../classroom/classroom_query.dart';
import '../classroom/classroom_repository.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import 'borrow_protocol.dart';

class BorrowSetup {
  const BorrowSetup({required this.nodes, required this.reviewers});

  final List<int> nodes;
  final List<BorrowReviewer> reviewers;

  List<String> get defaultReviewerIds =>
      List.unmodifiable(reviewers.map((reviewer) => reviewer.id));
}

class BorrowRepository {
  BorrowRepository(this._reader) : _classrooms = ClassroomRepository(_reader);

  final FeatureReader _reader;
  final ClassroomRepository _classrooms;

  Future<BorrowSetup> loadSetup(
    String roomId, {
    required CancelToken token,
  }) async {
    final generation = _reader.featureGeneration;
    bool current() =>
        _reader.featureGeneration == generation && !token.isCancelled;
    final nodes = await _nodes(token, current);
    final reviewers = await _reviewers(roomId, token, current);
    return BorrowSetup(nodes: nodes, reviewers: reviewers);
  }

  Future<void> verify(
    BorrowConfirmation confirmation, {
    required CancelToken token,
    required bool Function() isCurrent,
  }) async {
    final draft = confirmation.draft;
    final nodes = await _nodes(token, isCurrent);
    if (!nodes.contains(draft.start) || !nodes.contains(draft.end)) {
      throw const BorrowException(BorrowProblem.invalidPeriods);
    }
    final rooms = await _classrooms.idleRooms(
      ClassroomQuerySnapshot(
        date: draft.date,
        start: draft.start,
        end: draft.end,
      ),
      cancelToken: token,
    );
    _check(isCurrent);
    if (!rooms.any((room) => room.id == draft.roomId)) {
      throw const BorrowException(BorrowProblem.roomUnavailable);
    }
    final reviewers = await _reviewers(draft.roomId, token, isCurrent);
    final ids = reviewers.map((reviewer) => reviewer.id).toSet();
    if (!draft.reviewerIds.every(ids.contains)) {
      throw const BorrowException(BorrowProblem.reviewersChanged);
    }
  }

  Future<List<int>> _nodes(CancelToken token, bool Function() current) async {
    _check(current);
    final result = await _classrooms.nodes(cancelToken: token);
    _check(current);
    if (!result.studentCanBorrow) {
      throw const BorrowException(BorrowProblem.permissionDenied);
    }
    return result.nodes;
  }

  Future<List<BorrowReviewer>> _reviewers(
    String roomId,
    CancelToken token,
    bool Function() current,
  ) async {
    _check(current);
    final FeatureResponse response = await _reader.requestFeature(
      BorrowProtocol.reviewersPath,
      BorrowProtocol.reviewerQuery(roomId),
      validate: BorrowProtocol.reviewers,
      allowFallback: false,
      cancelToken: token,
    );
    _check(current);
    return BorrowProtocol.reviewers(response.body);
  }

  void _check(bool Function() current) {
    if (!current()) throw const SchoolRequestCancelled();
  }
}
