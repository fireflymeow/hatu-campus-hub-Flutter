import '../plugins/plugin_package.dart';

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
      'Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 '
      'Chrome/131.0 Mobile Safari/537.36 DingTalk/7.6.0';

  static const submitBorrow = '/teacher/saveborrowingClassrooms';
  static const accountProfile = '/student/my';
  static const realtimeOnly = {
    '/student/getIdleClassroom',
    '/nodeLIst',
    '/selectReviewer',
  };
  static const featureReads = {
    accountProfile,
    '/student/executionPlan',
    '/semesterList',
    '/noticeList',
    '/student/termGPA',
    '/currentTerm',
    '/student/myBorrowingClassrooms',
    '/campusList',
    '/tchBuildingList',
    '/getGgjxzlDate',
    '/getzzdzdb',
    ...realtimeOnly,
  };

  static void checkFeature(String path, Map<String, String> params) {
    if (!featureReads.contains(path) ||
        (path == accountProfile && params.isNotEmpty) ||
        (path == '/getzzdzdb' &&
            (params.length != 1 || params['table'] != 'zzdjslx'))) {
      throw ArgumentError('Unsupported school feature query');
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
