import '../plugins/plugin_package.dart';

/// 教务只读端点单条查询参数的白名单规则。
class FeatureParamRule {
  const FeatureParamRule({required this.validate, this.required = false});

  final bool Function(String value) validate;
  final bool required;
}

final _safeAsciiIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
final _semesterPattern = RegExp(r'^\d{4}-\d{4}-\d{1,2}$');
final _weekPattern = RegExp(r'^[1-9][0-9]?$');
final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
const _idleQuickNodes = {'M', 'A', 'E', 'allday'};
const _maxIdlePeriod = 30;
final _idleNumericNodePattern = RegExp(r'^[1-9][0-9]{1,3}$');
final _controlCharPattern = RegExp(r'[\x00-\x1f\x7f]');

bool _isSafeAsciiId(String value) => _safeAsciiIdPattern.hasMatch(value);

bool _isOptionalSafeAsciiId(String value) =>
    value.isEmpty || _isSafeAsciiId(value);

bool _isSemester(String value) => _semesterPattern.hasMatch(value);

bool _isOptionalSemester(String value) => value.isEmpty || _isSemester(value);

bool _isOptionalWeek(String value) {
  if (value.isEmpty) return true;
  if (!_weekPattern.hasMatch(value)) return false;
  final parsed = int.tryParse(value);
  return parsed != null && parsed >= 1 && parsed <= 60;
}

bool _isDate(String value) {
  if (!_datePattern.hasMatch(value)) return false;
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null || parsed.year < 1) return false;
  final formatted =
      '${parsed.year.toString().padLeft(4, '0')}-'
      '${parsed.month.toString().padLeft(2, '0')}-'
      '${parsed.day.toString().padLeft(2, '0')}';
  return formatted == value;
}

bool _isIdleNode(String value) {
  if (_idleQuickNodes.contains(value)) return true;
  if (!_idleNumericNodePattern.hasMatch(value)) return false;
  for (var split = 1; split < value.length; split++) {
    final first = value.substring(0, split);
    final last = value.substring(split);
    final start = int.tryParse(first);
    final end = int.tryParse(last);
    if (start != null &&
        end != null &&
        start.toString() == first &&
        end.toString() == last &&
        start >= 1 &&
        end >= start &&
        end <= _maxIdlePeriod) {
      return true;
    }
  }
  return false;
}

bool _isSafeSearchText(String value) =>
    value.length <= 128 && !_controlCharPattern.hasMatch(value);

bool _isTableZzdjslx(String value) => value == 'zzdjslx';

bool _isBinaryFlag(String value) => value == '0' || value == '1';

bool _isNoticeMsgType(String value) => value == '1' || value == '2';

bool _isGradeType(String value) =>
    value.isEmpty || value == '0' || value == '1';

bool _isBorrowYwCode(String value) => value == '007';

const _requiredIdRule = FeatureParamRule(
  validate: _isSafeAsciiId,
  required: true,
);
const _optionalIdRule = FeatureParamRule(validate: _isOptionalSafeAsciiId);
const _requiredSemesterRule = FeatureParamRule(
  validate: _isSemester,
  required: true,
);
const _optionalSemesterRule = FeatureParamRule(validate: _isOptionalSemester);
const _optionalWeekRule = FeatureParamRule(validate: _isOptionalWeek);
const _optionalSearchTextRule = FeatureParamRule(validate: _isSafeSearchText);

/// 根据激活课表/教务套组解析出的动态校端端点配置。
class ResolvedSchoolEndpoints {
  const ResolvedSchoolEndpoints({
    required this.webLogin,
    required this.apiBase,
    required this.driver,
    required this.schoolName,
    required this.allowedHosts,
    this.userAgent = SchoolEndpoints.userAgent,
    this.endpoint,
  });

  final String webLogin;
  final String apiBase;
  final String driver;
  final String schoolName;
  final List<String> allowedHosts;
  final String userAgent;
  final String? endpoint;
}

