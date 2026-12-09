import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

enum StatusWarningScope {
  current('1'),
  all('0');

  const StatusWarningScope(this.paramValue);
  final String paramValue;
}

typedef StatusWarningItem = ({
  String warningId,
  String targetId,
  String semester,
  String majorName,
  String resultName,
  String createdTime,
  String targetName,
  String actualValue,
});

typedef StatusWarningDetail = ({
  String warningName,
  String semester,
  String majorName,
  String resultName,
});

typedef StatusAlienationItem = ({
  String alienationId,
  String semesterName,
  String alienationType,
  String auditState,
});

typedef StatusAlienationDetail = ({
  String semesterName,
  String alienationType,
  String reason,
  String newAcademy,
  String newMajor,
  String newClass,
  String newStudentStatus,
  String newInSchoolStatus,
  String oldAcademy,
  String oldMajor,
  String oldClass,
  String oldStudentStatus,
  String oldInSchoolStatus,
});

/// 解析 `/student/statueWaring`。
List<StatusWarningItem> parseStatusWarnings(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        warningId: readScalar(row, 'warningId').trim(),
        targetId: readScalar(row, 'dxid').trim(),
        semester: readScalar(row, 'semester').trim(),
        majorName: readScalar(row, 'majorName').trim(),
        resultName: stripHtmlText(readScalar(row, 'resultName')),
        createdTime: stripHtmlText(readScalar(row, 'tjsj')),
        targetName: readScalar(row, 'dxmc').trim(),
        actualValue: readScalar(row, 'sjz').trim(),
      ),
  ]);
}

/// 解析 `/student/warningDetail`（结构由前端 `/student/warnDetail` 源码推断）。
StatusWarningDetail? parseStatusWarningDetail(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return (
    warningName: readScalar(row, 'warningName').trim(),
    semester: readScalar(row, 'semester').trim(),
    majorName: readScalar(row, 'majorName').trim(),
    resultName: stripHtmlText(readScalar(row, 'resultName')),
  );
}

/// 解析 `/student/statueAlienation`。
List<StatusAlienationItem> parseStatusAlienations(JsonObject body) {
  final rows = featureArray(body).map(requireRow);
  return List.unmodifiable([
    for (final row in rows)
      (
        alienationId: readScalar(row, 'alienationId').trim(),
        semesterName: readScalar(row, 'semesterName').trim(),
        alienationType: readScalar(row, 'alienationType').trim(),
        auditState: readScalar(row, 'auditState').trim(),
      ),
  ]);
}

bool isAlienationApproved(StatusAlienationItem item) =>
    item.auditState == '通过' || item.auditState == '已通过';

/// 解析 `/student/alinationDetail`。
StatusAlienationDetail? parseStatusAlienationDetail(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return (
    semesterName: readScalar(row, 'semesterName').trim(),
    alienationType: readScalar(row, 'alienationType').trim(),
    reason: readScalar(row, 'alienatioReason').trim(),
    newAcademy: readScalar(row, 'newAcademy').trim(),
    newMajor: readScalar(row, 'newMajor').trim(),
    newClass: readScalar(row, 'newClass').trim(),
    newStudentStatus: readScalar(row, 'newStudentStatue').trim(),
    newInSchoolStatus: readScalar(row, 'newInschoolStatue').trim(),
    oldAcademy: readScalar(row, 'oldAcademy').trim(),
    oldMajor: readScalar(row, 'oldMajor').trim(),
    oldClass: readScalar(row, 'oldClass').trim(),
    oldStudentStatus: readScalar(row, 'oldStudent|Statue').trim(),
    oldInSchoolStatus: readScalar(row, 'oldInschoolStatue').trim(),
  );
}
