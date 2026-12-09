enum SchoolResponseProblem {
  incomplete,
  unavailable,
  profileMismatch,
  missingLoginSession,
  studentsOnly,
}

final class SchoolResponseException implements Exception {
  const SchoolResponseException(this.problem);
  const SchoolResponseException.incomplete()
    : this(SchoolResponseProblem.incomplete);
  const SchoolResponseException.unavailable()
    : this(SchoolResponseProblem.unavailable);

  final SchoolResponseProblem problem;
}

final class SchoolAuthenticationException implements Exception {
  const SchoolAuthenticationException({this.requiresSessionProbe = false});

  /// 服务端仅返回“未授权”类消息时，需探测控制端点以区分会话失效与单接口未开放。
  final bool requiresSessionProbe;
}

final class SchoolLoginException implements Exception {
  const SchoolLoginException({this.needsCaptcha = false});

  final bool needsCaptcha;
}

final class SchoolNetworkException implements Exception {
  const SchoolNetworkException();
}

final class SchoolRateLimitException implements Exception {
  const SchoolRateLimitException(this.retryAfterMillis);

  final int retryAfterMillis;
}

final class SchoolRequestCancelled implements Exception {
  const SchoolRequestCancelled();
}

final class BorrowRejectedException implements Exception {
  const BorrowRejectedException({this.authentication = false, this.reason});

  final bool authentication;
  final String? reason;
}

final class BorrowSubmissionUnknownException implements Exception {
  const BorrowSubmissionUnknownException();
}