abstract final class SchoolEndpoints {
  static const webLogin = 'https://mjwxt.hatu.edu.cn/sjd/';
  static const apiBase = 'https://mjwxt.hatu.edu.cn/bzb_njwhd';
  static const userAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 7 Build/UQ1A.240205.004; wv) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
      'Chrome/126.0.6478.186 Mobile Safari/537.36 '
      'AliApp(DingTalk/7.6.0) com.alibaba.android.rimet/35648894 '
      'Channel/227200 language/zh-CN abi/64 UT4Aplus/0.2.25 colorScheme/light';

  static const submitBorrow = '/teacher/saveborrowingClassrooms';
  static const accountProfile = '/student/my';
  static const sessionProbePath = '/currentTerm';
  static const realtimeOnly = {
    '/student/getIdleClassroom',
    '/nodeLIst',
    '/selectReviewer',
    '/student/xsXjxx_ck',
  };

  /// 每个只读端点的允许参数键集合、必填标记与值校验规则。
  static const Map<String, Map<String, FeatureParamRule>> featureParamSpecs = {
    accountProfile: {},
    '/student/executionPlan': {'semester': _optionalIdRule},
    '/semesterList': {},
    '/noticeList': {'msgType': FeatureParamRule(validate: _isNoticeMsgType)},
    '/student/termGPA': {
      'semester': _optionalIdRule,
      'type': FeatureParamRule(validate: _isGradeType),
    },
    sessionProbePath: {},
    '/student/myBorrowingClassrooms': {},
    '/campusList': {},
    '/tchBuildingList': {'xqid': _optionalIdRule},
    '/getGgjxzlDate': {},
    '/getzzdzdb': {
      'table': FeatureParamRule(validate: _isTableZzdjslx, required: true),
    },
    '/student/examinationArrangement': {},
    '/student/socialTestScores': {},
    '/student/myExamination': {},
    '/student/getRelearn': {},
    '/student/ScoreRanking': {'xnxq01id': _optionalSemesterRule},
    '/student/additionalPoints': {},
    '/student/xsXjxx_ck': {},
    '/student/statueWaring': {
      'isCurrent': FeatureParamRule(validate: _isBinaryFlag, required: true),
    },
    '/student/warningDetail': {
      'warningId': _requiredIdRule,
      'dxid': _optionalIdRule,
    },
    '/student/statueAlienation': {},
    '/student/alinationDetail': {'alienationId': _requiredIdRule},
    '/student/targetAndExplain': {},
    '/student/guidanceTeaching': {},
    '/student/getAcademicProgress': {},
    '/student/teachingProgress': {'semester': _optionalSemesterRule},
    '/student/teachingMaterial': {
      'semester': _optionalSemesterRule,
      'nameOrAuthor': _optionalSearchTextRule,
      'courseName': _optionalSearchTextRule,
    },
    '/student/teachingCourse': {'semester': _requiredSemesterRule},
    '/student/getSycurriculum': {
      'week': _optionalWeekRule,
      'kbjcmsid': _optionalIdRule,
      'xnxqid': _optionalSemesterRule,
    },
    '/teachingWeek': {'semester': _optionalSemesterRule},
    '/Get_sjkbms': {},
    '/classcxtjList': {},
    '/annualMajorList': {
      'academyId': _requiredIdRule,
      'grade': _requiredIdRule,
    },
    '/classList': {
      'academyId': _requiredIdRule,
      'gradeId': _requiredIdRule,
      'majorId': _requiredIdRule,
    },
    '/classtimetable': {
      'classid': _requiredIdRule,
      'week': _optionalWeekRule,
      'kbjcmsid': _optionalIdRule,
      'semesterid': _optionalSemesterRule,
    },
    '/sys/getYfgggd': {},
    '/sys/getYfggck': {'ggid': _requiredIdRule},
    '/msgCenter': {},
    '/student/getIdleClassroom': {
      'date': FeatureParamRule(validate: _isDate, required: true),
      'nodeId': FeatureParamRule(validate: _isIdleNode, required: true),
      'campusId': _optionalIdRule,
      'buildingId': _optionalIdRule,
      'jslx': _optionalIdRule,
    },
    '/nodeLIst': {},
    '/selectReviewer': {
      'jsbh': _requiredIdRule,
      'ywcode': FeatureParamRule(validate: _isBorrowYwCode, required: true),
      'ywid': _optionalIdRule,
    },
  };

  static final Set<String> featureReads = Set.unmodifiable(
    featureParamSpecs.keys,
  );

  static void checkFeature(String path, Map<String, String> params) {
    final spec = featureParamSpecs[path];
    if (spec == null) {
      throw ArgumentError('Unsupported school feature query');
    }
    for (final MapEntry(:key, :value) in params.entries) {
      final rule = spec[key];
      if (rule == null || !rule.validate(value)) {
        throw ArgumentError('Unsupported school feature query');
      }
    }
    for (final MapEntry(:key, :value) in spec.entries) {
      if (value.required && !params.containsKey(key)) {
        throw ArgumentError('Unsupported school feature query');
      }
    }
  }

  /// 基于当前激活的插件套组解析教务登录与接口端点；未配置时回落到默认强智端点。
  static ResolvedSchoolEndpoints resolveFromSuite(HatuPluginSuite? suite) {
    final tt = suite?.contributes.timetable;
    if (tt == null) {
      return const ResolvedSchoolEndpoints(
        webLogin: webLogin,
        apiBase: apiBase,
        driver: 'qiangzhi_app',
        schoolName: '湖南应用技术学院',
        allowedHosts: ['hatu.edu.cn', 'mjwxt.hatu.edu.cn'],
      );
    }
    return ResolvedSchoolEndpoints(
      webLogin: tt.webLoginUrl.isNotEmpty ? tt.webLoginUrl : webLogin,
      apiBase: tt.apiBaseUrl.isNotEmpty ? tt.apiBaseUrl : apiBase,
      driver: tt.driver,
      schoolName: tt.schoolName,
      allowedHosts: suite!.effectiveAllowedHosts.isNotEmpty
          ? suite.effectiveAllowedHosts
          : const ['hatu.edu.cn', 'mjwxt.hatu.edu.cn'],
      endpoint: tt.endpoint,
    );
  }
}
