// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get gradeReadFailed => '成绩没同步上';

  @override
  String get noticeReadFailed => '通知没同步上';

  @override
  String get planReadFailed => '执行计划没同步上';

  @override
  String get noticeUntitled => '无标题通知';

  @override
  String get settingsAboutVersionUnavailable => '现在读不到版本号';

  @override
  String get settingsAccountSessionNotSaved => '登录状态未保存';

  @override
  String accountPluginSyncHint(String name) {
    return '登录后同步$name课程和作业';
  }

  @override
  String get appearanceGridAnimSharedAxisDesc => '横向平稳滑动并柔和淡入淡出';

  @override
  String get settingsAppearanceMode => '明暗模式';

  @override
  String get settingsAppearanceSystem => '跟随系统';

  @override
  String get settingsAppearanceLight => '浅色';

  @override
  String get settingsAppearanceDark => '深色';

  @override
  String get settingsAppearancePureBlack => '纯黑背景';

  @override
  String get settingsAppearanceSeed => '主题色';

  @override
  String get settingsAppearanceStyle => '色彩风格';

  @override
  String get settingsAppearanceVivid => '鲜明';

  @override
  String get settingsAppearanceTinted => '染色';

  @override
  String get settingsAppearanceSoft => '柔和';

  @override
  String get settingsAppearanceMonochrome => '单色';

  @override
  String get settingsAppearanceLiquidGlass => '液态玻璃';

  @override
  String get settingsAppearanceGlassNone => '关闭';

  @override
  String get settingsAppearanceGlassStandard => '标准';

  @override
  String get settingsAppearanceGlassUltra => '增强';

  @override
  String get settingsAppearanceTabAnimation => '页面切换动画';

  @override
  String get settingsAppearanceTabSlide => '滑动';

  @override
  String get settingsAppearanceTabFade => '淡入淡出';

  @override
  String get settingsAppearanceTextScale => '字号';

  @override
  String settingsAppearanceScalePercent(int percent) {
    return '$percent%';
  }

  @override
  String get settingsAppearanceLoadFailed => '无法读取显示设置，当前使用默认外观。';

  @override
  String get settingsAppearanceRetry => '重试';

  @override
  String get settingsAppearanceSaveFailed => '显示设置未保存，请重新选择。';

  @override
  String get uiBack => '返回';

  @override
  String get uiCancel => '取消';

  @override
  String get uiClearSearch => '清除搜索';

  @override
  String get uiClose => '关闭';

  @override
  String get uiCopy => '复制';

  @override
  String get uiCut => '剪切';

  @override
  String get uiDialog => '对话框';

  @override
  String get uiHidePassword => '隐藏密码';

  @override
  String get uiMore => '更多';

  @override
  String get uiNoSearchResults => '没有匹配的结果';

  @override
  String get uiPaste => '粘贴';

  @override
  String get uiReset => '重置';

  @override
  String get uiSearch => '搜索';

  @override
  String get uiSelect => '选中';

  @override
  String get uiSelectAll => '全选';

  @override
  String get uiShowLess => '收起';

  @override
  String get uiShowMore => '展开';

  @override
  String get uiShowPassword => '显示密码';

  @override
  String get uiSort => '排序';

  @override
  String get uiSubmit => '提交';

  @override
  String get appName => '湖应通';

  @override
  String get actionConfirm => '确定';

  @override
  String get commonErrorRetry => '刚才那一下没完成，再试一次。';

  @override
  String get schoolErrorSessionExpired => '教务会话已失效，请重新登录';

  @override
  String get schoolErrorLoginCaptcha => '请完成验证码后重新登录';

  @override
  String get schoolErrorLoginFailed => '登录未成功，请检查账号和密码';

  @override
  String get schoolErrorRateLimited => '教务这会儿太忙，等会儿再来。';

  @override
  String get schoolErrorNetwork => '教务那边连不上。先看看网络，再试一次。';

  @override
  String get coreActionCancel => '取消';

  @override
  String get coreActionSave => '保存';

  @override
  String get coreActionDontSave => '不保存';

  @override
  String get coreActionGotIt => '知道了';

  @override
  String get coreActionRelogin => '重新登录';

  @override
  String get coreWeekdayShort1 => '一';

  @override
  String get coreWeekdayShort2 => '二';

  @override
  String get coreWeekdayShort3 => '三';

  @override
  String get coreWeekdayShort4 => '四';

  @override
  String get coreWeekdayShort5 => '五';

  @override
  String get coreWeekdayShort6 => '六';

  @override
  String get coreWeekdayShort7 => '日';

  @override
  String get coreTabTimetable => '课表';

  @override
  String get coreTabSchedule => '日程';

  @override
  String get coreTabHomework => '作业';

  @override
  String get coreTabProfile => '我的';

  @override
  String get coreSaveCredentialsTitle => '保存账号密码？';

  @override
  String get coreSaveCredentialsBody =>
      '保存后可自动更新课表与成绩；密码使用本机硬件密钥加密，不会上传或写入日志。不保存则下次打开需重新登录。';

  @override
  String get coreSaveCredentialsDebugBody =>
      '保存后可自动更新课表与成绩。密码优先使用本机硬件密钥加密，设备不支持时，debug 版改用软件加密。密码不会上传或写入日志。不保存则下次打开需重新登录。';

  @override
  String get coreCredentialsNotClearedTitle => '登录信息未清除';

  @override
  String get coreCredentialsNotSavedTitle => '密码未保存';

  @override
  String get coreLogoutConfirm => '确认退出';

  @override
  String get coreLogoutBody => '退出后清除本账号的登录凭据、课表缓存和个人资料。';

  @override
  String get coreProfileLoggedOut => '未登录';

  @override
  String get coreProfileLoggedOutHint => '登录后读取课表与个人资料';

  @override
  String get coreProfileTitle => '个人资料';

  @override
  String get coreProfileFieldAccount => '学号';

  @override
  String get coreProfileFieldDepartment => '院系';

  @override
  String get coreProfileFieldMajor => '专业';

  @override
  String get coreProfileFieldClass => '班级';

  @override
  String get coreProfileFieldEnrollmentYear => '入学年份';

  @override
  String get coreProfileFieldBirthday => '生日';

  @override
  String get coreProfileFieldMissing => '未提供';

  @override
  String get coreProfileLogin => '登录';

  @override
  String get coreSyncRunning => '正在同步';

  @override
  String get coreSyncExplanationTitle => '同步说明';

  @override
  String coreSyncFailedTemplate(String arg1) {
    return '同步失败：$arg1';
  }

  @override
  String get coreSyncContinue => '继续同步';

  @override
  String get coreSyncErrorDescription => '没同步上';

  @override
  String get coreSyncErrorRetrySemantics => '再同步一次';

  @override
  String get coreSyncWarningDescription => '登录已失效，查看说明';

  @override
  String get coreSyncWarningSessionExpired => '登录已失效：当前没有有效登录会话，请重新登录。';

  @override
  String get coreHeaderSourceCache => '离线缓存';

  @override
  String get coreHeaderSourceCacheShort => '缓存';

  @override
  String get coreHeaderSourceRead => '最近读取';

  @override
  String get coreHeaderSourceSync => '最近同步';

  @override
  String get coreHeaderSourceSyncShort => '同步';

  @override
  String get coreHomeworkTitle => '作业';

  @override
  String get coreHomeworkViewCourse => '按课程';

  @override
  String get coreHomeworkViewTodo => '未完成';

  @override
  String get coreHomeworkSyncFailed => '未能同步';

  @override
  String get coreHomeworkNoTodo => '暂无未完成';

  @override
  String coreHomeworkTodoCountTemplate(int arg1) {
    return '$arg1 项待完成';
  }

  @override
  String get coreHomeworkItyxbSaveTitle => '保存账密以便自动续期？';

  @override
  String get coreHomeworkItyxbSaveBody =>
      '传智的登录状态会过期。存好账号密码后，过期了会自动重新登录。密码会加密存在这台手机上，不会上传，也不会写进日志。';

  @override
  String get coreHomeworkItyxbSaveDebugBody =>
      '传智 cookie 会过期且服务端不再续期，存下账密才能在过期后自动重新登录。密码优先使用本机硬件密钥加密，设备不支持时，debug 版改用软件加密。密码不会上传或写入日志。';

  @override
  String get coreHomeworkItyxbAccount => '手机号 / 账号';

  @override
  String get coreHomeworkItyxbPassword => '密码';

  @override
  String get coreErrorSyncFailed => '没同步上';

  @override
  String get coreSchoolErrorIncomplete => '教务返回的数据不完整，请重新同步';

  @override
  String get coreSchoolErrorUnavailable => '教务系统这会儿不可用，等会儿再来。';

  @override
  String get coreSchoolErrorProfileMismatch => '个人资料账号不匹配';

  @override
  String get coreSchoolErrorLoginNoSession => '登录响应缺少会话';

  @override
  String get coreSchoolErrorStudentsOnly => '目前仅支持学生账号';

  @override
  String coreSemesterErrorPartialTemplate(int arg1) {
    return '$arg1 周的课表没更新上，其他周已保存。等会儿再同步一次。';
  }

  @override
  String coreSemesterErrorTimeoutTemplate(int arg1) {
    return '更新超过 $arg1 秒，已保留完成的课表。等会儿再同步一次。';
  }

  @override
  String get corePasswordProtectionStrongbox => '密码：StrongBox 独立安全芯片保护';

  @override
  String get corePasswordProtectionTee => '密码：TEE 硬件安全区保护';

  @override
  String get corePasswordProtectionLegacyHardware =>
      '密码：硬件密钥保护，系统无法区分 TEE / StrongBox';

  @override
  String get corePasswordProtectionSoftware => '仅软件 Keystore，不保存密码；会话仍加密保存';

  @override
  String get coreProtectionDebugSoftware => '软件加密（仅 debug 版）';

  @override
  String get corePasswordProtectionUnavailable => '硬件密钥不可用，不保存密码；请重新输入密码';

  @override
  String get coreSessionProtectionNotSaved => '登录状态还没存好';

  @override
  String get coreSessionProtectionStrongbox => '会话：StrongBox 独立安全芯片保护';

  @override
  String get coreSessionProtectionTee => '会话：TEE 硬件密钥保护';

  @override
  String get coreSessionProtectionSoftware => '会话：系统软件密钥加密，无硬件保护';

  @override
  String get coreSessionProtectionUnverified => '会话：系统密钥加密，具体硬件级别无法核实';

  @override
  String get coreSessionProtectionHardwareUnverified => '会话：硬件密钥保护，具体级别无法核实';

  @override
  String get coreSessionProtectionUnavailable => '会话保护状态不可用';

  @override
  String get appSyncRestoreFailed => '本地资料没恢复好。再试一次。';

  @override
  String get appSyncErrorSessionExpired => '登录已失效';

  @override
  String get appSyncRunning => '正在同步课表';

  @override
  String appSyncProgressTemplate(int arg1, int arg2) {
    return '正在同步课表 $arg1/$arg2';
  }

  @override
  String get appCredentialsClearFailed => '本机已保存的登录信息未能清除，下次打开可能仍会自动登录。';

  @override
  String get appCredentialsSaveFailed => '本机无法安全保存密码，下次打开需重新登录';

  @override
  String get appLogoutCleanupFailed => '账号已退出，但这台手机上的资料还没清完。再退出一次试试。';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsEntryReminders => '课程提醒';

  @override
  String get settingsDiagnosticReportTitle => '导出诊断报告';

  @override
  String get settingsDiagnosticReportConfirmTitle => '导出诊断报告？';

  @override
  String get settingsDiagnosticReportConfirmBody =>
      '报告仅包含应用版本、设备型号与系统版本、插件套组数量与开关状态、账号登录布尔状态、AI 配置状态、提醒权限状态，以及最近已脱敏的错误摘要。已自动剔除学号、姓名、密码、Cookie、Token 与 API Key 等个人隐私。';

  @override
  String get settingsDiagnosticReportExport => '导出';

  @override
  String get settingsDiagnosticReportFailed => '暂时无法导出诊断报告，请稍后再试';

  @override
  String get settingsLogoutNotice => '退出登录会删除本机保存的登录状态、课表缓存与个人资料。';

  @override
  String get settingsAboutTitle => '关于';

  @override
  String settingsAboutVersionBuild(String version, String build) {
    return '$version ($build)';
  }

  @override
  String get settingsAboutGplPill => 'GPL-3.0 开源';

  @override
  String get settingsAboutSource => '湖南应用技术学院 · 数据来源：学校移动教务系统';

  @override
  String get settingsAboutPrivacyTitle => '隐私与数据说明';

  @override
  String get settingsAboutFeedback => '试用反馈请提供应用版本、操作步骤及错误提示；截图请遮盖学号、姓名等个人信息。';

  @override
  String get settingsAboutWhatTitle => '特性';

  @override
  String get settingsAboutFeaturePluginsTitle => '插件化空白容器';

  @override
  String get settingsAboutFeaturePluginsBody => '功能页与数据源由已安装套组提供，可逐项开关';

  @override
  String get settingsAboutFeatureCanvasTitle => '全自绘界面';

  @override
  String get settingsAboutFeatureCanvasBody => '控件、图标与动效自绘，深浅双色同一套语言';

  @override
  String get settingsAboutFeatureAiTitle => 'AI 只读助手';

  @override
  String get settingsAboutFeatureAiBody => '支持校园查询与日程管理，受控操作按助手权限设置审批';

  @override
  String get settingsAboutFeatureFooter => '无自建后端：查询直接连接学校与相关平台系统。';

  @override
  String get settingsAboutPrivacyLocalTitle => '只保存在本机';

  @override
  String get settingsAboutPrivacyLocalBody => '资料、课表和查询缓存保存在本机应用私有空间';

  @override
  String get settingsAboutPrivacyNoServerTitle => '无自建服务器';

  @override
  String get settingsAboutPrivacyNoServerBody => '不上传自建服务器，也不随系统备份迁移';

  @override
  String get settingsAboutPrivacyRealtimeTitle => '按需实时查询';

  @override
  String get settingsAboutPrivacyRealtimeBody => '空闲教室仅实时查询；通知展开不会标记学校消息已读';

  @override
  String get settingsAboutSupportTitle => '版本与支持';

  @override
  String get settingsAboutUpdateTitle => '检查更新';

  @override
  String get settingsAboutUpdateIdleBody => '点按检查 GitHub 新版本';

  @override
  String get settingsAboutUpdateCheckingBody => '正在检查更新...';

  @override
  String settingsAboutUpdateLatestBody(String version) {
    return '已是最新版 · 当前 $version';
  }

  @override
  String settingsAboutUpdateAvailableBody(String version, String abi) {
    return '发现新版本 $version · $abi';
  }

  @override
  String settingsAboutUpdateAvailablePageBody(String version) {
    return '发现新版本 $version · 打开发布页';
  }

  @override
  String get settingsAboutUpdateErrorBody => '检查失败，点按重试';

  @override
  String settingsAboutUpdateDownloadSheetTitle(String version) {
    return '下载 $version';
  }

  @override
  String settingsAboutUpdateDownloadSheetBody(String abi) {
    return '已匹配 $abi 安装包。国内网络可优先尝试镜像，失败时可切换 GitHub 官方原链。';
  }

  @override
  String get settingsAboutUpdateDownloadMirrorTitle => '国内镜像加速下载';

  @override
  String settingsAboutUpdateDownloadMirrorBody(String host) {
    return '经 $host 镜像打开';
  }

  @override
  String get settingsAboutUpdateDownloadOfficialTitle => 'GitHub 官方原链';

  @override
  String get settingsAboutUpdateDownloadOfficialBody =>
      '直连 GitHub Release 原始地址';

  @override
  String get settingsAboutCopyVersionTitle => '复制版本信息';

  @override
  String get settingsAboutCopyVersionBody => '版本、构建号与包名';

  @override
  String settingsAboutCopyVersionValue(
    String appName,
    String version,
    String build,
    String packageName,
  ) {
    return '$appName $version ($build)\n$packageName';
  }

  @override
  String get settingsAboutCopyVersionDone => '已复制版本信息';

  @override
  String get settingsAboutCopyVersionFailed => '复制失败，请稍后重试';

  @override
  String get settingsAboutContributorsTitle => '开发贡献者';

  @override
  String get settingsAboutContributorBody => 'Git 提交身份 · 以 GPL-3.0 维护本项目';

  @override
  String get settingsAboutContributorInitial => '湖';

  @override
  String get settingsAboutLegalTitle => '许可与声明';

  @override
  String get settingsAboutLicenseTitle => '开源许可';

  @override
  String get settingsAboutLicenseBody => 'GNU GPL-3.0';

  @override
  String get settingsAboutThirdPartyTitle => '第三方声明';

  @override
  String get settingsAboutThirdPartyBody =>
      'prism_ui、FlClash、Lucide、Lobe Icons 等';

  @override
  String get settingsAboutUnofficialTitle => '非官方声明';

  @override
  String get settingsAboutUnofficialBody => '第三方非官方学生校园辅助工具';

  @override
  String get settingsAboutLicensesOwnTitle => '本应用';

  @override
  String get settingsAboutLicensesOwnBody =>
      '湖应通以 GNU GPL-3.0 授权，许可原文随仓库 LICENSE 提供。';

  @override
  String get settingsAboutLicensesDependenciesTitle => '依赖与第三方许可';

  @override
  String get settingsAboutLicensesFooter =>
      '清单由 Flutter LicenseRegistry 从随包许可读取。';

  @override
  String get settingsAboutLicenseEntrySubtitle => '查看许可原文';

  @override
  String get settingsAboutLicenseEmpty => '没有读取到许可条目';

  @override
  String get settingsAboutLicenseError => '许可清单读取失败';

  @override
  String get settingsAboutLicenseRetry => '重新读取';

  @override
  String get settingsAboutLicensesUnnamedTitle => '其他许可';

  @override
  String get settingsAboutThirdPartyCaption => '与学校及各平台官方无隶属关系';

  @override
  String get settingsAboutThirdPartyDataTitle => '数据来源';

  @override
  String get settingsAboutThirdPartyDataBody =>
      '学校移动教务系统、学习通、传智教育与图书馆系统；不含自建后端';

  @override
  String get settingsAboutThirdPartyUiTitle => '界面与图标';

  @override
  String get settingsAboutThirdPartyUiBody =>
      'prism_ui / FlClash / Lucide / Feather / Lobe Icons，逐文件溯源见 THIRD_PARTY_NOTICES.md';

  @override
  String get settingsAboutThirdPartyRegistryTitle => '许可清单';

  @override
  String get settingsAboutThirdPartyRegistryBody =>
      '完整第三方许可由 LicenseRegistry 随 APK 提供，见「开源许可」。';

  @override
  String get settingsAboutUnofficialSheetBody =>
      '湖应通是第三方非官方学生校园辅助工具，由学生自行开发维护，与湖南应用技术学院及各平台官方无隶属、赞助或背书关系。';

  @override
  String get settingsAboutColophonRuntime => 'prism_ui · 仅 Android（minSdk 26）';

  @override
  String get settingsAboutSponsorTitle => '支持开发';

  @override
  String get settingsAboutSponsorCardTitle => '赞赏支持';

  @override
  String get settingsAboutSponsorBody =>
      '如果湖应通帮到了你，可以扫码请开发组喝一杯；赞赏完全自愿，不涉及任何功能差异。';

  @override
  String get settingsAboutSponsorFooter => '青丝的赞赏码 · 点二维码可放大。';

  @override
  String get settingsAboutSponsorExpand => '放大赞赏码';

  @override
  String get settingsAboutSponsorQrLabel => '青丝的微信赞赏码';

  @override
  String get settingsAboutSponsorSheetTitle => '赞赏码';

  @override
  String get settingsAboutSponsorSheetCaption => '青丝的赞赏码 · 微信扫码';

  @override
  String get settingsAboutSponsorSheetNote =>
      '赞赏完全自愿，不涉及功能解锁或任何差别对待。如果二维码失效，请告知开发组更换。';

  @override
  String get settingsAboutSponsorsEntryBody => '查看捐赠者名单与赞赏方式';

  @override
  String get settingsAboutSponsorsTitle => '捐赠者名单';

  @override
  String get settingsAboutSponsorsLoading => '正在获取捐赠者名单...';

  @override
  String get settingsAboutSponsorsRefresh => '刷新名单';

  @override
  String get settingsAboutSponsorsEmptyTitle => '虚位以待，成为第一位支持者';

  @override
  String get settingsAboutSponsorsEmptyBody => '感谢每一份心意，名单确认后会认真记录在这里。';

  @override
  String get settingsAboutSponsorsError => '暂时无法读取捐赠者名单';

  @override
  String settingsAboutSponsorsUpdatedAt(String date) {
    return '名单更新于 $date';
  }

  @override
  String get settingsAboutColophonLicense => '以 GNU GPL-3.0 授权，许可原文见仓库 LICENSE';

  @override
  String get settingsAboutActionSource => '源码仓库';

  @override
  String get settingsAboutActionIssues => '反馈问题';

  @override
  String get settingsAboutActionCopy => '复制版本';

  @override
  String get settingsAboutBentoFeaturesSummary => '空白容器 · 液态玻璃 · AI 助手';

  @override
  String get settingsAboutBentoPrivacySummary => '零自建后端 · 本机硬件加密';

  @override
  String get settingsAboutBentoDetailHint => '查看详情';

  @override
  String get settingsAboutGithubRepoTitle => 'GitHub 开源仓库';

  @override
  String get settingsAboutGithubRepoBody =>
      'fireflymeow/hatu-campus-hub-Flutter';

  @override
  String get settingsAboutRepoSectionTitle => '开源与反馈';

  @override
  String get settingsAboutGithubIssuesTitle => '问题与建议反馈';

  @override
  String get settingsAboutGithubIssuesBody => 'GitHub Issues · 报告缺陷或提交想法';

  @override
  String get settingsAboutContributorsAllTitle => '全部贡献者';

  @override
  String get settingsAboutContributorsAllBody => '在 GitHub 查看项目贡献者列表';

  @override
  String get settingsAboutContributorsLoading => '正在从 GitHub 获取贡献者...';

  @override
  String get settingsAboutContributorsError => '暂时无法获取 GitHub 贡献者列表';

  @override
  String get settingsAboutContributorsRetry => '点按重试';

  @override
  String settingsAboutContributorCommits(int count) {
    return '$count 次提交';
  }

  @override
  String settingsAboutContributorHandleCommits(String login, int count) {
    return '@$login · $count 次提交';
  }

  @override
  String get settingsAboutOpenLinkFailed => '无法打开外部链接，请检查浏览器';

  @override
  String get settingsAccountLoggedIn => '已登录';

  @override
  String get settingsAccountLoggedOut => '未登录';

  @override
  String get settingsAccountSessionSaved => '登录状态已保存';

  @override
  String get settingsAccountSessionTemporary => '登录状态仅本次有效';

  @override
  String get settingsAccountAutoUpdateOn => '自动更新：已开启';

  @override
  String get settingsAccountAutoUpdateOff => '自动更新：未开启';

  @override
  String get settingsAccountRelogin => '重新登录';

  @override
  String get settingsAccountLogin => '登录';

  @override
  String get settingsAppearanceTitle => '显示与效果';

  @override
  String get settingsSyncTitle => '同步与缓存';

  @override
  String get settingsSyncNever => '尚未同步';

  @override
  String settingsSyncCachedWeeksTemplate(int arg1, int arg2) {
    return '已缓存 $arg1 / $arg2 周';
  }

  @override
  String settingsSyncLastTemplate(String arg1) {
    return '最近同步：$arg1';
  }

  @override
  String get settingsSyncLastTimePattern => 'M月d日 HH:mm';

  @override
  String get settingsSyncRunning => '正在同步…';

  @override
  String get settingsSyncAction => '同步';

  @override
  String get featureEntryNotices => '站内通知';

  @override
  String get featureEntryGrades => '成绩查询';

  @override
  String get featureEntryPlan => '执行计划';

  @override
  String get featureEntryClassrooms => '空闲教室';

  @override
  String get featureEntryLibraryPersonal => '个人图书馆';

  @override
  String get featureEntryLibrarySeats => '座位预约';

  @override
  String get featureEntryLibraryAbout => '关于图书馆';

  @override
  String get featureEntryLibraryDatabase => '图书馆数据库';

  @override
  String get featureEntryBorrowApplication => '借用申请';

  @override
  String featureOpenInDingtalkTemplate(String arg1) {
    return '$arg1，在钉钉中打开';
  }

  @override
  String get featureLibraryAutofill => '填充图书馆账密';

  @override
  String get featureSyncGrades => '同步成绩';

  @override
  String get featureSyncPlan => '同步执行计划';

  @override
  String get featureSyncNotices => '同步通知';

  @override
  String get featureSyncClassrooms => '同步教室';

  @override
  String get featureTabMyBorrowings => '我的借用';

  @override
  String get loginHintReadyToImport => '网页登录完成，可导入教务数据';

  @override
  String get loginUaAndroidChrome => 'Android Chrome';

  @override
  String get loginUaIphoneSafari => 'iPhone Safari';

  @override
  String get loginErrorLoadFailed => '页面没加载出来。先看看网络。';

  @override
  String get loginErrorUaPreference => '登录页还没准备好，再试一次。';

  @override
  String get loginErrorSessionSave => '登录成功，但无法保存会话，下次打开可能需要重新登录。';

  @override
  String get loginTitle => '登录教务';

  @override
  String get loginReload => '刷新页面';

  @override
  String get webViewOpenInBrowser => '用浏览器打开';

  @override
  String get webViewOpenInBrowserFailed => '无法打开浏览器，请重试';

  @override
  String get loginAddress => '网址';

  @override
  String get loginAddressGo => '前往';

  @override
  String get loginHintPending => '先登录一下。';

  @override
  String get loginErrorHttpsOnly => '只支持 https 地址';

  @override
  String get loginErrorBlockedRedirect => '已阻止非 https 跳转';

  @override
  String get loginErrorCertificate => '证书校验失败，已停止加载';

  @override
  String get loginErrorNotLoggedIn => '先登录一下。';

  @override
  String get loginErrorMissingCredentials => '请先在上方网页输入账号和密码';

  @override
  String get loginUaTitle => '浏览器标识';

  @override
  String loginUaDescriptionTemplate(String arg1) {
    return '浏览器标识：$arg1';
  }

  @override
  String get loginUaDone => '完成';

  @override
  String get loginUaSystemDefault => '系统默认';

  @override
  String get loginUaDingtalk => '钉钉';

  @override
  String get loginUaCustom => '自定义';

  @override
  String get loginUaCustomField => '自定义 UA';

  @override
  String get loginImportTitle => '导入课程信息？';

  @override
  String get loginImportAction => '导入';

  @override
  String get loginImportBody => '将从教务读取课表与个人资料，仅保存在本机。';

  @override
  String get dingtalkOpenFailed => '未能打开钉钉，请确认已安装并可正常使用';

  @override
  String get dingtalkOpenRequested => '已发起钉钉打开请求';

  @override
  String get dingtalkUrlCopied => '已复制目标网址';

  @override
  String get dingtalkCopyUrl => '复制网址';

  @override
  String get classroomNoValidNodes => '学校没返回有效节次，等会儿再试一次。';

  @override
  String get classroomDateOutOfRange => '所选日期超过学校可查询日期，请调整使用时间';

  @override
  String get classroomSyncFailed => '教室没同步上';

  @override
  String get classroomFiltersFailed => '筛选条件没加载出来';

  @override
  String get classroomBuildingsFailed => '教学楼加载失败';

  @override
  String get classroomRecordsStale => '借用记录没同步上';

  @override
  String get classroomRecordsFailed => '借用记录同步失败';

  @override
  String get classroomMalformed => '教务返回的内容看不懂，等会儿再试一次。';

  @override
  String get classroomUnread => '未读取';

  @override
  String get borrowPermissionDenied => '学校当前未开放学生借用申请';

  @override
  String get borrowNodesChanged => '学校可用节次已变化，请重新选择';

  @override
  String get borrowRoomUnavailable => '所选教室已不在空闲列表，请重新查询';

  @override
  String get borrowReviewersChanged => '学校审批人已变化，请重新读取';

  @override
  String get borrowPending => '上次提交结果尚未确认。请先核对「我的借用」，避免重复申请。';

  @override
  String get borrowRejected => '学校未接受申请，请检查申请信息或权限';

  @override
  String get borrowSubmissionUnknown => '提交结果尚未确认，请先查看「我的借用」，避免重复申请';

  @override
  String get coreBorrowErrorRejected => '学校未接受申请，请检查申请信息或权限';

  @override
  String get coreBorrowErrorSubmissionUnknown => '提交结果尚未确认，请先查看「我的借用」，避免重复申请';

  @override
  String get borrowMissingRoom => '学校未提供教室编号，无法申请';

  @override
  String get borrowPastDate => '不能申请过去的日期';

  @override
  String get borrowInvalidPeriods => '请选择正确的起止节次';

  @override
  String get borrowInvalidPhone => '请输入有效手机号或带区号的座机号';

  @override
  String get borrowMissingReason => '请填写借用用途';

  @override
  String get borrowInvalidAttendance => '活动人数应为正整数';

  @override
  String get borrowInvalidReviewers => '学校未提供可用审批人，请联系学校';

  @override
  String get borrowInvalidFields => '申请字段不完整';

  @override
  String get borrowBusy => '正在提交，请稍候';

  @override
  String get borrowStorage => '借用结果还没存到本机。先回借用记录确认，别急着重复提交。';

  @override
  String get libraryHbnAgricultureName => 'HBN 环球农业大数据平台';

  @override
  String get libraryHbnAgricultureDescription => '农业统计、价格监测与海外文献';

  @override
  String get libraryHbnFinanceName => '环球财经数据平台';

  @override
  String get libraryHbnFinanceDescription => '全球财经、商品贸易与进出口数据';

  @override
  String get libraryCnkiName => '中国知网';

  @override
  String get libraryCnkiDescription => '期刊、学位论文、会议与报纸全文';

  @override
  String get libraryRdfybkName => '人大复印报刊资料';

  @override
  String get libraryRdfybkDescription => '人文社科学术精华与全文数据库';

  @override
  String get libraryYjsexamName => '起点考研网';

  @override
  String get libraryYjsexamDescription => '考研公共课与专业课备考资源';

  @override
  String get libraryQdexamName => '起点考试网';

  @override
  String get libraryQdexamDescription => '英语四六级、计算机与资格考试';

  @override
  String get librarySslibraryName => '汇雅电子书';

  @override
  String get librarySslibraryDescription => '超星中文电子图书，可用个人账号登录';

  @override
  String get libraryKechengsizhengName => '新时代高校课程思政数据库';

  @override
  String get libraryKechengsizhengDescription => '课程思政专题课程与教学案例';

  @override
  String get libraryNewacademicName => '新学术新知学术发现系统';

  @override
  String get libraryNewacademicDescription => '外文期刊发现与文献传递';

  @override
  String get libraryHnadlName => '湖南省高校数字图书馆';

  @override
  String get libraryHnadlDescription => '全省高校共享数字资源平台';

  @override
  String get libraryCnkiExpressName => '全球学术快报';

  @override
  String get libraryCnkiExpressDescription => '知网手机客户端：安装后注册，再用位置关联绑定学校';

  @override
  String get timetableSchoolFallback => '湖南应用技术学院';

  @override
  String timetableViewSwitchCurrent(String view) {
    return '视图切换，当前为$view';
  }

  @override
  String get timetableViewWeekGrid => '表格式';

  @override
  String get timetableViewWeekTimeline => '时间线按周';

  @override
  String get timetableViewDayTimeline => '时间线按天';

  @override
  String get timetableTodayShort => '今';

  @override
  String get timetableToday => '今天';

  @override
  String timetableWeekTemplate(int week) {
    return '第 $week 周';
  }

  @override
  String timetableWeekCurrentTemplate(int week) {
    return '第 $week 周 · 本周';
  }

  @override
  String get timetablePrevWeek => '上一周';

  @override
  String get timetableNextWeek => '下一周';

  @override
  String timetableSelectWeekSemantics(int week) {
    return '选择教学周，第 $week 周';
  }

  @override
  String get timetableSyncAction => '同步课表';

  @override
  String get timetableSyncRunning => '课表同步中';

  @override
  String get timetableSyncFailedKeepCache => '同步失败，当前仍显示已缓存课表';

  @override
  String get timetableSyncStatusNormal => '课表已就绪，可手动同步最新课表。';

  @override
  String get timetableViewSaveFailed => '视图切换没保存上，再试一次。';

  @override
  String get timetableEmptyGuest => '登录后同步课表';

  @override
  String get timetableEmptyNoData => '这一周还没有课表';

  @override
  String get timetableEmptyNoCourses => '本周暂无课程';

  @override
  String get timetableDayEmpty => '当天无课';

  @override
  String get timetablePeriodHeader => '节次';

  @override
  String timetableMonthTemplate(int month) {
    return '$month月';
  }

  @override
  String timetableWeekdayTemplate(String day) {
    return '周$day';
  }

  @override
  String get timetableDateMissing => '日期未提供';

  @override
  String get timetablePeriodSeparator => '、';

  @override
  String timetablePeriodsTemplate(String periods) {
    return '第$periods节';
  }

  @override
  String get timetableTimeUnknown => '时间未提供';

  @override
  String get timetableLocationMissing => '地点未提供';

  @override
  String get timetableFieldMissing => '教务系统未提供';

  @override
  String timetableConflictBadge(int count) {
    return '$count 门';
  }

  @override
  String get timetableConflictTitle => '此时段有多门课程';

  @override
  String timetableConflictSubtitle(String periods, String location) {
    return '$periods · $location';
  }

  @override
  String get timetableReminderHighlighted => '提醒定位课程';

  @override
  String get timetableCourseInProgress => '进行中';

  @override
  String get timetableDetailDate => '上课日期';

  @override
  String get timetableDetailTime => '上课时间';

  @override
  String get timetableDetailLocation => '上课地点';

  @override
  String get timetableDetailTeacher => '教学老师';

  @override
  String get timetableDetailWeeks => '教学周';

  @override
  String get timetableDetailDatePattern => 'yyyy年M月d日';

  @override
  String get timetableUnscheduledTitle => '未安排上课的课程';

  @override
  String get timetableUnscheduledDescription => '这些课程在教务中没有排定节次';

  @override
  String get timetableUnscheduledPeriods => '未排节次';

  @override
  String timetableWeekDateHeader(String day, String date) {
    return '周$day · $date';
  }

  @override
  String timetableWeekDateTodayHeader(String day, String date) {
    return '周$day · $date · 今天';
  }

  @override
  String timetableDayStripSelectSemantics(String day, String date) {
    return '选择周$day，$date';
  }

  @override
  String timetableGridHeaderSemantics(String day, String date) {
    return '周$day，$date';
  }

  @override
  String timetableCourseCellSemantics(
    String name,
    String day,
    String periods,
    String location,
  ) {
    return '$name，周$day，$periods，$location';
  }

  @override
  String timetableConflictCellSemantics(String summary, int count) {
    return '$summary，共 $count 门课程，点击选择';
  }

  @override
  String timetableCourseDetailSemantics(String summary) {
    return '$summary，点击查看详情';
  }

  @override
  String featureSourceTimeTemplate(String source, String time) {
    return '$source · $time';
  }

  @override
  String get featureRetrySync => '重试';

  @override
  String get featureFailedKeepPrevious => '同步失败，以下为上次结果';

  @override
  String get featureSearchCourseHint => '搜索课程名称或编号';

  @override
  String get featureCourseUnnamed => '未命名课程';

  @override
  String get featureFieldNotProvided => '学校暂未提供';

  @override
  String get featureFieldDash => '—';

  @override
  String get featureSemesterLoadFailed => '学期列表没同步上，刷新试试。';

  @override
  String get featureFieldCourseCode => '课程编号';

  @override
  String get featureFieldCredit => '学分';

  @override
  String get featureFieldAttribute => '课程属性';

  @override
  String get gradesAverageGpa => '学校平均成绩绩点';

  @override
  String get gradesGpaMissing => '暂未提供';

  @override
  String get gradesFilterSemester => '学期';

  @override
  String get gradesFilterMode => '成绩口径';

  @override
  String get gradesAllSemesters => '全部学期';

  @override
  String get gradesModeBest => '最好';

  @override
  String get gradesModeAll => '全部';

  @override
  String get gradesModeFirst => '首次';

  @override
  String get gradesEmpty => '该查询范围暂无成绩';

  @override
  String get gradesSearchEmpty => '未找到匹配课程';

  @override
  String gradesCountTemplate(int shown, int total) {
    return '$shown / $total 条成绩';
  }

  @override
  String gradesCourseCountTemplate(int count) {
    return '$count 门课程';
  }

  @override
  String get gradesSemesterUnknown => '学期未提供';

  @override
  String gradesSemesterMissingInRange(String range) {
    return '查询范围：$range；学校未提供记录所属学期';
  }

  @override
  String gradesCreditTemplate(String credit) {
    return '学分：$credit';
  }

  @override
  String get gradesDetailTitle => '课程成绩详情';

  @override
  String get gradesFieldCourseName => '课程名称';

  @override
  String get gradesFieldScore => '成绩';

  @override
  String get gradesFieldSemester => '学期';

  @override
  String get gradesFieldNature => '课程性质';

  @override
  String get gradesFieldExamination => '考试性质';

  @override
  String gradesRowSemantics(String name, String score, String credit) {
    return '$name，成绩$score，学分$credit，查看课程成绩详情';
  }

  @override
  String get noticeTabUnread => '未读通知';

  @override
  String get noticeTabRead => '已读通知';

  @override
  String get noticeEmptyUnread => '暂无未读通知';

  @override
  String get noticeEmptyRead => '暂无已读通知';

  @override
  String get noticeFailedKeepPrevious => '同步失败，以下为上次读取的通知';

  @override
  String get noticeEmptyBody => '该通知没有正文';

  @override
  String get noticeSyncedLatest => '已同步最新';

  @override
  String noticeExpandedSemantics(String title) {
    return '$title，已展开正文';
  }

  @override
  String noticeCollapsedSemantics(String title) {
    return '$title，点击展开正文';
  }

  @override
  String get executionPlanSelector => '培养方案';

  @override
  String get executionDefaultPlan => '默认执行计划';

  @override
  String get executionPlanListFailed => '培养方案列表没加载出来；当前方案内容不受影响，刷新试试。';

  @override
  String get executionContentLoading => '正在加载当前方案内容…';

  @override
  String get executionEmpty => '暂无执行计划';

  @override
  String get executionSearchEmpty => '没有匹配的课程';

  @override
  String executionCourseCountTemplate(int shown, int total) {
    return '$shown / $total 门课程';
  }

  @override
  String get executionFieldHours => '学时';

  @override
  String get executionFieldEvaluation => '考核方式';

  @override
  String get executionFieldExamination => '是否考试';

  @override
  String get executionFieldDepartment => '开课单位';

  @override
  String executionFieldPairTemplate(String label, String value) {
    return '$label：$value';
  }

  @override
  String get featureBorrowPendingTitle => '有未确认的教室借用申请';

  @override
  String get featureBorrowPendingBadge => '待核对';

  @override
  String get classroomAllChoice => '全部';

  @override
  String get classroomQuickMorning => '上午';

  @override
  String get classroomQuickAfternoon => '下午';

  @override
  String get classroomQuickEvening => '晚上';

  @override
  String get classroomQuickAllday => '全天';

  @override
  String get classroomDateLabel => '使用日期';

  @override
  String get classroomDateSelectTitle => '选择使用日期';

  @override
  String get classroomDateToday => '今天';

  @override
  String get classroomDateTomorrow => '明天';

  @override
  String get classroomDateAfterTomorrow => '后天';

  @override
  String classroomDateMonthYearTemplate(int year, int month) {
    return '$year年$month月';
  }

  @override
  String get classroomDatePrevMonth => '上个月';

  @override
  String get classroomDateNextMonth => '下个月';

  @override
  String classroomDateRangeHintTemplate(String endDate) {
    return '学校可查至 $endDate';
  }

  @override
  String get classroomDateConfirm => '使用此日期';

  @override
  String get classroomStartPeriod => '起始节次';

  @override
  String get classroomEndPeriod => '截止节次';

  @override
  String classroomPeriodRangeTemplate(int start, int end) {
    return '第 $start–$end 节';
  }

  @override
  String classroomPeriodSpanCaptionTemplate(String start, String end) {
    return '起：$start 小节 · 止：$end 小节';
  }

  @override
  String get classroomMoreFilters => '更多筛选';

  @override
  String get classroomCampusLabel => '校区';

  @override
  String get classroomBuildingLabel => '教学楼';

  @override
  String get classroomBuildingLoading => '正在读取教学楼…';

  @override
  String get classroomRoomTypeLabel => '教室类型';

  @override
  String get classroomRoomTypeLoadFailed => '教室类型加载失败，其他筛选仍可使用。';

  @override
  String get classroomRoomTypeRetry => '重试';

  @override
  String get classroomQueryAction => '查询';

  @override
  String get classroomQueryRunning => '正在同步…';

  @override
  String get classroomQuerySemantics => '查询空闲教室';

  @override
  String get classroomQueryRunningSemantics => '正在同步教室';

  @override
  String get classroomReloadFilters => '重新加载筛选条件';

  @override
  String get classroomReloadBuildings => '重新加载教学楼';

  @override
  String get classroomDraftSection => '查询条件';

  @override
  String get classroomDraftModifiedHint => '筛选条件已修改，点「查询」更新结果';

  @override
  String classroomAppliedCountTemplate(int shown, int total) {
    return '显示 $shown / $total 间教室';
  }

  @override
  String classroomAppliedTotalTemplate(int total) {
    return '共 $total 间空闲教室';
  }

  @override
  String get classroomPromptBeforeQuery => '选好日期和节次后，点「查询」看空闲教室。';

  @override
  String get classroomAvailabilityNotice => '空闲不代表已预约或保证可借用。';

  @override
  String get classroomSearchHint => '搜索教室名称、编号、教学楼或校区';

  @override
  String classroomEmptyForScopeTemplate(String scope) {
    return '$scope没有空闲教室。换个日期或节次再查';
  }

  @override
  String get classroomEmpty => '没有空闲教室。换个日期或节次再查';

  @override
  String get classroomSearchEmpty => '没有匹配的教室';

  @override
  String get classroomLocationMissing => '学校未提供位置';

  @override
  String classroomNumberTemplate(String number) {
    return '编号：$number';
  }

  @override
  String classroomSeatSummaryTemplate(String seats) {
    return '座位：$seats';
  }

  @override
  String get classroomActionBorrow => '借用';

  @override
  String get classroomMissingRoomIdHint => '学校未提供有效教室标识，暂不可借用';

  @override
  String get classroomDetailTitle => '教室详情';

  @override
  String get classroomFieldCampus => '校区';

  @override
  String get classroomFieldBuilding => '教学楼';

  @override
  String get classroomFieldName => '教室名称';

  @override
  String get classroomFieldNumber => '教室编号';

  @override
  String get classroomFieldSeats => '座位数';

  @override
  String get classroomFieldExamSeats => '考试座位数';

  @override
  String get classroomFieldAppliedScope => '实际查询范围';

  @override
  String get classroomFieldSource => '数据来源';

  @override
  String get classroomFieldDataTime => '数据时间';

  @override
  String get classroomSourceRealtime => '学校实时查询';

  @override
  String get classroomConfirmPeriodsTitle => '确认借用节次';

  @override
  String get classroomConfirmPeriodsNotice =>
      '快速查询按学校时段返回空闲结果，请确认申请使用的具体节次。提交前还会重新核对可用状态。';

  @override
  String get classroomConfirmPeriodsAction => '确认节次';

  @override
  String classroomQuickScopeTemplate(String mode, int start, int end) {
    return '$mode（第 $start–$end 节）';
  }

  @override
  String borrowSummaryDatePeriodsTemplate(String date, int start, int end) {
    return '$date · 第 $start–$end 节';
  }

  @override
  String get borrowSystemNotice => '申请将发送至学校教务系统，审核通过前不代表借用成功。';

  @override
  String get borrowViewMyRecords => '查看我的借用';

  @override
  String get borrowAllowResubmit => '允许重新提交';

  @override
  String get borrowConfirmUnlock => '确认无重复后重新提交';

  @override
  String get borrowConfirmUnlockHint => '请先在「我的借用」确认无重复记录，再点击确认解除锁定。';

  @override
  String get borrowUnlocking => '正在允许重新提交…';

  @override
  String get borrowUnlockSucceeded => '已允许重新提交，请确认与已有申请不重复';

  @override
  String get borrowUnlockFailed => '允许重新提交失败';

  @override
  String get borrowPeriodsUnavailable => '所选节次已不可用，请重新查询空闲教室';

  @override
  String get borrowReviewersLoadFailed => '审批人加载失败';

  @override
  String get borrowFieldPhone => '联系电话';

  @override
  String get borrowPhoneHint => '手机号或带区号座机号';

  @override
  String get borrowFieldReason => '借用用途';

  @override
  String get borrowReasonHint => '填写本次借用教室的具体用途';

  @override
  String get borrowFieldAttendanceOptional => '活动人数（选填）';

  @override
  String get borrowAttendanceHint => '正整数，可留空';

  @override
  String get borrowReviewersHeader => '审批人（默认全部）';

  @override
  String get borrowReviewersLoading => '正在同步审批人…';

  @override
  String get borrowReviewersReload => '重新同步审批人';

  @override
  String borrowReviewersSelectedTemplate(int count) {
    return '已选 $count 人';
  }

  @override
  String get borrowReviewersEmpty => '学校未返回审批人，请重新同步。';

  @override
  String get borrowActionReview => '核对申请';

  @override
  String get borrowConfirmTitle => '确认借用申请';

  @override
  String get borrowConfirmFieldRoom => '教室';

  @override
  String get borrowConfirmFieldCapacity => '容量';

  @override
  String get borrowConfirmFieldDate => '日期';

  @override
  String get borrowConfirmFieldPeriods => '节次';

  @override
  String get borrowConfirmFieldAttendance => '活动人数';

  @override
  String get borrowConfirmAttendanceEmpty => '未填写（选填）';

  @override
  String get borrowConfirmFieldType => '借用类型';

  @override
  String get borrowConfirmTypeNonTeaching => '非教学活动';

  @override
  String get borrowConfirmFieldMultimedia => '多媒体';

  @override
  String get borrowConfirmMultimediaNo => '否';

  @override
  String get borrowConfirmFieldReviewers => '审批人';

  @override
  String get borrowConfirmSubmit => '确认并提交申请';

  @override
  String get borrowSubmitting => '正在提交…';

  @override
  String get borrowBackToEdit => '返回修改';

  @override
  String get borrowOutcomeAccepted => '申请已提交，请在「我的借用」查看审核结果';

  @override
  String get borrowRejectedTitle => '学校未接受申请';

  @override
  String get borrowPrecheckNetworkFailed => '申请尚未发出，教务连接失败，请重新核对';

  @override
  String get borrowPrecheckRateLimited => '申请尚未发出，教务服务繁忙，请稍后重新核对';

  @override
  String get borrowPrecheckVerifyFailed => '申请尚未发出，权限或审批流程校验失败，请重新读取';

  @override
  String get borrowRecordsStatusFilter => '审核状态';

  @override
  String get borrowRecordsStatusAll => '全部状态';

  @override
  String get borrowRecordsStatusMissing => '学校未提供审核状态';

  @override
  String get borrowRecordsSyncAction => '同步借用记录';

  @override
  String get borrowRecordsSyncing => '正在同步借用记录';

  @override
  String get borrowRecordsSearchHint => '搜索用途、教室或备注';

  @override
  String borrowRecordsCountTemplate(int shown, int total) {
    return '显示 $shown / $total 条记录';
  }

  @override
  String get borrowRecordsEmpty => '还没有借用记录';

  @override
  String get borrowRecordsSearchEmpty => '没有匹配的借用记录';

  @override
  String get borrowRecordsClearFilters => '清除筛选';

  @override
  String get borrowRecordsUntitled => '教室借用';

  @override
  String borrowRecordsScheduleTemplate(String week, String day, String node) {
    return '第 $week 周 · 星期 $day · $node 节';
  }

  @override
  String borrowRecordsLocationCapacityTemplate(
    String location,
    String capacity,
  ) {
    return '$location · 容量 $capacity';
  }

  @override
  String get borrowRecordsDetailTitle => '借用详情';

  @override
  String get borrowRecordsFieldWeek => '借用周次';

  @override
  String get borrowRecordsFieldDay => '星期';

  @override
  String get borrowRecordsFieldNode => '节次';

  @override
  String get borrowRecordsFieldRoom => '教室';

  @override
  String get borrowRecordsFieldCapacity => '教室容量';

  @override
  String get borrowRecordsFieldRemarks => '备注';

  @override
  String get dingtalkOriginalUrlLabel => '原网址';

  @override
  String get dingtalkOpenFailedTitle => '无法打开钉钉';

  @override
  String get dingtalkOpenFailedHint => '可复制原网址，稍后重新尝试。';

  @override
  String get libraryLoading => '正在加载图书馆';

  @override
  String get libraryReload => '重新加载图书馆';

  @override
  String get libraryWebClose => '关闭页面';

  @override
  String get libraryWebUnavailable => '这会儿打不开内置网页，等会儿再试。';

  @override
  String get libraryErrorExternalBrowser => '无法打开外部浏览器。';

  @override
  String get libraryErrorBlockedNavigation => '已阻止非 HTTPS 或不受信任的页面跳转。';

  @override
  String get libraryErrorCertificate => '图书馆连接证书验证失败，已停止加载。';

  @override
  String get libraryErrorLoadFailed => '图书馆页面没加载出来。先看看网络，再试一次。';

  @override
  String get libraryErrorHttpFailed => '图书馆这会儿给不了页面，等会儿再试。';

  @override
  String get libraryAutofillRequireLoginPage => '请先进入本馆网页登录页，再使用自动填充。';

  @override
  String get libraryAutofillDialogTitle => '填充图书馆登录';

  @override
  String get libraryAutofillAccountLabel => '图书馆账号';

  @override
  String get libraryAutofillPasswordLabel => '图书馆密码';

  @override
  String get libraryAutofillRememberTitle => '本机加密保存图书馆密码';

  @override
  String get libraryAutofillProtectionChecking => '正在检查本机密钥保护…';

  @override
  String get libraryAutofillProtectionUnavailable => '硬件密钥暂不可用，本次不保存密码';

  @override
  String get libraryAutofillProtectionGuest => '未登录教务账号，本次不保存密码';

  @override
  String get libraryAutofillSubmit => '仅填充，不登录';

  @override
  String get libraryAutofillClearSaved => '删除已保存的图书馆账密';

  @override
  String get libraryAutofillClearSavedFailed => '已保存的图书馆账密还没删掉。等会儿再试一次。';

  @override
  String get libraryAutofillClearSavedDone => '已删除本机保存的图书馆账密。';

  @override
  String get libraryAutofillFilled => '账密已填入；验证码和登录请在官方页面中自行完成。';

  @override
  String get libraryAutofillMissingFields => '未找到唯一登录输入框，请直接在官方页面输入。';

  @override
  String get libraryAutofillPageLeftReenter => '页面已离开本馆登录页，请重新进入后填充。';

  @override
  String get libraryAutofillPageLeftNotFilled => '页面已离开本馆登录页，未执行填充。';

  @override
  String get libraryAutofillSaveFailed => '图书馆账密没存进本机密钥保护。可以取消保存，或等会儿再试。';

  @override
  String get libraryAutofillFailed => '自动填充没完成。可以在官方页面手动输入。';

  @override
  String get libraryDefaultLoginTitle => '默认登录说明';

  @override
  String get libraryDefaultLoginBack => '返回填充';

  @override
  String get libraryDefaultLoginCredentials => '默认账号：学号\n默认密码：@Hatu+学号';

  @override
  String get libraryDefaultLoginNote =>
      '如果已修改密码，请使用修改后的密码。填写后仍需在图书馆官方页面自行完成登录。';

  @override
  String get libraryPasswordProtectionTitle => '图书馆密码保护';

  @override
  String get libraryPasswordProtectionBody =>
      '图书馆账密与教务账密独立。仅使用系统验证过的硬件密钥加密保存（StrongBox、TEE，或旧版系统无法进一步区分的硬件保护）；密文位于本机私有空间，不上传自建服务器，不随系统备份迁移。软件密钥设备不保存密码。只有你点击填充后，账密才会写入本馆官方登录页，不会自动提交。';

  @override
  String get libraryPasswordProtectionDebugBody =>
      '图书馆账密与教务账密独立。优先使用本机硬件密钥加密保存，设备不支持时，debug 版改用软件加密；密文位于本机私有空间，不上传自建服务器，不随系统备份迁移。只有你点击填充后，账密才会写入本馆官方登录页，不会自动提交。';

  @override
  String get libraryPasswordProtectionDontSave => '本次不保存';

  @override
  String get libraryPasswordProtectionConfirm => '了解并启用保存';

  @override
  String get librarySeatQrTitle => '图书馆官方二维码';

  @override
  String get librarySeatQrSemantics => '图书馆公众号官方二维码';

  @override
  String get librarySeatQrTapHint => '点击二维码可放大查看或截图';

  @override
  String get librarySeatQrViewerTitle => '公众号二维码';

  @override
  String get librarySeatSaveQr => '保存二维码';

  @override
  String get librarySeatSavingQr => '正在保存…';

  @override
  String get librarySeatSaveSuccess => '二维码已保存到相册';

  @override
  String get librarySeatSaveFailed => '二维码没保存上，再试一次；也可以点开二维码放大后截图。';

  @override
  String get librarySeatSavePermissionDenied =>
      '未获得保存权限，可以点击二维码放大后截图；复制昵称和打开微信仍可使用。';

  @override
  String get librarySeatCopyNickname => '复制公众号昵称';

  @override
  String librarySeatNicknameCopiedTemplate(String name) {
    return '已复制公众号昵称：$name';
  }

  @override
  String get librarySeatOpenWeChat => '打开微信';

  @override
  String get librarySeatOpenWeChatFailed => '未能打开微信，请确认已安装微信。你仍可保存二维码或复制公众号昵称。';

  @override
  String get librarySeatHowToTitle => '如何预约座位';

  @override
  String get librarySeatExpandGuideSemantics => '展开预约步骤';

  @override
  String get librarySeatCollapseGuideSemantics => '收起预约步骤';

  @override
  String get librarySeatHowToBody =>
      '打开微信后，可在扫一扫中从相册识别二维码，或搜索公众号昵称；进入公众号后选择『我的图书馆 → 座位预约』。';

  @override
  String get libraryAboutIntroduction => '本馆介绍';

  @override
  String get libraryAboutLayout => '功能布局';

  @override
  String get libraryAboutOpeningHours => '开放时间';

  @override
  String get libraryAboutLoadingFallback => '资料还在读取；如果一直出不来，等会儿再试。';

  @override
  String libraryImageFullscreenSemantics(String title) {
    return '全屏$title';
  }

  @override
  String libraryImageScalePercent(int percent) {
    return '缩放 $percent%';
  }

  @override
  String get libraryImageClose => '关闭全屏图片';

  @override
  String get libraryImageHint => '双指缩放 · 轻点关闭';

  @override
  String get libraryDatabasesGuideTitle => '数据库使用说明';

  @override
  String get libraryDatabasesGuideStep1Title => '1. 安装应用';

  @override
  String get libraryDatabasesGuideStep1Body => '在手机应用商店搜索“全球学术快报”并安装。';

  @override
  String get libraryDatabasesGuideStep2Title => '2. 注册登录';

  @override
  String get libraryDatabasesGuideStep2Body => '打开应用后用手机号注册，也可选择微信、QQ 或微博登录。';

  @override
  String get libraryDatabasesGuideStep3Title => '3. 立即关联';

  @override
  String get libraryDatabasesGuideStep3Body => '进入“我的”，点击“立即关联”。';

  @override
  String get libraryDatabasesGuideStep4Title => '4. 使用机构账户下载';

  @override
  String get libraryDatabasesGuideStep4Body => '在关联页面打开“使用机构账户下载”开关。';

  @override
  String get libraryDatabasesGuideStep5Title => '5. 位置关联';

  @override
  String get libraryDatabasesGuideStep5Body =>
      '选择“位置关联”，在校内（办公区域附近）完成机构绑定；关联后可在校外下载知网文献。';

  @override
  String get libraryDatabasesGuideFallback => '关联失败时，可返回数据库列表改用“中国知网”网页版。';

  @override
  String get libraryDatabaseLoading => '正在加载数据库';

  @override
  String get libraryDatabaseReload => '重新加载';

  @override
  String get libraryDatabaseOpenLinkFailed => '无法打开该链接。';

  @override
  String get libraryDatabaseErrorBlockedNavigation => '已阻止不受信任的链接跳转。';

  @override
  String get libraryDatabaseErrorCertificate => '数据库连接证书验证失败，已停止加载。';

  @override
  String get libraryDatabaseErrorLoadFailed => '页面没加载出来。先看看网络，再试一次。';

  @override
  String get libraryDatabaseErrorHttpFailed => '数据库这会儿给不了页面，等会儿再试。';

  @override
  String get homeworkItyxbLogin => '登录传智';

  @override
  String get homeworkCxLoginHint => '扫码或输入账号密码，登录后自动返回。';

  @override
  String get homeworkItyxbLoginHint => '扫码或输入账号密码，登录后自动返回。';

  @override
  String get homeworkLoginComplete => '登录完成';

  @override
  String get homeworkCourseTasks => '课程任务';

  @override
  String get homeworkTaskDetails => '作业详情';

  @override
  String get homeworkNoCourses => '暂无课程';

  @override
  String get homeworkNoTasks => '该课程暂无任务';

  @override
  String get homeworkTaskUnnamed => '未命名任务';

  @override
  String get homeworkTaskUrlUnavailable => '此任务暂无可用的网页地址。';

  @override
  String homeworkCxPartialFailure(int count) {
    return '$count 门课程未能同步，列表可能不全';
  }

  @override
  String get homeworkSyncFailedWithData => '同步失败，以下为上次结果';

  @override
  String get homeworkItyxbCanRelogin => '已保存账号密码，会话过期后可自动登录。';

  @override
  String get homeworkItyxbInvalidCredentials => '传智账号或密码不对，没有保存自动登录凭据。';

  @override
  String homeworkExam(String title) {
    return '考试 · $title';
  }

  @override
  String get homeworkDeadlinePattern => 'MM-dd HH:mm';

  @override
  String homeworkDueWithinHours(String date, int hours) {
    return '$date 截止 · 剩 $hours 小时';
  }

  @override
  String homeworkDueAt(String date) {
    return '$date 截止';
  }

  @override
  String homeworkExpiredAt(String date) {
    return '$date 已截止';
  }

  @override
  String homeworkDeadlineWithStatus(String deadline, String status) {
    return '$deadline · $status';
  }

  @override
  String get homeworkNotStarted => '未开始';

  @override
  String get homeworkInProgress => '进行中';

  @override
  String get homeworkEnded => '已结束';

  @override
  String get homeworkExpiredUnsubmitted => '已截止 · 未交';

  @override
  String get homeworkSubmitted => '已交卷';

  @override
  String homeworkScored(String score) {
    return '已交卷 · $score 分';
  }

  @override
  String get homeworkDueSoon => '有作业将在 48 小时内截止';

  @override
  String get coreHomeworkSourceAll => '全部';

  @override
  String homeworkPlatformCourseTemplate(String platform, String course) {
    return '$platform · $course';
  }

  @override
  String get homeworkAllNeedLogin => '暂未登录平台，登录后自动汇总作业';

  @override
  String homeworkAllPlatformMissing(String platform) {
    return '$platform未登录，登录后一并汇总未完成作业';
  }

  @override
  String get homeworkAllLoginNow => '去登录';

  @override
  String homeworkPlatformSyncFailed(String platform) {
    return '$platform 没同步上';
  }

  @override
  String homeworkPlatformSyncFailedWithData(String platform) {
    return '$platform同步失败，以下为上次结果';
  }

  @override
  String get profileEditIdentityHint => '换个昵称或头像';

  @override
  String get featureLayoutCardAction => '切换为宫格视图';

  @override
  String get featureLayoutListAction => '切换为列表视图';

  @override
  String get scheduleViewCalendar => '日历';

  @override
  String get scheduleViewQuadrant => '四象限';

  @override
  String get scheduleAddAction => '新建日程';

  @override
  String get scheduleEditTitle => '编辑日程';

  @override
  String get scheduleBackToToday => '回到今天';

  @override
  String scheduleDateMonthDayTemplate(int month, int day) {
    return '$month月$day日';
  }

  @override
  String scheduleDateYearMonthDayTemplate(int year, int month, int day) {
    return '$year年$month月$day日';
  }

  @override
  String scheduleDateWithWeekdayTemplate(String date, String weekday) {
    return '$date · $weekday';
  }

  @override
  String get scheduleRepeatNone => '不重复';

  @override
  String get scheduleRepeatDaily => '每天';

  @override
  String get scheduleRepeatWeekly => '每周';

  @override
  String scheduleRepeatWeeklyDaysTemplate(String days) {
    return '每周$days';
  }

  @override
  String get scheduleRepeatBiweekly => '每两周';

  @override
  String get scheduleRepeatMonthly => '每月';

  @override
  String get scheduleRepeatYearly => '每年';

  @override
  String get scheduleQuadrantImportantUrgent => '重要且紧急';

  @override
  String get scheduleQuadrantImportant => '重要不紧急';

  @override
  String get scheduleQuadrantUrgent => '紧急不重要';

  @override
  String get scheduleQuadrantNeither => '不重要不紧急';

  @override
  String get scheduleQuadrantEmpty => '暂无';

  @override
  String get scheduleCategoryHomework => '作业';

  @override
  String get scheduleCategoryExam => '考试';

  @override
  String get scheduleCategoryLife => '生活';

  @override
  String get scheduleCategoryOther => '其他';

  @override
  String get scheduleCategoryAdd => '新建分类';

  @override
  String get scheduleCategoryInputHint => '输入新分类名称';

  @override
  String get scheduleCategoryAddConfirm => '添加';

  @override
  String get scheduleReminderNone => '不提醒';

  @override
  String get scheduleReminderOnTime => '准时';

  @override
  String scheduleReminderBeforeTemplate(int minutes) {
    return '提前 $minutes 分钟';
  }

  @override
  String get scheduleUntitled => '未命名日程';

  @override
  String get scheduleDayEmpty => '这一天还没有日程';

  @override
  String scheduleMarkDoneSemantics(String title) {
    return '标记完成，$title';
  }

  @override
  String scheduleDeleteTaskSemantics(String title) {
    return '删除 $title';
  }

  @override
  String get scheduleDeleteAction => '删除';

  @override
  String scheduleDeletedTemplate(String title) {
    return '已删除「$title」';
  }

  @override
  String get scheduleUndoAction => '撤销';

  @override
  String get scheduleGuestNotice => '当前未登录，日程仅在本次会话中保留，登录后按账号独立保存。';

  @override
  String get scheduleSaveFailed => '日程没保存上，再试一次。';

  @override
  String get scheduleReloadAction => '重新加载';

  @override
  String get scheduleFieldTitle => '标题';

  @override
  String get scheduleTitleHint => '输入日程标题';

  @override
  String get scheduleFieldDate => '日期';

  @override
  String get scheduleFieldTime => '时间';

  @override
  String get scheduleTimeHour => '小时';

  @override
  String get scheduleTimeMinute => '分钟';

  @override
  String get scheduleTimeApply => '使用此时间';

  @override
  String get scheduleTimeInvalid => '请输入 0–23 小时和 0–59 分钟';

  @override
  String get scheduleFieldQuadrant => '象限';

  @override
  String get scheduleFieldReminder => '提前提醒';

  @override
  String get scheduleFieldCategory => '分类';

  @override
  String get scheduleFieldRepeat => '重复';

  @override
  String get scheduleFieldCourse => '关联课程';

  @override
  String get scheduleFieldNote => '备注';

  @override
  String get scheduleNoteHint => '补充地点、材料或说明';

  @override
  String get scheduleFieldSubtasks => '子项';

  @override
  String get scheduleSubtaskHint => '输入子项内容';

  @override
  String scheduleSubtaskDeleteSemantics(String title) {
    return '删除子项 $title';
  }

  @override
  String scheduleSubtaskToggleSemantics(String title) {
    return '切换子项完成状态，$title';
  }

  @override
  String get scheduleDeleteTaskButton => '删除日程';

  @override
  String get scheduleDeleteConfirmBody => '删除后无法恢复，需要重新创建。';

  @override
  String get scheduleDeleteConfirmAction => '确认删除';

  @override
  String get scheduleImportInputHint => '例如：明天下午三点交实验报告，周五上午十点高数小测';

  @override
  String get scheduleImportingHint => '正在整理成日程…';

  @override
  String get scheduleImportPreviewHint => '勾选要加入的日程。点开可修改，点击「加入日程」后保存。';

  @override
  String get scheduleImportConfirm => '加入日程';

  @override
  String get scheduleImportErrorMissingKey => '请先在 AI 设置中配置供应商、模型和 API Key。';

  @override
  String get scheduleImportErrorInvalidEndpoint => '接口地址必须是 https。';

  @override
  String get scheduleImportErrorInvalidModel => '请先在设置中填写服务端模型名。';

  @override
  String get scheduleImportErrorMissingContent => '接口返回里没有可用的内容。';

  @override
  String get scheduleImportErrorNoTasks => '没认出日程，换个说法再试。';

  @override
  String get scheduleImportErrorRejectedKey => 'API Key 被拒绝。';

  @override
  String scheduleImportErrorRejectedKeyCode(int code) {
    return 'API Key 被拒绝（$code）。';
  }

  @override
  String get scheduleImportErrorQuota => '用得太勤了，或者额度见底了。等会儿再试。';

  @override
  String get scheduleImportErrorServer => 'AI 这会儿罢工了，等会儿再试。';

  @override
  String scheduleImportErrorServerCode(int code) {
    return '服务端暂时不可用（$code）。';
  }

  @override
  String scheduleImportErrorHttpCode(int code) {
    return '请求失败（$code）。';
  }

  @override
  String scheduleImportErrorHttpDetail(int code, String detail) {
    return '请求失败（$code）：$detail';
  }

  @override
  String get scheduleImportErrorDns => '连不上 AI。检查网络，或者看看地址有没有填错。';

  @override
  String get scheduleImportErrorTimeout => 'AI 半天没动静，等会儿再试。';

  @override
  String get scheduleImportErrorNetwork => '网络不太对。先看看网络，再试一次。';

  @override
  String get scheduleImportErrorGeneric => '这次没整理成日程，等会儿再试。';

  @override
  String get reminderMasterSwitch => '课程提醒总开关';

  @override
  String get reminderMasterSubtitle => '为当前账号的未来课程安排本地提醒';

  @override
  String get reminderMasterEnabledHint => '按下方节点安排；是否送达取决于通知权限';

  @override
  String get reminderMasterDisabledHint => '已停止未来计划及现有课程提醒';

  @override
  String get reminderNodesTitle => '提前提醒节点';

  @override
  String get reminderNodesSubtitle => '对所有课程生效';

  @override
  String reminderNodesSelectedTemplate(String nodes) {
    return '已选：$nodes';
  }

  @override
  String get reminderNodesSeparator => '、';

  @override
  String get reminderNodeCustomLabel => '自定义提前分钟（1–120）';

  @override
  String get reminderNodeAdd => '添加自定义节点';

  @override
  String get reminderNodeMinuteRange => '请输入 1–120 的整数分钟';

  @override
  String get reminderNodeLimit => '最多设置 4 个不同提醒节点';

  @override
  String get reminderNodeDuplicate => '该提醒节点已存在';

  @override
  String get reminderNodeEmpty => '至少保留一个提醒节点';

  @override
  String get reminderLiveUpdates => '实时活动';

  @override
  String get reminderLiveUpdatesSubtitle => '在课前最多 30 分钟尝试系统胶囊；关闭不影响普通提醒';

  @override
  String get reminderHideDetails => '锁屏隐藏详情';

  @override
  String get reminderHideDetailsSubtitle => '使用通用提示，隐藏课程名和地点；最终显示受系统限制';

  @override
  String get reminderPermissionsTitle => '通知与权限';

  @override
  String get reminderNotificationsLabel => '通知权限';

  @override
  String get reminderNotificationsAllowed => '已允许';

  @override
  String get reminderNotificationsDenied => '未允许，课程提醒无法展示';

  @override
  String get reminderNotificationsAllow => '允许通知';

  @override
  String get reminderNotificationsSettings => '系统通知设置';

  @override
  String get reminderChannelLabel => '课程提醒渠道';

  @override
  String get reminderChannelEnabled => '已启用';

  @override
  String get reminderChannelDisabled => '已关闭，课程提醒无法展示';

  @override
  String get reminderExactAlarmLabel => '精确提醒';

  @override
  String get reminderExactAlarmAllowed => '已获准；深度休眠仍可能延迟密集节点';

  @override
  String get reminderExactAlarmDenied => '未获准，提醒可能延迟';

  @override
  String get reminderExactAlarmSettings => '闹钟与提醒权限';

  @override
  String get reminderLiveLabel => '实时活动状态';

  @override
  String get reminderLiveMasterOff => '总开关已关闭';

  @override
  String get reminderLiveDisabled => '已关闭；普通提醒独立运行';

  @override
  String get reminderLiveUnsupported => '系统不支持标准提升，使用普通通知';

  @override
  String get reminderLiveNotAllowed => '系统未允许提升，使用普通通知';

  @override
  String get reminderLiveAllowed => '已允许请求提升，是否展示胶囊由系统决定';

  @override
  String get reminderLiveSettings => '实时活动系统设置';

  @override
  String get reminderPromotableLabel => '通知提升特征';

  @override
  String get reminderPromotableYes => '已具备，不代表已展示胶囊';

  @override
  String get reminderPromotableNo => '不具备，当前使用普通通知';

  @override
  String get reminderPromotableUnknown => '尚无活动通知可检查';

  @override
  String get reminderPromotedLabel => '系统提升标记';

  @override
  String get reminderPromotedYes => '系统已返回提升标记；最终可见效果以设备为准';

  @override
  String get reminderPromotedNo => '未观察到提升标记';

  @override
  String get reminderDataLabel => '课表数据';

  @override
  String get reminderDataNoAccount => '未登录，课程提醒暂停';

  @override
  String get reminderDataNoSnapshot => '还没有同步成功的课表';

  @override
  String get reminderDataNoSemester => '课表缺少学期信息';

  @override
  String get reminderDataTodayNotCovered => '当前学期数据未覆盖今天';

  @override
  String get reminderMissingTimeLabel => '时间待确认';

  @override
  String reminderMissingTimeTemplate(int count) {
    return '$count 门课程无法确定开课时间，已跳过定时提醒';
  }

  @override
  String get reminderWhyTitle => '为什么没收到提醒？';

  @override
  String get reminderWhyBody =>
      '系统负责卡片、胶囊及动画。每个节点尝试提醒，上课即撤下；休眠、免打扰、强行停止和厂商限制可能影响投递。重新打开后只恢复未来节点，不补发过期提醒。';

  @override
  String get reminderSettingsLoadFailed => '无法读取课程提醒设置';

  @override
  String get reminderSettingsSaveFailed => '课程提醒设置没保存上，再试一次。';

  @override
  String get reminderSystemSettingsUnavailable => '系统没有提供此设置入口，请在系统设置中查看湖应通权限。';

  @override
  String get reminderGuideTitle => '课程提醒通知授权';

  @override
  String get reminderGuideBody => '课表已同步。允许通知后，可在上课前按设置节点提醒。系统实时活动是否展示仍由设备决定。';

  @override
  String get reminderGuideNote => '默认提前 15 分钟；可在「设置 › 课程提醒」修改或关闭。';

  @override
  String get reminderGuideDecline => '暂不授权';

  @override
  String get reminderGuideAllow => '允许课程通知';

  @override
  String get pluginsTitle => '插件';

  @override
  String get pluginsImportAction => '导入插件';

  @override
  String get pluginsGoManageAction => '前往插件管理';

  @override
  String pluginHookFailed(String name) {
    return '插件「$name」Hook 异常，建议停用或卸载该插件';
  }

  @override
  String get pluginHookManualInput => '此操作不支持预填参数，请手动填写';

  @override
  String get pluginMountScheduleMenu => '日程菜单';

  @override
  String get pluginsPlanTitle => '确认插件变更';

  @override
  String pluginsPlanEnable(String name) {
    return '启用「$name」';
  }

  @override
  String pluginsPlanDisable(String name) {
    return '停用「$name」';
  }

  @override
  String get pluginsPlanAffected => '以下插件将停用';

  @override
  String get pluginsPlanMissing => '这个插件想接入的位置没找到';

  @override
  String get pluginsHookTarget => '接入位置';

  @override
  String get pluginsHookAppearance => '改外观';

  @override
  String get pluginsHookClick => '改点击动作';

  @override
  String get pluginsHookBlock => '换掉整个入口';

  @override
  String get pluginsHookInstallStopped => '这个插件会改动入口，所以先不启用。确认接入位置没问题后再开。';

  @override
  String get pluginsUpdateStopped => '此次更新将停用当前插件，更新后需手动启用。';

  @override
  String pluginsPlanFailed(String reason) {
    return '插件变更失败：$reason';
  }

  @override
  String get pluginsTabAll => '全部';

  @override
  String get pluginsTabTimetable => '教务';

  @override
  String get pluginsTabFeatures => '功能';

  @override
  String get pluginsTabHomework => '作业';

  @override
  String get pluginsHeaderAll => '已安装插件';

  @override
  String get pluginsHeaderTimetable => '教务插件';

  @override
  String get pluginsHeaderFeatures => '功能插件';

  @override
  String get pluginsHeaderHomework => '作业插件';

  @override
  String get pluginsFooterHint => '点开一个插件，里面的小开关都归你管。';

  @override
  String get pluginsEmptyTitle => '这里还空空的';

  @override
  String get pluginsTabEmptyTitle => '这个分类还空着';

  @override
  String get pluginsTabEmptyDesc => '可以先导一个进来，或者去「全部」里看看。';

  @override
  String get pluginsStatusActiveTimetable => '主教务';

  @override
  String get pluginsStatusEnabled => '已启用';

  @override
  String get pluginsStatusDisabled => '已停用';

  @override
  String pluginsMetaTemplate(String author, String version) {
    return '$author · v$version';
  }

  @override
  String pluginsContribTimetableChip(String driver) {
    return '课表 · $driver';
  }

  @override
  String get pluginsContribNoticeBellChip => '站内通知';

  @override
  String pluginsContribFeaturesChip(int count) {
    return '功能 $count 项';
  }

  @override
  String pluginsContribHomeworkChip(int count) {
    return '作业源 $count 个';
  }

  @override
  String pluginsContribExtensionsChip(int count) {
    return '拓展 $count 项';
  }

  @override
  String get pluginsActionSetActiveTimetable => '设为默认教务';

  @override
  String get pluginsActionAiScheduleExtract => '从网页拿课表';

  @override
  String get pluginsActionDetails => '管理功能和设置';

  @override
  String get pluginsActionSelfTest => '给插件做个检查';

  @override
  String get pluginsActionExportJson => '导出插件';

  @override
  String get pluginsActionCopyJson => '复制配置';

  @override
  String get pluginsActionUninstall => '卸载';

  @override
  String get pluginsParseFailed => '插件解析失败';

  @override
  String pluginsInstalledToast(String name) {
    return '已安装插件「$name」';
  }

  @override
  String pluginsSuiteEnabledToast(String name) {
    return '已启用插件「$name」';
  }

  @override
  String pluginsSuiteDisabledToast(String name) {
    return '已停用插件「$name」';
  }

  @override
  String pluginsTimetableSelectedToast(String name) {
    return '已切换主教务为「$name」';
  }

  @override
  String pluginsExportSavedToast(String fileName) {
    return '已导出插件配置至 $fileName';
  }

  @override
  String get pluginsExportCopiedToast => '已将插件 JSON 配置复制到剪贴板';

  @override
  String get pluginsImportSheetTitle => '导入插件';

  @override
  String get pluginsImportFromFileTitle => '从本地文件导入';

  @override
  String get pluginsImportFromFileSubtitle =>
      '选择 .hatuplugin.json / .hatuplugin / .json 插件包文件';

  @override
  String get pluginsImportFromUrlTitle => '从 HTTPS 链接导入';

  @override
  String get pluginsImportFromUrlSubtitle => '用 https 链接下载；有校验码也可以填';

  @override
  String get pluginsImportPasteTitle => '粘贴插件 JSON 导入';

  @override
  String get pluginsImportPasteSubtitle => '粘贴符合 schemaVersion: 2 的插件配置文本';

  @override
  String get pluginsImportRepoTitle => '淘点新插件';

  @override
  String get pluginsImportRepoSubtitle => '逛逛社区插件，查查有没有更新';

  @override
  String get pluginsUrlImportTitle => '从 HTTPS 链接导入';

  @override
  String get pluginsUrlImportHint =>
      '仅接受 https:// 直链（禁止 HTTP 明文与自动跨站重定向，上限 2 MB）。';

  @override
  String get pluginsUrlFieldLabel => '插件 HTTPS 链接';

  @override
  String get pluginsUrlFieldHint => 'https://example.com/suite.hatuplugin.json';

  @override
  String get pluginsSha256FieldLabel => '可选 SHA-256 校验值（64 位十六进制）';

  @override
  String get pluginsSha256FieldHint => '留空跳过指纹匹配，建议配合官方索引哈希校验';

  @override
  String get pluginsUrlDownloadContinue => '下载并解析';

  @override
  String get pluginsUrlDownloading => '正在下载并校验…';

  @override
  String get pluginsUrlInvalid => '这个链接不太对。要用 https:// 开头的插件链接。';

  @override
  String pluginsUrlDownloadFailed(String error) {
    return '插件下载失败：$error';
  }

  @override
  String get pluginsPasteSheetTitle => '粘贴插件配置';

  @override
  String get pluginsPasteSheetGuide => '把插件的 .hatuplugin.json 文本粘进来。';

  @override
  String get pluginsPasteFromClipboard => '从剪贴板粘贴';

  @override
  String get pluginsClipboardEmpty => '剪贴板中没有可用文本';

  @override
  String get pluginsClipboardPasted => '已从剪贴板粘贴插件配置';

  @override
  String get pluginsPasteFieldHint => '在此粘贴插件 JSON 文本…';

  @override
  String get pluginsParseContinue => '解析并继续';

  @override
  String get pluginsInstallAsPrimary => '确认安装后，此插件将成为主教务，课表和校内功能将随之切换。';

  @override
  String pluginsReplacePrimary(String previous, String next) {
    return '确认安装后，主教务将从「$previous」切换为「$next」，课表与校内功能将随之切换。';
  }

  @override
  String get pluginsInstallConfirmTitle => '要安装这个插件吗？';

  @override
  String get pluginsInstallConfirmAction => '安装';

  @override
  String get pluginsInstallConfirmId => '插件标识';

  @override
  String get pluginsInstallConfirmAuthor => '作者';

  @override
  String get pluginsInstallConfirmVersion => '版本';

  @override
  String pluginsInstallConfirmUpgradeTemplate(
    String prevVersion,
    String nextVersion,
  ) {
    return 'v$nextVersion（覆盖升级：v$prevVersion → v$nextVersion）';
  }

  @override
  String get pluginsInstallConfirmHosts => '允许访问域名';

  @override
  String get pluginsInstallConfirmPermissions => '声明权限';

  @override
  String pluginPermissionNetworkTemplate(String host) {
    return '联网访问 $host';
  }

  @override
  String get pluginPermissionWebviewLogin => '在应用内网页里登录账号';

  @override
  String get pluginPermissionSandboxJs => '运行插件自带的小脚本';

  @override
  String get pluginPermissionTimetableReadWrite => '查看和整理你的课表';

  @override
  String get pluginPermissionFeatureMount => '在应用页面里加入口';

  @override
  String get pluginPermissionHomeworkRead => '查看作业';

  @override
  String get pluginPermissionHomeworkReadWrite => '查看和同步作业';

  @override
  String get pluginPermissionStorageExport => '把文件保存到本机';

  @override
  String get pluginPermissionClipboardWrite => '复制内容到剪贴板';

  @override
  String get pluginPermissionNavigationJump => '在应用里跳转到其他页面';

  @override
  String pluginPermissionUnknownTemplate(String permission) {
    return '未识别权限：$permission';
  }

  @override
  String get pluginsInstallConfirmContributes => '装好后，它能做这些事';

  @override
  String pluginsInstallConfirmTimetableLine(String school) {
    return '课表和教务：$school';
  }

  @override
  String pluginsInstallConfirmNoticeLine(String title) {
    return '课表顶栏通知铃铛：$title';
  }

  @override
  String pluginsInstallConfirmFeaturesLine(int count, String names) {
    return '功能页节点：$count 个（$names）';
  }

  @override
  String pluginsInstallConfirmHomeworkLine(int count, String names) {
    return '作业数据源：$count 个（$names）';
  }

  @override
  String pluginsInstallConfirmExtensionsLine(int count, String names) {
    return '拓展入口：$count 项（$names）';
  }

  @override
  String get pluginsUninstallConfirmTitle => '卸载插件';

  @override
  String get pluginsUninstallConfirmAction => '确认卸载';

  @override
  String pluginsUninstallConfirmActiveTimetable(String name) {
    return '确定要卸载「$name」吗？卸载后主教务将留空，该插件的课表与校内功能将停用。';
  }

  @override
  String pluginsUninstallConfirmNormal(String name) {
    return '确定要卸载「$name」吗？卸载后该插件挂载的功能节点、作业数据源与拓展入口将一并移除。';
  }

  @override
  String pluginsUninstalledToast(String name) {
    return '已卸载插件「$name」';
  }

  @override
  String get pluginsDetailMasterTitle => '启用此插件';

  @override
  String get pluginsDetailMasterSubtitle => '总开关关闭时，插件下全部课表、功能节点、作业源与拓展均会暂停挂载';

  @override
  String get pluginsDetailTimetableSection => '课表与校园通知';

  @override
  String get pluginsDetailTimetableToggle => '启用课表与教务接入';

  @override
  String get pluginsDetailNoticeBellToggle => '课表顶栏显示站内通知铃铛';

  @override
  String get pluginsDetailFeaturesSection => '功能区节点开关';

  @override
  String get pluginsDetailHomeworkSection => '作业平台开关';

  @override
  String get pluginsDetailExtensionsSection => '拓展动作与悬浮球开关';

  @override
  String get pluginsDetailExtensionRunNow => '立即执行';

  @override
  String get pluginsDetailPreferencesSection => '插件参数偏好';

  @override
  String get pluginsDetailPreferenceSave => '保存参数';

  @override
  String pluginsDetailPreferenceSavedToast(String label) {
    return '已保存设置「$label」';
  }

  @override
  String get pluginsDetailPreferenceNumberError => '请输入合法的数字';

  @override
  String get pluginsDetailToggleUpdatedToast => '已更新节点状态';

  @override
  String pluginsDetailHomeworkStatusTemplate(String status, String driver) {
    return '$status · $driver';
  }

  @override
  String get pluginsHomeworkLoggedIn => '已登录';

  @override
  String get pluginsHomeworkLoggedOut => '未登录';

  @override
  String get pluginsRepoSheetTitle => '插件仓库订阅源';

  @override
  String get pluginsRepoAddHint => '添加第三方或自建静态仓库的 https://.../index.json 地址';

  @override
  String get pluginsRepoUrlHint =>
      'https://raw.githubusercontent.com/.../index.json';

  @override
  String get pluginsRepoAddAction => '订阅仓库';

  @override
  String get pluginsRepoRefreshAction => '刷新并检查更新';

  @override
  String get pluginsRepoRemoveAction => '取消订阅';

  @override
  String get pluginsRepoEmptyTitle => '尚未订阅任何插件仓库';

  @override
  String get pluginsRepoEmptyDesc =>
      '可粘贴任意支持湖应通 Schema v2 静态索引（index.json）的 HTTPS 地址。';

  @override
  String pluginsRepoFetchFailed(String error) {
    return '拉取仓库索引失败：$error';
  }

  @override
  String pluginsRepoUpToDate(String version) {
    return '已是最新 v$version';
  }

  @override
  String pluginsRepoUpdateAvailable(String version) {
    return '发现新版 v$version';
  }

  @override
  String get pluginsRepoInstalledTag => '已安装';

  @override
  String get pluginsRepoInstallAction => '安装';

  @override
  String get pluginsRepoUpgradeAction => '更新';

  @override
  String pluginsRepoAddedToast(String name) {
    return '已订阅仓库「$name」';
  }

  @override
  String get pluginsRepoEmptyEntries => '该仓库索引暂未包含可用插件';

  @override
  String pluginsRepoCountSummary(int count) {
    return '共收录 $count 个插件';
  }

  @override
  String pluginsSelfTestTitle(String name) {
    return '插件自检诊断 · $name';
  }

  @override
  String get pluginsSelfTestRunning => '正在运行静态规范与端点可达性检测…';

  @override
  String get pluginsSelfTestRerun => '重新检测';

  @override
  String get pluginsSelfTestPassPill => '通过';

  @override
  String get pluginsSelfTestWarnPill => '警告';

  @override
  String get pluginsSelfTestFailPill => '失败';

  @override
  String get pluginsSelfTestAllPassedToast => '自检全部通过';

  @override
  String aiScheduleTitle(String school) {
    return '导入 $school 课表';
  }

  @override
  String get aiScheduleExtractAction => '导入课表';

  @override
  String get aiScheduleExtracting => '正在把课表拿进来…';

  @override
  String get aiScheduleHintReady => '先登录，打开你的周课表，再点「导入课表」。';

  @override
  String get aiScheduleErrorBlockedHost => '已拦截访问白名单外域名（仅允许当前插件声明域名）';

  @override
  String get aiScheduleErrorNoParser => '当前插件未配置 AISchedule 解析脚本 (jsParser)';

  @override
  String get aiScheduleRejectedTitle => '课表未通过宿主规范校验';

  @override
  String aiScheduleSavedFullLiveToast(int current, int max) {
    return '课表抓取成功，已开启实时状态与课程提醒（第 $current/$max 周）';
  }

  @override
  String aiScheduleSavedStaticOnlyToast(String reasons) {
    return '已保存静态课表，部分实时能力受限（$reasons）';
  }

  @override
  String get featuresEmptyNoPluginLabel => '暂无可用校园功能';

  @override
  String get featuresEmptyNoPluginDesc =>
      '客户端默认不内置具体学校入口；安装并启用包含功能节点的插件后，此处会自动挂载对应服务。';

  @override
  String get timetableEmptyNoPluginLabel => '尚未配置课表插件';

  @override
  String get timetableEmptyNoPluginDesc =>
      '请先前往「设置 → 插件」导入或启用学校课表插件，或使用 AISchedule 演示插件预览。';

  @override
  String timetableStaticComplianceWarning(String reasons) {
    return '当前课表仅以静态模式展示，已关闭今日高亮、进行中进度与课前提醒：$reasons';
  }

  @override
  String get timetableStaticComplianceFallbackReason => '缺少完整周历日期或作息时刻表';

  @override
  String get homeworkEmptyNoPluginLabel => '未启用任何作业平台';

  @override
  String get homeworkEmptyNoPluginDesc => '前往「设置 → 插件」安装或开启需要聚合的作业平台插件';

  @override
  String get pluginNodeSearchHint => '搜索列表项…';

  @override
  String get pluginNodeEmptyItems => '当前节点暂无可展示的数据条目';

  @override
  String pluginNodeCopiedToast(String value) {
    return '已复制：$value';
  }

  @override
  String pluginNodeRequiresAuthLabel(String school) {
    return '请先登录「$school」教务后查看';
  }

  @override
  String get pluginNodeFilterEmpty => '暂无匹配的筛选结果';

  @override
  String get pluginNodeWebBlocked => '已拦截跳转：目标网址不在插件允许域名白名单内';

  @override
  String get pluginNodeWebLoadFailed => '网页没加载出来。先看看网络。';

  @override
  String get pluginNodeWebClose => '关闭网页';

  @override
  String get pluginNodeExternalOpenFailedTitle => '未能直接拉起外部应用';

  @override
  String get pluginNodeExternalOpenFailedBody =>
      '未检测到对应外部应用或链接受系统限制，你可复制备用网页地址在浏览器打开。';

  @override
  String get pluginNodeExternalCopyFallback => '复制备用链接';

  @override
  String get pluginNodeExternalOpenRequested => '已发起外部应用跳转请求';

  @override
  String pluginFloatingBallMultiSemantics(int count) {
    return '快捷悬浮球菜单（$count 项可用拓展）';
  }

  @override
  String accountSchoolSectionWithName(String schoolName) {
    return '$schoolName账号';
  }

  @override
  String profileSchoolSectionWithName(String schoolName) {
    return '$schoolName用户信息';
  }

  @override
  String scheduleTeachingWeekTemplate(int week) {
    return '第 $week 周';
  }

  @override
  String get scheduleExpandMonthTooltip => '展开月历';

  @override
  String get scheduleCollapseWeekTooltip => '收起为周历';

  @override
  String scheduleCountdownTodayTemplate(String title) {
    return '今天 · $title';
  }

  @override
  String scheduleCountdownDaysTemplate(String title, int days) {
    return '距 $title $days 天';
  }

  @override
  String get scheduleFieldCountdown => '倒计时置顶';

  @override
  String get scheduleFieldCountdownHint => '在今天顶部展示剩余天数';

  @override
  String scheduleGroupOverdueTemplate(int count) {
    return '已逾期 ($count)';
  }

  @override
  String get scheduleRolloverAllAction => '顺延至今天';

  @override
  String scheduleRolloverDoneToast(int count) {
    return '已将 $count 项顺延至今天';
  }

  @override
  String get scheduleGroupUrgent => '快截止与重要';

  @override
  String get scheduleGroupTodayOther => '今日其他';

  @override
  String scheduleGroupUnscheduledTemplate(int count) {
    return '未安排 ($count)';
  }

  @override
  String scheduleGroupCompletedTemplate(int count) {
    return '已完成 ($count)';
  }

  @override
  String get scheduleDateUnscheduled => '未安排';

  @override
  String get scheduleSearchHint => '搜索日程、作业或课程';

  @override
  String get scheduleSearchEmpty => '没有匹配的日程或作业';

  @override
  String get scheduleHomeworkGoSubmit => '去交';

  @override
  String get scheduleHomeworkPlanAction => '设哪天做';

  @override
  String get scheduleHomeworkClearPlanAction => '恢复按截止日显示';

  @override
  String get scheduleHomeworkIgnoreAction => '忽略此作业';

  @override
  String scheduleHomeworkIgnoredToast(String title) {
    return '已忽略「$title」';
  }

  @override
  String scheduleHomeworkPlannedTagTemplate(String date) {
    return '计划 $date';
  }

  @override
  String scheduleHomeworkDueTodayTemplate(String time) {
    return '今天 $time 截止';
  }

  @override
  String scheduleHomeworkDueHoursTemplate(int hours) {
    return '剩 $hours 小时';
  }

  @override
  String scheduleHomeworkDueSoonMinutesTemplate(int minutes) {
    return '剩 $minutes 分钟';
  }

  @override
  String get scheduleHomeworkPlanSheetTitle => '安排作业时间';

  @override
  String get scheduleSwipeRescheduleAction => '改期';

  @override
  String get scheduleRescheduleSheetTitle => '修改日期';

  @override
  String get scheduleDateNextMonday => '下周一';

  @override
  String get scheduleRepeatUntilLabel => '重复截止';

  @override
  String get scheduleRepeatNoEnd => '长期有效';

  @override
  String get scheduleQuickAddHint => '输入事项，如：周五下午3点交高数报告';

  @override
  String get scheduleQuickAddExpandForm => '更多设置';

  @override
  String get scheduleAddedToast => '已加入日程';

  @override
  String get scheduleGuestMergeTitle => '发现未登录时的日程';

  @override
  String scheduleGuestMergeBodyTemplate(int count) {
    return '本机有 $count 项未登录时记录的日程，是否并入当前教务账号？';
  }

  @override
  String get scheduleGuestMergeConfirm => '并入当前账号';

  @override
  String get scheduleGuestMergeDiscard => '丢弃';

  @override
  String get timetableCourseSchedulesTitle => '课程相关日程';

  @override
  String get timetableAddCourseScheduleAction => '添加本课日程';

  @override
  String get noticeAddToScheduleAction => '加入日程';

  @override
  String get reminderScheduleChannelLabel => '日程提醒渠道';

  @override
  String get reminderScheduleChannelEnabled => '已启用';

  @override
  String get reminderScheduleChannelDisabled => '已关闭，日程提醒无法展示';

  @override
  String get aiHubOrbLabel => 'AI';

  @override
  String get aiHubEntryLabel => 'AI 助手';

  @override
  String get aiHubEntrySemantic => '打开 AI 助手';

  @override
  String get aiHubTitle => 'AI 助手';

  @override
  String get aiHubChatViewLabel => '对话';

  @override
  String get aiHubDashboardViewLabel => '看板';

  @override
  String get aiHubExpandFullscreenTooltip => '展开为全屏看板';

  @override
  String get aiHubCollapseHalfTooltip => '收起为半屏助手';

  @override
  String get aiHubCloseTooltip => '关闭助手';

  @override
  String get aiHubSessionsTooltip => '历史对话';

  @override
  String get aiHubPersonaMemoryTooltip => '人设与记忆';

  @override
  String get aiHubNewChatTooltip => '新建对话';

  @override
  String get aiHubOpenAiSettings => 'AI 设置';

  @override
  String get aiHubNoModelChipLabel => '未配置模型';

  @override
  String get aiHubNoModelTitle => 'AI 还没上岗';

  @override
  String get aiHubNoModelDescription =>
      '设置好 AI 后，学校里的事问它。图片或通知丢给它，它能整理成日程，也能帮你安排要做的事。';

  @override
  String get aiHubNoModelActionHint => '前往「设置 → AI 接口」完成配置';

  @override
  String get aiHubModelVisionBadge => '识图';

  @override
  String get aiHubModelReasoningBadge => '推理';

  @override
  String get aiHubReasoningEffortTooltip => '调整思考强度';

  @override
  String get aiHubReasoningLow => '低';

  @override
  String get aiHubReasoningMedium => '中';

  @override
  String get aiHubReasoningHigh => '高';

  @override
  String get aiHubReasoningUnsupported => '不支持';

  @override
  String aiHubModelSwitchSuccess(String model) {
    return '已切换至 $model';
  }

  @override
  String aiHubGreetingMorning(String name) {
    return '早上好，$name';
  }

  @override
  String aiHubGreetingAfternoon(String name) {
    return '下午好，$name';
  }

  @override
  String aiHubGreetingEvening(String name) {
    return '晚上好，$name';
  }

  @override
  String get aiHubGreetingDefaultUser => '同学';

  @override
  String get aiHubPulseTitle => '今日校园动态';

  @override
  String get aiHubBriefingNoEvents => '今天没有需要特别留意的事项，可以按自己的节奏安排。';

  @override
  String get aiHubBriefingPromptHint => '结合课表、作业、日程和通知，帮你安排今天';

  @override
  String get aiHubPulseZeroTokenBadge => '本地实时聚合';

  @override
  String get aiHubPulseNextCourseLabel => '下节课';

  @override
  String get aiHubPulseCurrentCourseLabel => '正在上课';

  @override
  String get aiHubPulseNoTimetable => '暂未同步课表';

  @override
  String get aiHubPulseNoMoreCourseToday => '今日课程已结束';

  @override
  String aiHarnessSetPreference(String setting, String value) {
    return '将「$setting」设为「$value」';
  }

  @override
  String get aiHarnessSettingOn => '开启';

  @override
  String get aiHarnessTimetableView => '课表默认视图';

  @override
  String get aiHarnessHistory => '历史对话搜索';

  @override
  String get aiHarnessSettings => '应用设置';

  @override
  String get aiHarnessSyncOnOpen => '打开应用时自动同步';

  @override
  String get aiHarnessSyncManual => '仅手动同步';

  @override
  String aiHarnessSyncIntervalMinutes(int minutes) {
    return '自动同步间隔：$minutes 分钟';
  }

  @override
  String get aiHarnessTimetable => '课表';

  @override
  String get aiHarnessHomework => '作业';

  @override
  String get aiHarnessExecutionPlan => '培养方案';

  @override
  String get aiHarnessNotices => '校园通知';

  @override
  String get aiHarnessClassrooms => '空闲教室';

  @override
  String get aiHarnessBorrowRecords => '教室借用记录';

  @override
  String get aiHarnessLibraryDatabases => '图书馆电子资源';

  @override
  String get aiHarnessApprovalTitle => '操作审批';

  @override
  String get aiHarnessContinue => '继续';

  @override
  String get aiHarnessReject => '拒绝';

  @override
  String get aiHarnessTimeQuestion => '你想在几点收到提醒？';

  @override
  String get aiHarnessAccountTitle => '登录账号';

  @override
  String get aiHarnessGradesTitle => '成绩查询';

  @override
  String aiHarnessFetchedAt(String time) {
    return '数据获取时间：$time';
  }

  @override
  String get aiHarnessStale => '未能获取最新数据';

  @override
  String get aiHarnessPermissionTitle => 'AI 助手操作权限';

  @override
  String get aiHarnessRequireApproval => '请求批准';

  @override
  String get aiHarnessAutoReview => 'YOLO 模式';

  @override
  String get aiHarnessFullAccess => '完全权限';

  @override
  String get aiHarnessReviewUnavailable => '审查暂不可用，是否继续执行这项操作？';

  @override
  String get aiHarnessNoAccountData => '当前账号资料不可用';

  @override
  String get aiHarnessNoResultData => '暂无可显示的数据';

  @override
  String get aiHarnessNoGradesData => '暂未获取到成绩数据';

  @override
  String get aiHarnessScheduleSaved => '日程提醒';

  @override
  String get aiHubPulseTodayScheduleLabel => '今日日程';

  @override
  String aiHubPulseScheduleOverdue(int pending, int overdue) {
    return '$pending 项待办 · $overdue 项逾期';
  }

  @override
  String get aiHubPulseScheduleEmpty => '今日暂无日程';

  @override
  String aiHubPulseNoticeCount(int count) {
    return '$count 条未读';
  }

  @override
  String get aiHubPulseNoticeClear => '已全部查阅';

  @override
  String get aiHubPulseNoticeLabel => '未读通知';

  @override
  String get aiHubPulseUrgentHomeworkLabel => '48 小时内截止';

  @override
  String get aiHubPulseNoUrgentHomework => '暂无临期作业';

  @override
  String aiHubPulseHomeworkCount(int count) {
    return '$count 项待交';
  }

  @override
  String aiHubPulseScheduleSummary(int pending) {
    return '$pending 项未完成日程';
  }

  @override
  String get aiHubGenerateBriefingButton => 'AI 生成今日行动简报';

  @override
  String get aiHubSectionCourses => '课程';

  @override
  String get aiHubSectionHomework => '作业';

  @override
  String aiHubPulseOverdueDaysLabel(int days) {
    return '逾期 $days 天';
  }

  @override
  String get aiHubPulseTimeUnset => '未设置时间';

  @override
  String get aiHubSectionCapabilities => 'AI 专项能力';

  @override
  String get aiHubCapScheduleImportTitle => '识图导日程';

  @override
  String get aiHubCapScheduleImportDesc => '拍照或粘贴通知文字，整理成个人日程';

  @override
  String get aiHubCapHomeworkPlanTitle => '赶 Due 规划';

  @override
  String get aiHubCapHomeworkPlanPrompt => '请查看我近期的未完成作业和这周课表，帮我制定赶 Due 完成计划。';

  @override
  String get aiHubCapHomeworkPlanDesc => '结合作业截止时间和课表空档，安排完成顺序';

  @override
  String get aiHubCapAcademicAuditTitle => '学业诊断';

  @override
  String get aiHubCapAcademicAuditPrompt => '请结合我的已修成绩与执行计划，分析目前学分进度和需要注意的课程。';

  @override
  String get aiHubCapAcademicAuditDesc => '盘点历年成绩、学分绩点与培养方案完成进度';

  @override
  String get aiHubCapClassroomFindTitle => '空教室推荐';

  @override
  String get aiHubCapClassroomFindPrompt => '帮我查询今天现在及接下来两节课有哪些空闲教室适合自习。';

  @override
  String get aiHubCapClassroomFindDesc => '按时段与教学楼快速筛选当前可用的自习空教室';

  @override
  String get aiHubCapNoticeDigestTitle => '通知提炼';

  @override
  String get aiHubCapNoticeDigestPrompt => '请帮我梳理最近未读的校内通知，提炼重点事项、截止时间和涉及人员。';

  @override
  String get aiHubCapNoticeDigestDesc => '总结未读站内通知要点，提取时间地点与关键要求';

  @override
  String get aiHubCapPersonaMemoryTitle => '人设与记忆';

  @override
  String get aiHubCapPersonaMemoryDesc => '定制 AI 助手性格与偏好，管理已记住的个人信息';

  @override
  String get aiHubContextHomework2 => '根据这周课表帮我规划作业完成顺序';

  @override
  String get aiHubThinkingInProgress => '正在思考…';

  @override
  String get aiHubThinkingLabel => '思考过程';

  @override
  String get aiHubToolInProgress => '正在调用校园能力…';

  @override
  String get aiHubCopyCode => '复制代码';

  @override
  String get aiRichTextLoadImage => '加载图片';

  @override
  String get aiRichTextDiagramFullScreen => '全屏查看图示';

  @override
  String get aiRichTextSaveImage => '保存 PNG';

  @override
  String get aiRichTextShareImage => '分享图片';

  @override
  String get aiRichTextImageSaved => '已保存图片';

  @override
  String get aiRichTextImageExportFailed => '这张图暂时导不出去，等会儿再试。';

  @override
  String get aiRichTextDiagram => '图示';

  @override
  String get aiHubCopyMessage => '复制内容';

  @override
  String get aiHubCopied => '已复制到剪贴板';

  @override
  String get aiHubRetry => '重试';

  @override
  String get aiHubStopGenerating => '停止生成';

  @override
  String get aiHubScrollToBottom => '回到底部';

  @override
  String get aiHubImageAttachedTag => '附图';

  @override
  String get aiHubEmptyChatHint => '问我任何关于课表、作业、成绩、空教室或日程安排的问题';

  @override
  String aiHubRequestFailed(String error) {
    return '请求未完成：$error';
  }

  @override
  String get aiHubUserRoleLabel => '我';

  @override
  String aiHubCardScheduleCreateTitle(int count) {
    return '待确认写入的日程（$count 项）';
  }

  @override
  String aiHubCardScheduleSelectedCount(int selected, int total) {
    return '已选 $selected/$total 项';
  }

  @override
  String get aiHubCardScheduleConfirmWrite => '确认写入日程';

  @override
  String aiHubCardScheduleWritten(int count) {
    return '已写入 $count 项日程并更新提醒';
  }

  @override
  String get aiHubCardScheduleEditItem => '编辑';

  @override
  String get aiHubCardScheduleTimeUnknown => '全天';

  @override
  String get aiHubCardScheduleTitleLabel => '日程标题';

  @override
  String get aiHubCardScheduleDateLabel => '日期';

  @override
  String get aiHubCardScheduleTimeLabel => '时间';

  @override
  String get aiHubCardScheduleNoteLabel => '备注';

  @override
  String get aiHubCardScheduleReminderLabel => '提醒';

  @override
  String get aiHubCardScheduleNoSelection => '请至少勾选一项日程';

  @override
  String get aiHubCardScheduleSelectAll => '全选';

  @override
  String get aiHubCardScheduleDeselectAll => '取消全选';

  @override
  String get aiHubCardScheduleWriteFailed => '日程没写进去，再试一次。';

  @override
  String get aiHubCardScheduleMutationTitle => '日程变更确认';

  @override
  String get aiHubCardScheduleMutationApply => '确认执行';

  @override
  String get aiHubCardScheduleMutationApplied => '已完成变更';

  @override
  String get aiHubCardScheduleMutationUpdate => '修改日程';

  @override
  String get aiHubCardScheduleMutationDelete => '删除日程';

  @override
  String get aiHubCardScheduleMutationComplete => '标记完成';

  @override
  String get aiHubCardScheduleMutationFailed => '日程变更没完成，再试一次。';

  @override
  String get aiHubCardMemorySavedTitle => '已沉淀至个人记忆库';

  @override
  String get aiHubCardMemoryUndo => '撤销记住';

  @override
  String get aiHubCardMemoryUndone => '已从记忆库移除';

  @override
  String get aiHubCardControlTitle => '客户端操控执行结果';

  @override
  String get aiHubCardDeepLinkAction => '立即前往';

  @override
  String get aiComposerOptions => '更多输入选项';

  @override
  String get aiComposerUploadFile => '上传文件';

  @override
  String get aiComposerUploadImage => '上传图片';

  @override
  String aiComposerSubmenu(String label) {
    return '$label ›';
  }

  @override
  String get aiComposerModels => '模型切换';

  @override
  String get aiComposerPersonas => '人格切换';

  @override
  String aiHubInputPlaceholder(String persona) {
    return '问问$persona…';
  }

  @override
  String get aiHubSwitchToVoiceTooltip => '切换语音输入';

  @override
  String get aiHubSwitchToKeyboardTooltip => '切换键盘输入';

  @override
  String get aiHubRemoveImageTooltip => '移除图片';

  @override
  String get aiHubSendTooltip => '发送';

  @override
  String get aiHubToolsUnavailable => '当前模型无法调用工具，本轮将以文字回复。';

  @override
  String get aiHubVisionNotSupported =>
      '当前所选模型未开启识图能力，可在 AI 接口设置中切换支持识图的模型或开启「识图」开关';

  @override
  String get aiHubVoiceHoldToTalk => '按住说话';

  @override
  String get aiHubVoiceReleaseToSend => '松手发送 · 上滑取消 · 右滑转文字';

  @override
  String get aiHubVoiceSlideUpCancel => '松开手指，取消发送';

  @override
  String get aiHubVoiceSlideRightEdit => '松开手指，转文字微调';

  @override
  String get aiHubVoiceListeningPlaceholder => '正在倾听，请说话…';

  @override
  String get aiHubVoiceRecognizing => '正在识别…';

  @override
  String get aiHubVoiceCancelled => '已取消语音输入';

  @override
  String get aiHubVoiceMicDenied => '未授予麦克风权限，无法使用语音输入';

  @override
  String get aiHubVoicePermissionTip => '请在系统弹窗或设置中允许麦克风权限';

  @override
  String get aiHubVoiceNoMatch => '没听清，再说一次。';

  @override
  String get aiHubVoiceUnavailable => '当前设备暂不可用系统语音识别';

  @override
  String get aiHubImageLoadFailed => '读取图片失败，请重新选择';

  @override
  String get aiHubImageTooLarge => '图片超过 8 MB，压缩后再发一次。';

  @override
  String get aiHubSheetPersonaTab => '角色人设';

  @override
  String get aiHubSheetMemoryTab => '个人记忆库';

  @override
  String get aiHubPersonaActiveTag => '当前使用';

  @override
  String get aiHubPersonaCustomTag => '自定义';

  @override
  String get aiHubPersonaAddButton => '新建人设';

  @override
  String get aiHubPersonaCreateTitle => '新建人设';

  @override
  String get aiHubPersonaEditTitle => '编辑人设';

  @override
  String get aiHubPersonaNameLabel => '人设名称';

  @override
  String get aiHubPersonaNameHint => '例如：严谨学霸导师';

  @override
  String get aiHubPersonaTaglineLabel => '一句话简介';

  @override
  String get aiHubPersonaTaglineHint => '一句话描述 TA 的风格与专长';

  @override
  String get aiHubPersonaGreetingLabel => '问候语模板';

  @override
  String get aiHubPersonaGreetingHint => '例如：你好，今天想先了解哪些校园动态？';

  @override
  String get aiHubPersonaPromptHint => '描述助手的语气、回答风格与侧重点';

  @override
  String get aiHubPersonaDeleteTitle => '删除自定义人设';

  @override
  String aiHubPersonaDeleteMessage(String name) {
    return '确认删除助手「$name」吗？';
  }

  @override
  String aiHubPersonaSavedToast(String name) {
    return '已保存人设「$name」';
  }

  @override
  String aiHubPersonaDeletedToast(String name) {
    return '已删除人设「$name」';
  }

  @override
  String aiHubPersonaSwitchedToast(String name) {
    return '已切换人设为「$name」';
  }

  @override
  String get aiHubMemoryAddButton => '新增记忆';

  @override
  String get aiHubMemoryCreateTitle => '新增记忆';

  @override
  String get aiHubMemoryEditTitle => '编辑记忆';

  @override
  String get aiHubMemoryClearAllButton => '清空该助手的记忆';

  @override
  String get aiHubMemoryClearConfirmTitle => '清空该助手的记忆';

  @override
  String aiHubMemoryClearConfirmMessage(int count) {
    return '确认删除该助手拥有的 $count 条记忆吗？此操作不可撤销。';
  }

  @override
  String get aiHubMemoryContentLabel => '记忆内容';

  @override
  String get aiHubMemoryContentHint => '例如：我是软件工程专业，习惯晚上去图书馆三楼自习';

  @override
  String get aiHubMemoryCategoryLabel => '分类';

  @override
  String get aiHubMemoryCategoryHabit => '作息习惯';

  @override
  String get aiHubMemoryCategoryProfile => '用户画像';

  @override
  String get aiHubMemoryCategoryTask => '任务约定';

  @override
  String get aiHubMemoryCategoryAcademic => '学业背景';

  @override
  String get aiHubMemoryCategoryLife => '校园生活';

  @override
  String get aiHubMemoryCategoryOther => '其他';

  @override
  String get aiHubMemorySearchHint => '搜索记忆内容';

  @override
  String get aiHubMemoryFilterAll => '全部';

  @override
  String get aiHubMemoryStatusFilterActive => '有效';

  @override
  String get aiHubMemoryStatusFilterArchived => '已归档';

  @override
  String get aiHubMemorySharedBadge => '跨人格共享';

  @override
  String get aiHubMemoryArchivedBadge => '已归档';

  @override
  String get aiHubMemoryForgottenBadge => '已遗忘';

  @override
  String aiHubMemoryOwnerBadge(String name) {
    return '所属：$name';
  }

  @override
  String get aiHubMemoryActionArchive => '归档';

  @override
  String get aiHubMemoryActionRestore => '恢复';

  @override
  String get aiHubMemoryActionSetCore => '设为常驻';

  @override
  String get aiHubMemoryActionClearCore => '取消常驻';

  @override
  String get aiHubMemoryActionHistory => '历史版本';

  @override
  String get aiHubMemoryArchiveToast => '已归档，摘要仍可在相关对话中召回';

  @override
  String get aiHubMemoryArchivePlainToast => '已归档该条记忆';

  @override
  String get aiHubMemoryRestoreToast => '已恢复该条记忆';

  @override
  String get aiHubMemoryForgetTitle => '删除这条长期记忆';

  @override
  String get aiHubMemoryForgetMessage =>
      '仅删除这条长期记忆，原始聊天仍保留。删除后不会参与常驻、自动召回和后台整理。';

  @override
  String get aiHubMemoryForgetToast => '已删除这条长期记忆，原始聊天仍保留';

  @override
  String get aiHubMemoryCoreToast => '已更新常驻设置';

  @override
  String get aiHubMemoryBudgetTitle => '常驻预算';

  @override
  String get aiHubMemoryBudgetOver => '超出预算，请合并或取消部分常驻';

  @override
  String aiHubMemoryBudgetTotal(int used, int limit) {
    return '总计 $used/$limit';
  }

  @override
  String get aiHubMemorySemanticTitle => '语义召回';

  @override
  String get aiHubMemorySemanticOn => '已启用在线语义召回';

  @override
  String get aiHubMemorySemanticOff => '未配置 embedding 模型，仅使用本地关键词';

  @override
  String aiHubMemorySemanticLast(int count) {
    return '最近一轮命中 $count 条';
  }

  @override
  String aiHubMemorySemanticDegraded(String reason) {
    return '上次召回已降级：$reason';
  }

  @override
  String get aiHubMemoryDegradationNoRoute => '没有可用的 embedding 路由';

  @override
  String get aiHubMemoryDegradationDisabled => '语义召回未启用';

  @override
  String get aiHubMemoryDegradationTimeout => '在线语义请求超时';

  @override
  String get aiHubMemoryDegradationFailed => '在线语义请求失败';

  @override
  String get aiHubMemoryDegradationRateLimited => '在线语义服务限流';

  @override
  String get aiHubMemoryDegradationSensitive => '当前问题含敏感信息，已禁止外发';

  @override
  String get aiHubMemoryDegradationNoSignal => '本轮无检索信号';

  @override
  String get aiHubMemoryOperationsTitle => '整理记录';

  @override
  String get aiHubMemoryOperationsEmpty => '暂无整理记录';

  @override
  String get aiHubMemoryOperationsEntry => '查看整理记录';

  @override
  String aiHubMemoryOperationsCount(int count) {
    return '$count 条记录';
  }

  @override
  String get aiHubMemoryOperationAdd => '新增';

  @override
  String get aiHubMemoryOperationUpdate => '更新';

  @override
  String get aiHubMemoryOperationMerge => '合并';

  @override
  String get aiHubMemoryOperationArchive => '归档';

  @override
  String get aiHubMemoryOperationRestore => '恢复';

  @override
  String get aiHubMemoryOperationForget => '遗忘';

  @override
  String get aiHubMemoryOperationImport => '导入';

  @override
  String get aiHubMemoryOperationCuration => '后台整理';

  @override
  String get aiHubMemoryActorUser => '用户';

  @override
  String get aiHubMemoryActorDialogue => '对话模型';

  @override
  String get aiHubMemoryActorBackground => '后台任务';

  @override
  String get aiHubMemoryActorImport => '备份导入';

  @override
  String aiHubMemoryOperationResult(String kind, String actor) {
    return '$kind · $actor';
  }

  @override
  String aiHubMemoryOperationConflicts(int count) {
    return '$count 条冲突';
  }

  @override
  String get aiHubMemoryOperationPreviewEmpty => '（无正文快照）';

  @override
  String get aiHubMemoryHistoryTitle => '历史版本';

  @override
  String get aiHubMemoryHistoryEmpty => '暂无历史版本';

  @override
  String aiHubMemoryHistoryRevision(int revision) {
    return '版本 $revision';
  }

  @override
  String get aiHubMemoryHistoryBefore => '变更前';

  @override
  String get aiHubMemoryHistoryAfter => '变更后';

  @override
  String aiHubMemoryHistorySource(String id) {
    return '来源会话：$id';
  }

  @override
  String aiHubMemoryHistoryReason(String reason) {
    return '原因：$reason';
  }

  @override
  String get aiHubMemoryCurationRun => '立即整理';

  @override
  String get aiHubMemoryCurationRunning => '正在整理…';

  @override
  String aiHubMemoryCurationDone(int merged, int archived) {
    return '已整理 $merged 组合并、$archived 条归档';
  }

  @override
  String get aiHubMemoryCurationNoChange => '没有需要整理的记忆';

  @override
  String get aiHubMemoryCurationFailed => '整理失败，请稍后重试';

  @override
  String aiHubMemoryCurationLast(String time) {
    return '上次整理：$time';
  }

  @override
  String get aiHubMemoryCurationNever => '尚未整理';

  @override
  String get aiHubMemorySearchEmpty => '没有匹配的记忆';

  @override
  String get aiHubBackupExportTitle => '加密导出';

  @override
  String get aiHubBackupExportSubtitle => '用口令加密人格与记忆，可在本机或新设备恢复';

  @override
  String get aiHubBackupExportPassword => '设置导出密码';

  @override
  String get aiHubBackupExportPasswordConfirm => '再次输入密码';

  @override
  String get aiHubBackupExportPasswordHint => '至少 8 位；密码无法找回，请自行妥善保管';

  @override
  String get aiHubBackupExportPasswordTooShort => '密码至少 8 位';

  @override
  String get aiHubBackupExportPasswordMismatch => '两次输入的密码不一致';

  @override
  String get aiHubBackupExportAction => '导出加密备份';

  @override
  String get aiHubBackupExportSuccess => '加密备份已导出';

  @override
  String get aiHubBackupExportCancelled => '已取消导出';

  @override
  String get aiHubBackupExportFailed => '导出失败，请稍后重试';

  @override
  String get aiHubBackupExportWarning => '密码无法找回；备份中不含 API Key、密码与 Cookie';

  @override
  String get aiHubBackupImportSubtitle => '选择 .hatubackup 文件，先预览再合入';

  @override
  String get aiHubBackupImportAction => '选择备份文件';

  @override
  String get aiHubBackupImportPickFailed => '无法读取所选文件';

  @override
  String get aiHubBackupImportPasswordTitle => '输入备份密码';

  @override
  String get aiHubBackupImportWrongPassword => '密码错误或文件已被篡改';

  @override
  String get aiHubBackupImportUnsupported => '备份格式版本不受支持';

  @override
  String get aiHubBackupImportCorrupt => '备份文件损坏或格式不正确';

  @override
  String get aiHubBackupImportPreviewTitle => '导入预览';

  @override
  String aiHubBackupImportPreviewSummary(
    int personas,
    int memories,
    int archived,
    int conflicts,
  ) {
    return '人格 $personas 个 · 记忆 $memories 条 · 归档 $archived 条 · 冲突 $conflicts 条';
  }

  @override
  String aiHubBackupImportPreviewForgotten(int count) {
    return '$count 条已遗忘记忆默认保持遗忘';
  }

  @override
  String get aiHubBackupImportPreviewRestoreForgotten => '同时恢复已遗忘条目';

  @override
  String aiHubBackupImportPreviewRestoring(int count) {
    return '将恢复 $count 条已遗忘记忆';
  }

  @override
  String get aiHubBackupImportMergeAction => '合入当前数据';

  @override
  String aiHubBackupImportSuccess(int memories) {
    return '已合入 $memories 条记忆';
  }

  @override
  String get aiHubBackupImportFailed => '导入失败，现有数据未改动';

  @override
  String get aiHubBackupImportEmpty => '备份中没有可导入的内容';

  @override
  String get aiSettingsEmbeddingTitle => '语义记忆召回';

  @override
  String get aiSettingsEmbeddingSubtitle =>
      '复用当前供应商与密钥调用 embedding；失败自动降级为本地关键词';

  @override
  String get aiSettingsEmbeddingEnabled => '启用在线语义召回';

  @override
  String get aiSettingsEmbeddingProvider => 'Embedding 供应商';

  @override
  String get aiSettingsEmbeddingModel => 'Embedding 模型 ID';

  @override
  String get aiSettingsEmbeddingModelHint => '例如 text-embedding-3-small';

  @override
  String get aiSettingsEmbeddingSaved => '语义召回设置已保存';

  @override
  String get aiSettingsCurationTitle => '后台自动整理';

  @override
  String get aiSettingsCurationSubtitle => '每日最多一次，本地合并重复与归档旧任务，可在整理记录查看';

  @override
  String aiHubMemoryCountSummary(int count) {
    return '共 $count 条记忆';
  }

  @override
  String get aiHubMemoryEmpty => '暂无记忆条目。在对话中对 AI 说「帮我记住…」，或点击右上角手动添加。';

  @override
  String get aiHubMemorySavedToast => '已保存至个人记忆库';

  @override
  String get aiHubMemoryClearedToast => '已清空该助手拥有的记忆';

  @override
  String get aiHubSessionsSheetTitle => '对话历史';

  @override
  String get aiHubSessionsClearAll => '清空当前助手的历史';

  @override
  String get aiHubSessionsClearConfirmTitle => '清空对话历史';

  @override
  String get aiHubSessionsClearConfirmMessage => '确认删除全部历史对话吗？';

  @override
  String get aiHubSessionsEmpty => '暂无历史对话记录';

  @override
  String get aiHubSessionUntitled => '新对话';

  @override
  String get aiHubSessionActiveTag => '当前';

  @override
  String aiHubSessionMessageCount(int count) {
    return '$count 条消息';
  }

  @override
  String get aiHubForkSession => '从此处分叉新对话';

  @override
  String get aiHubTurnDeleteTitle => '删除这条提问和回复';

  @override
  String get aiHubSessionDeleteTitle => '删除对话';

  @override
  String aiHubSessionDeleteMessage(String title) {
    return '确认删除「$title」吗？';
  }

  @override
  String get aiHubSessionDeletedToast => '已删除对话';

  @override
  String get aiHubSessionsClearedToast => '已清空对话历史';

  @override
  String get aiHubEditAction => '编辑';

  @override
  String get aiHubCollapseAction => '收起';

  @override
  String get aiHubExpandAction => '展开';

  @override
  String get aiHubDeleteAction => '删除';

  @override
  String get aiHubCancelAction => '取消';

  @override
  String get aiHubSaveAction => '保存';

  @override
  String get aiHubConfirmAction => '确认';

  @override
  String get aiHubCardPluginFeatureTag => '插件功能';

  @override
  String get aiHubCardPluginExtensionTag => '插件扩展';

  @override
  String get aiHubCardPluginCenterTag => '插件中心';

  @override
  String get aiHubCardPluginOpenNodeAction => '打开功能';

  @override
  String get aiHubCardPluginRunExtensionAction => '执行扩展';

  @override
  String get aiHubCardPluginOpenCenterAction => '管理插件';

  @override
  String get aiHubPluginUnavailableToast => '该插件能力当前未启用或已卸载';

  @override
  String get aiHubAssistantLoadError => '暂时无法读取助手与记忆';

  @override
  String get aiHubAssistantWriteError => '刚才那一步没完成，再试一次。';

  @override
  String get aiHubSheetRetry => '重试';

  @override
  String get aiHubSoulTitle => 'SOUL（Markdown 原文）';

  @override
  String get aiHubSoulImport => '导入 SOUL（.md）';

  @override
  String get aiHubSoulImportCreate => '用文件新建助手';

  @override
  String aiHubSoulImportReplace(String name) {
    return '替换「$name」的 SOUL';
  }

  @override
  String get aiHubSoulImportReplaceHint => '仅替换 SOUL 原文，保留助手名称、头像、记忆和会话。';

  @override
  String get aiHubSoulImportError => '请选择包含文本且不超过 64 KiB 的 UTF-8 Markdown 文件。';

  @override
  String get aiHubSoulLengthError => 'SOUL 原文不能超过 64 KiB。';

  @override
  String get aiHubSoulSaved => '已保存 SOUL';

  @override
  String get aiHubSoulHistory => 'SOUL 历史版本';

  @override
  String get aiHubSoulHistoryEmpty => '暂无 SOUL 历史版本';

  @override
  String aiHubSoulVersion(int version) {
    return '版本 $version';
  }

  @override
  String get aiHubSoulRestoreTitle => '恢复此 SOUL 版本？';

  @override
  String get aiHubSoulRestoreHint => '此版本将成为当前 SOUL，当前版本将进入历史记录。';

  @override
  String get aiHubRestoreAction => '恢复';

  @override
  String get aiHubPersonaAvatarLabel => '头像';

  @override
  String get aiHubPersonaAvatarBot => '通用助手';

  @override
  String get aiHubPersonaAvatarBook => '学习';

  @override
  String get aiHubPersonaAvatarSparkle => '灵感';

  @override
  String get aiHubPersonaAvatarHeart => '陪伴';

  @override
  String get aiHubPersonaAvatarSchedule => '日程规划';

  @override
  String get aiHubPersonaAvatarDue => '赶 Due';

  @override
  String get aiHubPersonaAvatarCampus => '校园向导';

  @override
  String get aiHubPersonaAvatarColorOriginalLightCoolBlue => '原底色 · 浅冷蓝';

  @override
  String get aiHubPersonaAvatarColorLightCoral => '浅珊瑚';

  @override
  String get aiHubPersonaAvatarColorSageGreen => '鼠尾草绿';

  @override
  String get aiHubPersonaAvatarColorWheatYellow => '麦黄';

  @override
  String get aiHubPersonaAvatarColorSkyAzure => '天青';

  @override
  String get aiHubPersonaAvatarColorLotusPurple => '藕紫';

  @override
  String get aiHubPersonaAvatarColorWarmTerracotta => '暖陶土';

  @override
  String get aiHubPersonaAvatarColorGrayBlue => '灰蓝';

  @override
  String get aiHubPersonaAvatarColorDeepTeal => '深青';

  @override
  String get aiHubPersonaAvatarColorDeepIndigoPurple => '深靛紫';

  @override
  String get aiHubPersonaAvatarColorOriginalLightSageGreen => '原底色 · 浅鼠尾草绿';

  @override
  String get aiHubPersonaAvatarColorMaltYellow => '麦芽黄';

  @override
  String get aiHubPersonaAvatarColorShallowWaterCyan => '浅水青';

  @override
  String get aiHubPersonaAvatarColorRosePottery => '玫瑰陶';

  @override
  String get aiHubPersonaAvatarColorMossGreen => '苔绿';

  @override
  String get aiHubPersonaAvatarColorBluePurple => '蓝紫';

  @override
  String get aiHubPersonaAvatarColorMistyBlueGray => '雾蓝灰';

  @override
  String get aiHubPersonaAvatarColorGrayRose => '灰玫瑰';

  @override
  String get aiHubPersonaAvatarColorPinkGrayRose => '粉灰玫瑰';

  @override
  String get aiHubPersonaAvatarColorMediumBlue => '中蓝';

  @override
  String get aiHubPersonaAvatarColorGrayPurpleBlue => '灰紫蓝';

  @override
  String get aiHubPersonaAvatarColorWarmBrown => '暖棕';

  @override
  String get aiHubPersonaAvatarColorCyanGray => '青灰';

  @override
  String get aiHubPersonaAvatarColorDeepPurpleGray => '深紫灰';

  @override
  String get aiHubPersonaAvatarColorDeepBlueGray => '深蓝灰';

  @override
  String get aiHubPersonaAvatarColorOriginalMutedRose => '原底色 · 灰调玫瑰';

  @override
  String get aiHubPersonaAvatarColorLightLotusRoot => '浅藕荷';

  @override
  String get aiHubPersonaAvatarColorMistySkyBlue => '雾天青';

  @override
  String get aiHubPersonaAvatarColorLightWheat => '浅麦';

  @override
  String get aiHubPersonaAvatarColorLightSage => '浅鼠尾草';

  @override
  String get aiHubPersonaAvatarColorWarmPotteryPink => '暖陶粉';

  @override
  String get aiHubPersonaAvatarColorGrayPurple => '灰紫';

  @override
  String get aiHubPersonaAvatarColorDeepMistBlue => '深雾蓝';

  @override
  String get aiHubPersonaAvatarColorDeepRoseGray => '深玫瑰灰';

  @override
  String get aiHubPersonaAvatarColorOriginalMutedCoral => '原底色 · 灰调珊瑚';

  @override
  String get aiHubPersonaAvatarColorLightPotteryPink => '浅陶粉';

  @override
  String get aiHubPersonaAvatarColorLotusRootPurple => '藕荷';

  @override
  String get aiHubPersonaAvatarColorOriginalLakeBlue => '原底色 · 湖蓝';

  @override
  String get aiHubPersonaAvatarColorShallowWaterGreen => '浅水绿';

  @override
  String get aiHubPersonaAvatarColorLightPottery => '浅陶';

  @override
  String get aiHubPersonaAvatarColorMediumLakeBlue => '中湖蓝';

  @override
  String get aiHubPersonaAvatarColorDeepWaterCyan => '深水青';

  @override
  String get aiHubPersonaAvatarColorInkGreen => '墨绿';

  @override
  String get aiHubPersonaAvatarColorDeepTealGray => '深青灰';

  @override
  String get aiHubPersonaAvatarColorMistyBlue => '雾蓝';

  @override
  String get aiHubPersonaAvatarColorWaterCyanGray => '水青灰';

  @override
  String get aiHubPersonaAvatarColorMistyPurple => '雾紫';

  @override
  String get aiHubPersonaAvatarColorLabel => '底色';

  @override
  String aiHubPersonaAvatarColorSwatch(String name) {
    return '底色 $name';
  }

  @override
  String get aiHubPersonaAvatarPhoto => '自定义照片';

  @override
  String get aiHubPersonaAvatarEntry => '上传或粘贴';

  @override
  String get aiHubPersonaAvatarUploadPhoto => '上传照片';

  @override
  String get aiHubPersonaAvatarPastePhoto => '粘贴照片';

  @override
  String get aiHubPersonaAvatarPasteEmpty => '剪贴板里没有可用的照片';

  @override
  String get aiHubPersonaAvatarPrevRole => '上一个角色';

  @override
  String get aiHubPersonaAvatarNextRole => '下一个角色';

  @override
  String get aiHubPersonaAvatarError => '无法使用所选图片，请换一张试试。';

  @override
  String get aiHubPersonaUnknown => '未知助手';

  @override
  String get aiHubMemoryCore => '常驻';

  @override
  String get aiHubMemoryEnabled => '启用记忆';

  @override
  String get aiHubMemoryDisabled => '已停用';

  @override
  String get aiHubMemoryPin => '设为常驻';

  @override
  String get aiHubMemoryUnpin => '取消常驻';

  @override
  String get aiHubMemoryResetCore => '恢复自动判断';

  @override
  String get aiHubMemoryShareTitle => '共享给其他助手';

  @override
  String aiHubMemoryShareCount(int count) {
    return '已共享给 $count 位助手';
  }

  @override
  String get aiHubMemoryShareEmpty => '暂无其他可共享的助手';

  @override
  String get aiHubBackupTitle => '助手与记忆备份';

  @override
  String get aiHubBackupEnabled => '启用自动备份';

  @override
  String get aiHubBackupScope => '备份助手资料、SOUL 和记忆。聊天记录不纳入备份。';

  @override
  String get aiHubBackupInterval => '备份间隔（天）';

  @override
  String get aiHubBackupIntervalHint => '请输入大于 0 的整数';

  @override
  String get aiHubBackupLoadError => '暂时无法读取备份';

  @override
  String get aiHubBackupSettingsSaved => '已保存备份设置';

  @override
  String get aiHubBackupList => '可用备份';

  @override
  String get aiHubBackupEmpty => '暂无备份';

  @override
  String aiHubBackupSummary(int personas, int memories) {
    return '$personas 位助手 · $memories 条记忆';
  }

  @override
  String get aiHubBackupRestoreTitle => '恢复备份';

  @override
  String get aiHubBackupRestoreEntire => '恢复整份备份';

  @override
  String get aiHubBackupConfirmEntire =>
      '将助手和记忆恢复到备份时的状态。备份后新增的助手和记忆将从当前列表移除，聊天记录仍会保留。';

  @override
  String aiHubBackupConfirm(int personas, int memories) {
    return '将恢复选中的 $personas 位助手和 $memories 条记忆，并覆盖对应条目的现有内容。';
  }

  @override
  String get aiHubBackupRestored => '已恢复选中的备份内容';

  @override
  String get aiHubBackupRestorePermissions =>
      '恢复时保留现行授权。若要重新授权备份中的助手，请在对应记忆下勾选。';

  @override
  String get aiHubBackupSelectAll => '选中整份备份';

  @override
  String aiHubBackupMemoryOwner(String name) {
    return '归属「$name」';
  }

  @override
  String get aiHubBackupMemoryMissingOwner => '请先选中此记忆所属的助手';

  @override
  String aiHubBackupOldShare(String name) {
    return '授权「$name」查看此记忆';
  }

  @override
  String get aiHubBackupCurrentShare => '当前已授权，恢复时保留';

  @override
  String get aiHubBackupOldShareHint => '来自备份的旧授权';

  @override
  String get aiHubBackupMissingRecipient => '此助手不存在或未选中恢复';

  @override
  String get aiButlerNextCourseTitle => '下一节课';

  @override
  String get aiButlerTodayCoursesTitle => '今日课表';

  @override
  String aiButlerTimetableSubtitle(String date, int week) {
    return '$date · 第 $week 周';
  }

  @override
  String get aiButlerNextBadge => '下一节';

  @override
  String get aiButlerNoCourses => '这一天没有课程安排';

  @override
  String get aiButlerNoNextCourse => '接下来没有已排的课程';

  @override
  String get aiButlerCachedPill => '缓存';

  @override
  String aiButlerPeriods(String periods) {
    return '第 $periods 节';
  }

  @override
  String aiButlerCourseSemantics(String name, String time, String location) {
    return '$name，$time，$location，查看课程详情';
  }

  @override
  String get aiButlerHomeworkTitle => '作业截止';

  @override
  String aiButlerHomeworkSummary(int total) {
    return '共 $total 项';
  }

  @override
  String aiButlerHomeworkSoonSummary(int count) {
    return '$count 项 48 小时内截止';
  }

  @override
  String get aiButlerHomeworkDueSoon => '48 小时内';

  @override
  String get aiButlerHomeworkExpired => '已截止';

  @override
  String get aiButlerHomeworkSubmitted => '已提交';

  @override
  String get aiButlerHomeworkNoDeadline => '截止时间未知';

  @override
  String get aiButlerHomeworkSubmit => '去提交';

  @override
  String get aiButlerHomeworkEmpty => '没有待完成的作业';

  @override
  String get aiButlerHomeworkUnavailable => '未找到这项作业的平台会话，已为你打开作业页';

  @override
  String aiButlerTruncated(int count) {
    return '仅显示前 $count 项';
  }

  @override
  String get aiButlerGradesTitle => '成绩与绩点';

  @override
  String get aiButlerAllSemesters => '全部学期';

  @override
  String get aiButlerSemesterPicker => '切换学期';

  @override
  String get aiButlerGpaLabel => '平均绩点';

  @override
  String get aiButlerGpaTrend => '绩点趋势';

  @override
  String aiButlerGradeCount(int count) {
    return '$count 门课程';
  }

  @override
  String aiButlerShowAllGrades(int count) {
    return '展开全部 $count 门';
  }

  @override
  String get aiButlerToolsUnavailable =>
      '当前模型未启用工具调用，AI 助手会直接文字回答，课表、作业和成绩卡片暂不可用';

  @override
  String get aiFileTooMany => '每条消息最多添加 5 个文件';

  @override
  String get aiFileTooLarge => '单个文件不能超过 20 MB';

  @override
  String get aiFileLegacy => '请另存为新格式（DOCX、XLSX 或 PPTX）';

  @override
  String get aiFileUnsupported => '暂不支持这种文件格式';

  @override
  String get aiFileEmpty => '文件没有可读取的文字';

  @override
  String get aiFileScanRequiresVision => '这个 PDF 没有可提取的文字，请切换到支持识图的模型';

  @override
  String get aiFileReadFailed => '无法读取文件';

  @override
  String aiFileError(String name, String reason) {
    return '$name：$reason';
  }

  @override
  String aiFileSheets(int count) {
    return '$count 个工作表';
  }

  @override
  String aiFilePages(int count) {
    return '$count 页';
  }

  @override
  String aiFileTruncated(int count) {
    return '已截去 $count 个字符';
  }

  @override
  String aiFileRendered(int count) {
    return '发送前 $count 页图片';
  }

  @override
  String get aiFileRemove => '移除文件';

  @override
  String get scheduleAiImportTitle => 'AI 导入日程';

  @override
  String get scheduleAiImportHint => '说出要安排的事项，也可以输入或粘贴文字。';

  @override
  String get scheduleAiImportUseExample => '点按填入例句';

  @override
  String get scheduleAiImportExample => '明天下午三点交实验报告，周五复习高数。';

  @override
  String get scheduleAiImportSettings => '去 AI 设置';

  @override
  String get scheduleAiImportSaveFailed => '日程没保存上，再试一次。';

  @override
  String get scheduleAiImportNoDate => '缺少日期';

  @override
  String get scheduleAiImportNoTime => '缺少时间';

  @override
  String get scheduleAiImportConflict => '与其他日程时间冲突';

  @override
  String scheduleAiImportSelect(String title) {
    return '选择$title';
  }

  @override
  String get settingsEntryAi => 'AI';

  @override
  String get aiSettingsIntroTitle => '连接模型服务';

  @override
  String get aiSettingsIntroBody => '先选服务商、填密钥、挑个模型，再试试它能不能用。';

  @override
  String get aiSettingsAdd => '添加 AI 供应商';

  @override
  String get aiSettingsShare => '共用模型';

  @override
  String get aiSettingsShareHint => '日程助手使用 AI 助手当前选择的模型。';

  @override
  String get aiSettingsButler => 'AI 助手';

  @override
  String get aiSettingsSchedule => '日程助手';

  @override
  String get aiSettingsChooseModel => '请选择模型';

  @override
  String get aiSettingsProviderList => '服务商';

  @override
  String get aiSettingsLoadFailed => '加载 AI 配置失败';

  @override
  String get aiSettingsRetry => '重试';

  @override
  String get aiSettingsNoModels => '先去 AI 设置里，把服务商和模型加上。';

  @override
  String get aiSettingsScheduleShared => '当前共用 AI 助手的模型。关闭「共用模型」后可单独选择。';

  @override
  String get aiHarnessRequireApprovalHint => '每项受控操作执行前都请你确认。';

  @override
  String get aiHarnessAutoReviewHint => '自动审查受控操作，遇到高风险操作或无法判断时请你确认。';

  @override
  String get aiHarnessFullAccessHint => '直接执行受控操作，包括删除日程和修改课程提醒。';

  @override
  String get aiHarnessFullAccessWarning =>
      '开启后，AI 可直接创建、修改或删除日程，也可直接修改应用设置与课程提醒。请确认是否开启。';

  @override
  String get aiHarnessFullAccessConfirm => '仍要开启';

  @override
  String get aiSettingsGetKey => '去哪里申请 API Key';

  @override
  String get aiSettingsOpenKeyFailed => '无法打开服务商网站';

  @override
  String get aiSettingsPresetTitle => '选择服务商';

  @override
  String get aiSettingsKeyStep => '填写 API Key';

  @override
  String get aiSettingsModelStep => '选择模型并测试连通';

  @override
  String get aiSettingsTestRequired => '请先测试所选模型的连通性';

  @override
  String get aiSettingsPresetCustom => '自定义供应商';

  @override
  String get aiSettingsPresetCustomHint => '自定义名称、Base URL 与协议类型';

  @override
  String get aiSettingsPresetMiMo => '小米 MiMo 大模型开放平台';

  @override
  String get aiSettingsPresetDeepSeek => 'DeepSeek 开放平台';

  @override
  String get aiSettingsPresetKimi => '月之暗面 Kimi 开放平台';

  @override
  String get aiSettingsPresetVolc => '火山方舟（支持 Chat Completions 与 Responses）';

  @override
  String get aiSettingsPresetGlm => '智谱开放平台 BigModel';

  @override
  String get aiSettingsPresetVolcName => '火山引擎';

  @override
  String get aiSettingsPresetGlmName => '智谱 GLM';

  @override
  String get aiSettingsPresetTeleAiName => '电信星辰';

  @override
  String get aiSettingsPresetTeleAi => '天翼 AI 开放平台 · 星辰 MaaS';

  @override
  String aiSettingsSwitched(String value1) {
    return '已切换模型：$value1';
  }

  @override
  String get aiSettingsMissingKey => '该供应商尚未保存 API Key，请先编辑供应商凭据';

  @override
  String aiSettingsTestOk(String value1, int value2) {
    return '$value1 测试通过 · $value2 ms';
  }

  @override
  String aiSettingsTestFailed(String value1, String value2) {
    return '$value1 测试失败：$value2';
  }

  @override
  String aiSettingsRemovedModel(String value1) {
    return '已删除模型：$value1';
  }

  @override
  String aiSettingsAddedModel(String value1) {
    return '已添加模型：$value1';
  }

  @override
  String aiSettingsUpdatedModel(String value1) {
    return '已更新模型参数：$value1';
  }

  @override
  String get aiSettingsDeleteProvider => '删除供应商';

  @override
  String get aiSettingsDeleteProviderFailed => '删除 AI 供应商失败';

  @override
  String get aiSettingsCancel => '取消';

  @override
  String get aiSettingsDelete => '删除';

  @override
  String aiSettingsConfirmDeleteProvider(String value1) {
    return '确认删除「$value1」及其在本机保存的 API Key 与模型列表吗？';
  }

  @override
  String aiSettingsRemovedProvider(String value1) {
    return '已删除供应商：$value1';
  }

  @override
  String aiSettingsProviderInfo(String value1, int value2) {
    return '$value1 · $value2 个模型';
  }

  @override
  String get aiSettingsAddCustomModel => '自定义添加模型';

  @override
  String get aiSettingsEditProvider => '配置供应商';

  @override
  String get aiSettingsEmptyProvider => '该供应商暂无启用模型';

  @override
  String get aiSettingsAddModel => '添加模型';

  @override
  String get aiSettingsKeyStorage => '密钥会加密存在这台手机上，AI 助手和日程助手可以共用。';

  @override
  String get aiSettingsCurrentModel => '当前使用模型';

  @override
  String get aiSettingsSpeed => '测速';

  @override
  String get aiSettingsTestSpeed => '测速测试';

  @override
  String get aiSettingsEditParameters => '编辑参数';

  @override
  String get aiSettingsVision => '识图';

  @override
  String aiSettingsReasoning(String value1) {
    return '思考: $value1';
  }

  @override
  String aiSettingsContextSize(String value1, String value2) {
    return '输入 $value1 · 输出 $value2';
  }

  @override
  String get aiSettingsFailedBadge => '✗ 测试失败';

  @override
  String get aiSettingsNeedProviderName => '请填写供应商名称';

  @override
  String get aiSettingsNeedProviderId => '服务商 ID 还没填';

  @override
  String get aiSettingsDuplicateProviderId => '该服务商 ID 已存在，请更换 ID 或编辑现有配置';

  @override
  String get aiSettingsProviderChanged => '该服务商配置已变更，请重新打开编辑';

  @override
  String get aiSettingsNeedKey => '请填写 API Key';

  @override
  String get aiSettingsEmptyFetch => '接口未返回模型列表，可手动自定义添加模型或使用推荐模型';

  @override
  String get aiSettingsNetworkFailure => '获取模型列表失败：网络连接异常';

  @override
  String get aiSettingsFetchFailed => '模型列表没拿到。先检查地址和 API Key。';

  @override
  String get aiSettingsNeedModels => '请至少勾选或自定义添加一个模型';

  @override
  String aiSettingsProviderSaved(String value1, int value2) {
    return '已保存 $value1（$value2 个模型）';
  }

  @override
  String get aiSettingsSaveFailed => '保存 AI 供应商配置失败';

  @override
  String get aiSettingsKeyBadge => '步骤 1 / 2 · 填入接口协议、地址与 API Key';

  @override
  String get aiSettingsProtocolHint =>
      '默认使用 OpenAI Chat Completions 协议（兼容绝大多数服务商）；如服务商支持 OpenAI Responses 接口（支持原生推理与工具链），可按需切换。';

  @override
  String get aiSettingsProviderName => '供应商名称';

  @override
  String get aiSettingsProviderNameExample => '例如：DeepSeek';

  @override
  String get aiSettingsProviderIdExample => '例如：deepseek';

  @override
  String get aiSettingsBaseUrl => '服务器地址';

  @override
  String get aiSettingsExistingKey => 'API Key（留空保留已保存密钥）';

  @override
  String get aiSettingsExistingKeyHint => '已保存，输入新值可覆盖';

  @override
  String get aiSettingsShowKey => '显示密钥';

  @override
  String get aiSettingsHideKey => '隐藏密钥';

  @override
  String get aiSettingsNext => '下一步';

  @override
  String aiSettingsModelBadge(String value1) {
    return '步骤 2 / 2 · 自动获取并配置模型（$value1）';
  }

  @override
  String get aiSettingsFetching => '正在从接口获取模型列表…';

  @override
  String get aiSettingsRefetch => '重新获取';

  @override
  String get aiSettingsAddManually => '手动自定义添加模型';

  @override
  String get aiSettingsSearchModel => '搜索模型 ID 或称呼';

  @override
  String get aiSettingsCustomModel => '+ 自定义模型';

  @override
  String aiSettingsSelectedCount(int value1, int value2) {
    return '已选择 $value1 / $value2 个模型';
  }

  @override
  String get aiSettingsRefresh => '刷新列表';

  @override
  String get aiSettingsEmptyModels => '暂未获取到模型，请点击下方手动添加';

  @override
  String get aiSettingsNoMatch => '没有匹配的模型';

  @override
  String get aiSettingsNeedSelection => '请至少选择一个模型';

  @override
  String aiSettingsFinish(int value1) {
    return '完成设置（已选 $value1 个）';
  }

  @override
  String get aiSettingsBackToKey => '返回修改 URL / API Key';

  @override
  String get aiSettingsTestAction => '测试/测速';

  @override
  String get aiSettingsTuneParameters => '调整参数';

  @override
  String get aiSettingsMissingModelId => '模型 ID 不能为空';

  @override
  String get aiSettingsDuplicateModelId => '该供应商已存在此模型 ID';

  @override
  String get aiSettingsBadInputContext => '输入上下文大小必须为正整数';

  @override
  String get aiSettingsBadOutputContext => '输出上下文大小必须为正整数';

  @override
  String get aiSettingsTuneModel => '调整模型参数';

  @override
  String get aiSettingsCustomModelTitle => '自定义模型';

  @override
  String get aiSettingsModelName => '模型称呼';

  @override
  String get aiSettingsModelNameHint => '展示用名称，留空默认使用模型 ID';

  @override
  String get aiSettingsModelId => '模型 ID';

  @override
  String get aiSettingsModelIdHint => '例如：deepseek-chat / ep-xxxx';

  @override
  String get aiSettingsModelEndpoint => '模型端点（可选）';

  @override
  String get aiSettingsEndpointHint => '留空默认跟随供应商 Base URL';

  @override
  String get aiSettingsInputContext => '输入上下文大小（Tokens）';

  @override
  String get aiSettingsOutputContext => '输出上下文大小（Tokens）';

  @override
  String get aiSettingsReasoningEffort => '思考强度';

  @override
  String get aiSettingsReasoningNone => '不支持';

  @override
  String get aiSettingsReasoningLow => '低';

  @override
  String get aiSettingsReasoningMedium => '中';

  @override
  String get aiSettingsReasoningHigh => '高';

  @override
  String get aiSettingsVisionTitle => '支持识图（Vision）';

  @override
  String get aiSettingsVisionHint => '开启后可用于后续课表截图、通知海报等图片识别场景';

  @override
  String get aiSettingsVisionLabel => '支持识图';

  @override
  String get aiSettingsDisableThinkingTitle => '关闭思考';

  @override
  String get aiSettingsDisableThinkingHint =>
      '按供应商扩展字段 chat_template_kwargs 发送 enable_thinking=false，以服务端实际行为为准';

  @override
  String get aiSettingsDisableThinkingLabel => '关闭思考';

  @override
  String get aiSettingsSaveParameters => '保存参数';

  @override
  String get aiSettingsDeleteModel => '删除此模型';

  @override
  String get aiScheduleExtractFailed => '课表没提取出来，再试一次。';

  @override
  String get scheduleSaveFailedWithReload => '日程没保存上，已重新加载。';

  @override
  String get profileLayoutSaveFailed => '布局切换没保存上，再试一次。';

  @override
  String get aiModelOptionSaveFailed => '这个设置没保存上，再试一次。';

  @override
  String get pluginCopyFailed => '没复制上，再试一次。';

  @override
  String get accountDisableAutologinFailed => '教务自动登录还没关掉。再试一次。';

  @override
  String get librarySeatNicknameCopyFailed => '昵称没复制上，再试一次。';

  @override
  String get timetableRestoreFailed => '课表没恢复好。再试一次。';

  @override
  String get gradesRestoreFailed => '成绩没恢复好。再试一次。';

  @override
  String get noticeRestoreFailed => '通知没恢复好。再试一次。';

  @override
  String get scheduleRestoreFailed => '日程没恢复好。再试一次。';

  @override
  String get borrowRestoreFailed => '借用记录没恢复好。再试一次。';

  @override
  String get classroomRestoreFailed => '教室数据没恢复好。再试一次。';

  @override
  String get executionPlanRestoreFailed => '执行计划没恢复好。再试一次。';

  @override
  String get libraryDatabaseBuiltinAccountToast => '这个数据库已内置学校机构账号，会在应用内打开。';

  @override
  String homeworkQuiz(String title) {
    return '测验 · $title';
  }

  @override
  String homeworkExperiment(String title) {
    return '实验 · $title';
  }

  @override
  String homeworkDiscussion(String title) {
    return '讨论 · $title';
  }

  @override
  String get settingsSyncIntervalManual => '仅手动更新';

  @override
  String get profileNicknameUpdated => '昵称已更新';

  @override
  String get profileNicknameSaveFailed => '昵称没保存上，再试一次。';

  @override
  String get profileAvatarEditTitle => '编辑头像';

  @override
  String get profileAvatarResetAction => '恢复默认';

  @override
  String get profileAvatarPickAction => '从相册选择';

  @override
  String get profileAvatarEditBody => '选一张本地图片做湖应通头像，也可以恢复默认图标。';

  @override
  String get profileAvatarResetDone => '已恢复默认头像';

  @override
  String get profileAvatarResetFailed => '头像还没恢复默认，再试一次。';

  @override
  String get profileAvatarPickUnsupported => '当前平台还不能从相册选头像';

  @override
  String get profileAvatarUpdated => '头像已更新';

  @override
  String get profileAvatarSaveFailed => '头像没保存上，再试一次。';

  @override
  String get profileNicknameEditTitle => '修改昵称';

  @override
  String get profileNicknameHint => '输入昵称';

  @override
  String get profilePluginAutoReloginOn => '会自动重新登录';

  @override
  String get profilePluginAutoReloginOff => '不会自动重新登录';

  @override
  String get accountStatusLoggedIn => '已登录';

  @override
  String profilePluginAccountSectionTemplate(String name) {
    return '$name账号信息';
  }

  @override
  String get accountStatusLoggedOut => '未登录';

  @override
  String get accountActionGoLogin => '去登录';

  @override
  String get profileFieldName => '姓名';

  @override
  String get accountPluginFieldAccount => '账号';

  @override
  String get accountAutoLoginTitle => '自动登录';

  @override
  String get accountEnabled => '已开启';

  @override
  String get accountDisabled => '未开启';

  @override
  String get profilePluginSyncedCoursesTitle => '已同步课程';

  @override
  String profilePluginSyncedCoursesCountTemplate(int count) {
    return '$count 门课程';
  }

  @override
  String get profileLocalSectionTitle => '湖应通个人资料';

  @override
  String get profileAvatarTitle => '头像';

  @override
  String get profileAvatarCustomSet => '用了自定义头像';

  @override
  String get profileAvatarEmpty => '还没设置头像';

  @override
  String get profileNicknameTitle => '昵称';

  @override
  String get profileSchoolLoading => '正在读取教务资料…';

  @override
  String get profileFieldSchool => '学校';

  @override
  String get libraryAboutImageZoomHint => '资料图可以放大全屏看。';

  @override
  String librarySeatCopiedOpeningWeChatTemplate(String nickname) {
    return '已复制「$nickname」，正在打开微信';
  }

  @override
  String get librarySeatOpeningWeChat => '正在打开微信';

  @override
  String get homeworkWebReload => '重新加载';

  @override
  String get accountSchoolAutoLoginDisabled => '已关闭教务自动登录';

  @override
  String get accountSchoolSavePasswordTitle => '保存教务密码';

  @override
  String accountSchoolSavePasswordBodyTemplate(String account) {
    return '输入学号 $account 现在的教务密码，保存后用于自动登录。它只会加密保存在这台设备上，不会修改教务系统密码。';
  }

  @override
  String get accountSchoolPasswordSaved => '教务密码已保存，自动登录已开启';

  @override
  String get accountSchoolLogoutTitle => '退出教务账号？';

  @override
  String get accountSchoolLogoutDone => '已退出教务账号';

  @override
  String accountPluginSavePasswordTitleTemplate(String name) {
    return '保存$name密码';
  }

  @override
  String accountPluginSavePasswordBodyTemplate(String name) {
    return '把$name账号和密码保存在这台设备上，用于自动登录。密码会加密保存。';
  }

  @override
  String accountPluginPasswordSavedAutoTemplate(String name) {
    return '$name密码已更新，自动登录已开启';
  }

  @override
  String accountPluginPasswordSavedTemplate(String name) {
    return '$name密码已更新';
  }

  @override
  String accountPluginAutoLoginDisabledTemplate(String name) {
    return '已关闭$name自动登录';
  }

  @override
  String accountPluginLogoutTitleTemplate(String name) {
    return '退出$name账号？';
  }

  @override
  String accountPluginLogoutBodyTemplate(String name) {
    return '退出后会清除这台设备上保存的$name登录状态和密码，不影响其他平台账号。';
  }

  @override
  String accountPluginLogoutDoneTemplate(String name) {
    return '已退出$name账号';
  }

  @override
  String accountPluginSectionTemplate(String name) {
    return '$name账号';
  }

  @override
  String get accountActionRelogin => '重新登录';

  @override
  String get accountPluginAutoReloginDesc => '会话过期后会自动登录';

  @override
  String get accountPluginCredentialsSavedDesc => '登录信息已加密保存在这台设备上';

  @override
  String accountPluginAutoLoginSemanticsTemplate(String name) {
    return '$name自动登录';
  }

  @override
  String get accountChangeSavedPasswordAction => '修改已保存的密码';

  @override
  String get accountSavePasswordAction => '保存密码';

  @override
  String accountPluginLogoutActionTemplate(String name) {
    return '退出$name账号';
  }

  @override
  String get accountManagementTitle => '账号管理';

  @override
  String get accountLocalProfileSectionTitle => '湖应通用户信息';

  @override
  String get accountSchoolAutoLoginSemantics => '教务自动登录';

  @override
  String get accountSchoolLogoutAction => '退出教务账号';

  @override
  String get accountSchoolPasswordHint => '输入教务密码';

  @override
  String homeworkCredentialSaveFallbackBodyTemplate(String name) {
    return '把$name账号和密码加密保存在这台设备上；会话过期后可以自动重新登录。';
  }

  @override
  String get libraryAutofillInlineLabel => '自动填充：';

  @override
  String get libraryAutofillInlineBody => '保存后，下次打开图书馆会自动填好账密。';

  @override
  String get libraryDefaultPasswordInlineLabel => '默认密码：';

  @override
  String get libraryDefaultPasswordInlineBody =>
      '没改过时，账号是学号，默认密码是 @Hatu+学号（比如 @Hatu20240001）。';

  @override
  String classroomQuickPeriodCompactTemplate(String mode, int start, int end) {
    return '$mode $start–$end 节';
  }

  @override
  String classroomSeatCompactTemplate(String seats) {
    return '$seats 座';
  }

  @override
  String get classroomSourceRealtimeShort => '实时';

  @override
  String get classroomFilterBadge => '筛选';

  @override
  String classroomFilterBadgeActiveTemplate(int count) {
    return '筛选 · $count';
  }

  @override
  String get settingsEntryAccount => '账号管理';

  @override
  String get colorPaletteDefaultThemeColor => '默认主题色';

  @override
  String get colorPaletteEditAction => '编辑';

  @override
  String get colorPaletteDeleteAction => '删除';

  @override
  String get colorPaletteAddCustomTooltip => '添加自定义颜色';

  @override
  String get colorPaletteCustomTitle => '自定义颜色';

  @override
  String get colorPaletteConfirmTooltip => '确认';

  @override
  String get colorPaletteModeGrid => '网格';

  @override
  String get colorPaletteModeSpectrum => '光谱';

  @override
  String get colorPaletteModeSliders => '滑块';

  @override
  String get colorPaletteHue => '色相';

  @override
  String get colorPaletteSaturation => '饱和度';

  @override
  String get colorPaletteValue => '明度';

  @override
  String get colorPaletteHexHint => '颜色代码';

  @override
  String get appearanceDeleteColorTitle => '删除这个颜色？';

  @override
  String get appearanceDeleteColorAction => '删除';

  @override
  String get appearanceResetColorsTitle => '重置主题色？';

  @override
  String get appearanceResetColorsBody => '主题色、自定义色块和配色风格都会恢复默认。';

  @override
  String get settingsAppearancePureBlackStandard => '标准';

  @override
  String get settingsAppearancePureBlackOn => '纯黑';

  @override
  String get settingsAppearanceNavBarSection => '底栏';

  @override
  String get settingsAppearanceNavBarFloating => '悬浮';

  @override
  String get settingsAppearanceNavBarDocked => '固定';

  @override
  String get settingsAppearanceSidebarSection => '侧边栏';

  @override
  String get settingsAppearanceSidebarBlur => '背景模糊';

  @override
  String get settingsAppearanceSidebarBlurSemantics => '侧边栏背景模糊';

  @override
  String get settingsAppearanceSidebarBlurFooter => '打开后，侧边栏会微微透出后面的页面。';

  @override
  String get settingsAppearanceTimetableAnimationSection => '课表切周动画';

  @override
  String get settingsAppearanceTimetableGrid => '周网格';

  @override
  String get settingsAppearanceTimetableGridPickerTitle => '周网格动画';

  @override
  String get settingsAppearanceTimetableTimeline => '周时间线';

  @override
  String get settingsAppearanceTimetableTimelinePickerTitle => '周时间线动画';

  @override
  String get settingsAppearanceTimetableDay => '日视图';

  @override
  String get settingsAppearanceTimetableDayPickerTitle => '日视图动画';

  @override
  String get settingsAppearanceFontSection => '字体';

  @override
  String get settingsAppearanceFontRow => '选择字体';

  @override
  String get settingsAppearanceFontSystemDefault => '跟随系统默认';

  @override
  String get settingsAppearanceFontSystemDefaultDone => '已换回系统默认字体';

  @override
  String get settingsAppearanceFontPickerTitle => '选择字体';

  @override
  String get settingsAppearanceFontSearchHint => '搜索已安装字体';

  @override
  String get settingsAppearanceFontSystemDefaultSubtitle => '使用系统自带字体';

  @override
  String get settingsAppearanceFontEmptyTitle => '没找到其他系统字体';

  @override
  String get settingsAppearanceFontEmptyBody => '这台设备没有列出可选择的字体，可以继续用系统默认。';

  @override
  String get settingsAppearanceFontInstalledHeader => '已安装字体';

  @override
  String get appearanceResetColorsTooltip => '重置主题色';

  @override
  String get appearanceGridAnimSharedAxisName => '平滑滑动';

  @override
  String get appearanceGridAnimColumnDominoName => '列多米诺波浪';

  @override
  String get appearanceGridAnimColumnDominoDesc => '周一到周日一列接一列入场';

  @override
  String get appearanceGridAnimSpringDepthName => '立体翻页';

  @override
  String get appearanceGridAnimSpringDepthDesc => '翻页时带一点纵深和回弹';

  @override
  String get appearanceGridAnimMagneticFlipName => '卡片翻转';

  @override
  String get appearanceGridAnimMagneticFlipDesc => '新旧课表像卡片一样翻转衔接';

  @override
  String get appearanceGridAnimElasticParallaxName => '分层滑动';

  @override
  String get appearanceGridAnimElasticParallaxDesc => '课程卡片和背景前后错开滑动';

  @override
  String get appearanceTimelineAnimAxisGrowthName => '沿时间线展开';

  @override
  String get appearanceTimelineAnimAxisGrowthDesc => '时间线上的课程依次展开';

  @override
  String get appearanceTimelineAnimStaggerSlideName => '依次滑入';

  @override
  String get appearanceTimelineAnimStaggerSlideDesc => '课程卡片一张接一张滑进来';

  @override
  String get appearanceTimelineAnimBlindFoldName => '百叶翻折';

  @override
  String get appearanceTimelineAnimBlindFoldDesc => '卡片像百叶窗一样翻折过去';

  @override
  String get appearanceTimelineAnimLiquidRevealName => '柔和显现';

  @override
  String get appearanceTimelineAnimLiquidRevealDesc => '卡片轻轻放大，柔和显现出来';

  @override
  String get appearanceDayAnimDirectionalPageName => '按方向滑动';

  @override
  String get appearanceDayAnimDirectionalPageDesc => '跟着日期前后方向平滑滑动';

  @override
  String get appearanceDayAnimLiquidPillName => '胶囊联动';

  @override
  String get appearanceDayAnimLiquidPillDesc => '顶部日期和课程列表一起过渡';

  @override
  String get appearanceDayAnimTimelineRelayName => '按时间接力';

  @override
  String get appearanceDayAnimTimelineRelayDesc => '课程卡片按时间先后接力入场';

  @override
  String get appearanceDayAnimTearCalendarName => '撕日历翻页';

  @override
  String get appearanceDayAnimTearCalendarDesc => '像撕日历一样翻到下一天';

  @override
  String get appearanceDayAnimContainerTransformName => '卡片展开';

  @override
  String get appearanceDayAnimContainerTransformDesc => '焦点卡片平滑展开成日程详情';

  @override
  String get settingsAppearanceTextScaleCustom => '自定义';

  @override
  String get settingsAppearanceTextScaleSample => '湖应通课程表与校园生活';

  @override
  String appearanceDeleteColorBodyTemplate(String color) {
    return '会把 $color 从主题色列表里删掉。';
  }

  @override
  String settingsAppearanceFontLoadFailedTemplate(String family) {
    return '字体 $family 加载不了，换一种试试。';
  }

  @override
  String settingsAppearanceFontChangedTemplate(String family) {
    return '字体已换成 $family';
  }

  @override
  String settingsAppearanceFontSearchEmptyTemplate(String query) {
    return '没有匹配「$query」的字体';
  }

  @override
  String settingsAppearanceFontCountTemplate(int count) {
    return '$count 款';
  }

  @override
  String get aiCampusBriefingPrompt => '先看看我今天的课表、待办、作业和未读通知，整理成一份今日简报。';

  @override
  String get aiChatNewSessionTitle => '新对话';

  @override
  String get aiChatOpenAiSettingsTitle => '去设置 AI 接口';

  @override
  String get aiChatOpenAiSettingsSubtitle => '选择服务商，填 API Key，并启用一个默认模型';

  @override
  String get aiChatMissingConfigurationError => '还没配置可用的 AI 模型和 API Key，先去设置接口';

  @override
  String get aiCampusBriefingTitle => '今日校园简报';

  @override
  String get aiChatNetworkError => '网络请求失败，稍后重试';

  @override
  String aiChatGenerateReplyFailed(String error) {
    return '没能生成回复：$error';
  }

  @override
  String get aiPersonaDefaultName => '通用助手';

  @override
  String get aiPersonaDefaultTagline => '校园事务和日常问答';

  @override
  String get aiPersonaDefaultGreeting => '你好，有什么可以帮你？';

  @override
  String get aiErrorInvalidEndpoint => '接口地址必须是能打开的 HTTP 或 HTTPS 链接';

  @override
  String get aiErrorEndpointOriginMismatch => '模型端点必须与供应商地址使用相同的协议、主机和端口';

  @override
  String get aiErrorEmptyModelId => '模型 ID 不能为空';

  @override
  String get aiErrorMissingApiKey => '先填写 API Key';

  @override
  String aiErrorRejectedApiKeyDetail(String detail) {
    return 'API Key 无效或没有权限：$detail';
  }

  @override
  String aiErrorRejectedApiKeyStatus(int statusCode) {
    return 'API Key 无效或没有权限（HTTP $statusCode）';
  }

  @override
  String aiErrorQuotaDetail(String detail) {
    return '请求太频繁或额度不足：$detail';
  }

  @override
  String get aiErrorQuotaStatus => '请求太频繁或额度不足（HTTP 429）';

  @override
  String aiErrorServerDetail(String detail) {
    return '服务商接口异常：$detail';
  }

  @override
  String aiErrorServerStatus(int statusCode) {
    return '服务商暂时不可用（HTTP $statusCode）';
  }

  @override
  String aiErrorHttpDetail(int statusCode, String detail) {
    return '请求失败（HTTP $statusCode）：$detail';
  }

  @override
  String aiErrorHttpStatus(int statusCode) {
    return '请求失败（HTTP $statusCode）';
  }

  @override
  String get aiErrorDns => '找不到这个接口域名，检查网络和地址拼写';

  @override
  String get aiErrorTimeout => '请求超时，检查网络或稍后再试';

  @override
  String get aiErrorNetwork => '网络连接失败，稍后重试';

  @override
  String get aiErrorInvalidResponse => '接口返回的内容格式不对';

  @override
  String get aiErrorModelsMissingData => '模型列表接口没有返回 data 数组';

  @override
  String get aiTestConnectionSuccess => '连接测试通过';

  @override
  String aiTestConnectionSuccessPreview(String preview) {
    return '连接测试通过（$preview）';
  }

  @override
  String get aiTestNetworkFailed => '网络连接失败';

  @override
  String get aiTestFailed => '测试失败';

  @override
  String get aiErrorEmptyModelText => '模型没有返回有效文本';

  @override
  String get aiErrorMissingResponseStream => '模型没有返回响应流';

  @override
  String get aiErrorIncompleteResponse => '模型响应未完整结束，请重试';

  @override
  String get aiErrorInvalidJsonObject => '接口没有返回有效的 JSON 对象';

  @override
  String get aiErrorMissingChoices => '模型没有返回 choices 数据';

  @override
  String get aiErrorInvalidChoices => '模型返回的 choices 格式不对';

  @override
  String get aiPluginOpenCenterTitle => '去插件中心';

  @override
  String get aiPluginOpenCenterSubtitle => '安装、启停或配置校园插件';

  @override
  String aiPluginNodeUnavailableSubtitle(String targetId) {
    return '节点「$targetId」没安装，或已在插件设置里关闭';
  }

  @override
  String aiPluginExtensionUnavailableSubtitle(String targetId) {
    return '扩展动作「$targetId」没安装，或已在插件设置里关闭';
  }

  @override
  String aiTodayPulseSinglePeriod(int period) {
    return '第$period节';
  }

  @override
  String aiTodayPulsePeriodRange(int first, int last) {
    return '第$first–$last节';
  }

  @override
  String get profileDefaultSchoolName => '湖南应用技术学院';

  @override
  String homeworkAccountPasswordWrong(String platformName) {
    return '$platformName账号或密码不对，检查后重试';
  }

  @override
  String get homeworkCredentialSaveFailed => '凭据没保存成功，检查设备安全存储后重试';

  @override
  String homeworkAccountVerifyUnavailable(String platformName) {
    return '暂时没法验证$platformName账号，检查网络后重试';
  }

  @override
  String get homeworkDefaultAccountHint => '账号 / 手机号';

  @override
  String homeworkCourseCountLabel(int courseCount) {
    return '$courseCount 门课程';
  }

  @override
  String get homeworkChaoxingName => '学习通';

  @override
  String get homeworkChaoxingLoginTitle => '登录学习通';

  @override
  String get homeworkChaoxingLoginHint => '扫码或输入账号密码登录，成功后自动返回。';

  @override
  String get homeworkChaoxingAccountHint => '手机号 / 学号';

  @override
  String get homeworkChaoxingPasswordGuide => '保存学习通账号密码到本机安全存储后，可以管理自动登录凭据。';

  @override
  String get homeworkItyxbName => '传智';

  @override
  String get homeworkItyxbLoginTitle => '登录传智';

  @override
  String get homeworkItyxbAccountHint => '传智账号';

  @override
  String get homeworkItyxbPasswordGuide => '验证并保存传智账号密码后，会话过期会自动重新登录。';

  @override
  String get homeworkItyxbVerifyUnavailable => '暂时没法验证传智账号，检查网络后重试。';

  @override
  String get homeworkItyxbCredentialSaveFailed => '传智账号已验证，但设备安全存储不可用，凭据没保存。';

  @override
  String get profileDefaultNickname => '湖应通用户';

  @override
  String get aiControlRefreshTimetableInitializing => '应用还在初始化或切换账号，暂时不能刷新课表';

  @override
  String get aiControlRefreshTimetableNeedLogin => '还没登录教务系统，不能刷新课表';

  @override
  String get aiControlRefreshTimetableStarted => '已开始刷新课表';

  @override
  String get aiControlNoHomeworkPlugin => '还没启用作业平台插件';

  @override
  String get aiControlHomeworkNeedLogin => '已启用的作业平台都没登录，先去作业页登录';

  @override
  String aiControlRefreshHomeworkStarted(int count) {
    return '已开始刷新 $count 个作业平台';
  }

  @override
  String aiControlInvalidThemeMode(String value) {
    return '不支持这个主题模式：$value（可选 light / dark / system）';
  }

  @override
  String get aiThemeModeLightLabel => '浅色模式';

  @override
  String get aiThemeModeDarkLabel => '深色模式';

  @override
  String get aiThemeModeSystemLabel => '跟随系统';

  @override
  String aiControlThemeModeChanged(String label) {
    return '已把应用主题切换为$label';
  }

  @override
  String aiControlInvalidBoolean(String value) {
    return '这个开关参数不对：$value（应为 true 或 false）';
  }

  @override
  String get aiControlPureBlackEnabled => '已开启纯黑深色背景（OLED）';

  @override
  String get aiControlPureBlackDisabled => '已关闭纯黑深色背景';

  @override
  String aiControlInvalidTimetableView(String value) {
    return '不支持这个课表视图：$value（可选 weekGrid / weekTimeline / day）';
  }

  @override
  String get aiTimetableViewWeekGridLabel => '周网格视图';

  @override
  String get aiTimetableViewWeekTimelineLabel => '周时间线视图';

  @override
  String get aiTimetableViewDayLabel => '日视图';

  @override
  String aiControlTimetableViewChanged(String label) {
    return '已把课表默认视图切换为$label';
  }

  @override
  String get aiControlCourseRemindersEnabled => '已开启上课提醒';

  @override
  String get aiControlCourseRemindersDisabled => '已关闭上课提醒';

  @override
  String aiControlUnsupportedAction(String action) {
    return '不支持这个控制动作：$action';
  }

  @override
  String get aiDeepLinkTimetableTitle => '打开课表';

  @override
  String get aiDeepLinkScheduleTitle => '打开日程';

  @override
  String get aiDeepLinkFeaturesTitle => '打开校园功能';

  @override
  String get aiDeepLinkHomeworkTitle => '打开作业待办';

  @override
  String get aiDeepLinkProfileTitle => '打开个人中心';

  @override
  String get aiDeepLinkGradesTitle => '查看成绩';

  @override
  String get aiDeepLinkExecutionPlanTitle => '查看培养方案';

  @override
  String get aiDeepLinkNoticesTitle => '查看校园通知';

  @override
  String get aiDeepLinkClassroomsTitle => '查空闲教室';

  @override
  String get aiDeepLinkAiSettingsTitle => '去设置 AI 接口';

  @override
  String get aiDeepLinkPluginsTitle => '去插件中心';

  @override
  String get aiDeepLinkSettingsTitle => '打开设置';

  @override
  String get aiDeepLinkAccountTitle => '打开账号管理';

  @override
  String get aiDeepLinkProfileDetailTitle => '查看个人资料';

  @override
  String get aiDeepLinkAppearanceTitle => '打开外观设置';

  @override
  String get aiDeepLinkRemindersTitle => '打开提醒设置';

  @override
  String get aiDeepLinkSyncTitle => '打开同步设置';

  @override
  String get aiDeepLinkAboutTitle => '关于湖应通';

  @override
  String aiDeepLinkTimetableWeekSubtitle(int week) {
    return '直达第 $week 周课表';
  }

  @override
  String get aiDeepLinkTimetableSubtitle => '看看本周课程安排';

  @override
  String get aiDeepLinkScheduleSubtitle => '查看或编辑本地待办';

  @override
  String get aiDeepLinkFeaturesSubtitle => '查看已安装的功能入口';

  @override
  String get aiDeepLinkHomeworkSubtitle => '查看各平台作业和截止时间';

  @override
  String get aiDeepLinkProfileSubtitle => '查看个人资料和账号设置';

  @override
  String get aiDeepLinkGradesSubtitle => '查看各学期成绩和绩点';

  @override
  String get aiDeepLinkExecutionPlanSubtitle => '查看培养方案学分要求';

  @override
  String get aiDeepLinkNoticesSubtitle => '查看通知公告详情';

  @override
  String get aiDeepLinkClassroomsSubtitle => '已预填查询条件；借教室还要在页内确认提交';

  @override
  String get aiDeepLinkAiSettingsSubtitle => '配置服务商、API Key 和模型';

  @override
  String get aiDeepLinkPluginsSubtitle => '管理教务和作业插件';

  @override
  String get exportHomeworkTxtTitle => '湖应通 · 当前待办作业清单';

  @override
  String exportTxtExportedAt(String time) {
    return '导出时间：$time';
  }

  @override
  String exportHomeworkTxtTotal(int count) {
    return '待办总数：$count 项';
  }

  @override
  String get exportHomeworkTxtEmpty => '当前没有未完成作业。';

  @override
  String get exportHomeworkKindExam => '考试';

  @override
  String get exportHomeworkKindAssignment => '作业';

  @override
  String get exportHomeworkNoDeadline => '未标注截止时间';

  @override
  String exportHomeworkCourseLine(String course) {
    return '课程：$course';
  }

  @override
  String exportHomeworkDeadlineLine(String deadline) {
    return '截止：$deadline';
  }

  @override
  String exportIcsTeacherLine(String teacher) {
    return '教师：$teacher';
  }

  @override
  String exportIcsWeeksLine(String weeks) {
    return '周次：$weeks';
  }

  @override
  String exportIcsPeriodsLine(String periods) {
    return '节次：第$periods节';
  }

  @override
  String exportIcsScheduleCategoryLine(String category) {
    return '分类：$category';
  }

  @override
  String exportIcsScheduleCourseLine(String courseName) {
    return '关联课程：$courseName';
  }

  @override
  String get exportGradesCsvHeader => '课程名称,课程代码,学期,学分,成绩,修读属性,课程性质,考试性质';

  @override
  String exportHomeworkSavedToast(int count, String fileName) {
    return '已导出 $count 项作业到 $fileName';
  }

  @override
  String exportHomeworkCopiedToast(int count) {
    return '已把 $count 项作业 TXT 复制到剪贴板';
  }

  @override
  String get exportTimetableTxtTitle => '湖应通 · 课表导出';

  @override
  String get exportTimetableTxtEmpty => '还没有同步课表数据。';

  @override
  String exportTimetableWeekTitle(int week) {
    return '第 $week 周';
  }

  @override
  String get exportWeekdayMonday => '周一';

  @override
  String get exportWeekdayTuesday => '周二';

  @override
  String get exportWeekdayWednesday => '周三';

  @override
  String get exportWeekdayThursday => '周四';

  @override
  String get exportWeekdayFriday => '周五';

  @override
  String get exportWeekdaySaturday => '周六';

  @override
  String get exportWeekdaySunday => '周日';

  @override
  String get exportTimetableNoCourse => '无课';

  @override
  String get exportTimetableNoPeriod => '未定节次';

  @override
  String exportTimetableSinglePeriod(int period) {
    return '第$period节';
  }

  @override
  String exportTimetablePeriodRange(int first, int last) {
    return '第$first-$last节';
  }

  @override
  String exportTimetableTxtSavedToast(String fileName) {
    return '课表已导出为 $fileName';
  }

  @override
  String get exportTimetableTxtCopiedToast => '课表 TXT 已复制到剪贴板';

  @override
  String get exportTimetableIcsUnavailable => '当前课表缺少完整周历或作息时间，不能导出标准日历 (.ics)';

  @override
  String exportTimetableIcsSavedToast(String fileName) {
    return '课表日历已导出为 $fileName';
  }

  @override
  String get exportTimetableIcsCopiedToast => '课表 .ics 已复制到剪贴板';

  @override
  String get exportScheduleIcsEmptyToast => '现在没有可导出的已排期日程';

  @override
  String exportScheduleIcsSavedToast(int count, String fileName) {
    return '已导出 $count 项日程至 $fileName';
  }

  @override
  String exportScheduleIcsCopiedToast(int count) {
    return '已把 $count 项日程 .ics 复制到剪贴板';
  }

  @override
  String get exportGradesCsvEmptyToast => '现在没有成绩记录可导出';

  @override
  String exportGradesCsvSavedToast(int count, String fileName) {
    return '已导出 $count 门课程成绩至 $fileName';
  }

  @override
  String get exportGradesCsvCopiedToast => '已把成绩单 CSV 复制到剪贴板';

  @override
  String exportQuickJumpSwitched(String label) {
    return '已切换到$label';
  }

  @override
  String exportQuickPluginTriggeredToast(String label) {
    return '快捷插件「$label」已触发';
  }

  @override
  String get exportQuickJumpNeedLogin => '先登录教务账号';

  @override
  String exportLinkCopiedToast(String url) {
    return '已复制扩展链接：$url';
  }

  @override
  String pluginChangeContributionMissing(String id) {
    return '插件或贡献不存在：$id';
  }

  @override
  String get pluginChangeHomeworkOwnerExists => '作业平台已有所属插件';

  @override
  String get pluginChangeCategoryMismatch => '插件更新不能更改类别';

  @override
  String get pluginManagerStateChanged => '插件状态已变化，请重新确认';

  @override
  String pluginManagerMissingHookTargets(String value) {
    return '缺少 Hook 目标：$value';
  }

  @override
  String get pluginManagerConfirmDisableRequired => '先确认需要停用的插件';

  @override
  String get pluginTypeHomeworkLabel => '作业源';

  @override
  String get pluginTypeHomeworkShortLabel => '作业';

  @override
  String get pluginTypeAcademicLabel => '校园教务';

  @override
  String get pluginTypeAcademicShortLabel => '教务';

  @override
  String get pluginTypeFeatureLabel => '功能增强';

  @override
  String get pluginTypeFeatureShortLabel => '功能';

  @override
  String get pluginMountHomeworkQuickLabel => '作业页快捷入口';

  @override
  String get pluginMountTimetableQuickLabel => '课表页快捷入口';

  @override
  String get pluginMountScheduleQuickLabel => '日程页快捷入口';

  @override
  String get pluginMountScheduleMenuLabel => '日程页菜单';

  @override
  String get pluginMountGradesQuickLabel => '成绩页快捷入口';

  @override
  String get pluginMountGlobalBubbleLabel => '全应用悬浮球';

  @override
  String get pluginMountManualOnlyLabel => '仅插件中心手动执行';

  @override
  String get extensionActionExportHomeworkTxtLabel => '导出待办作业文本';

  @override
  String get extensionActionExportTimetableTxtLabel => '导出本周课表文本';

  @override
  String get extensionActionExportTimetableIcsLabel => '导出课表日历 (.ics)';

  @override
  String get extensionActionExportScheduleIcsLabel => '导出日程表 (.ics)';

  @override
  String get extensionActionExportGradesCsvLabel => '导出成绩单 (.csv)';

  @override
  String get extensionActionQuickJumpLabel => '快捷跳转页';

  @override
  String get extensionActionOpenWebPageLabel => '打开内置网页';

  @override
  String get pluginPreferenceTypeTextLabel => '文本';

  @override
  String get pluginPreferenceTypeNumberLabel => '数字';

  @override
  String get pluginPreferenceTypeSelectLabel => '单选';

  @override
  String get pluginPreferenceTypeBooleanLabel => '开关';

  @override
  String get pluginPackageJsonMustBeObject => '设置候选项必须是 JSON 对象';

  @override
  String get pluginPackageLabelRequired => '设置候选项必须包含非空 label 与 value';

  @override
  String get pluginPackagePreferencesMustBeObject => 'preferences 项必须是 JSON 对象';

  @override
  String pluginPackagePreferencesInvalidFormat(String key) {
    return 'preferences.key 格式不对：$key';
  }

  @override
  String pluginPackagePreferencesLabelMissing(String key) {
    return 'preferences.$key 缺少 label';
  }

  @override
  String pluginPackagePreferencesTextNumberInvalid(String key) {
    return 'preferences.$key 的 type 不对（仅支持 text / number / select / boolean）';
  }

  @override
  String pluginPackagePreferencesOptionsMustBeArray(String key) {
    return 'preferences.$key 的 options 必须是数组';
  }

  @override
  String pluginPackagePreferencesSelectOptionsRequired(String key) {
    return 'preferences.$key 类型为 select 时 options 不能为空';
  }

  @override
  String pluginPackagePreferencesBooleanDefaultValueMustBeBoolean(String key) {
    return 'preferences.$key 类型为 boolean 时 defaultValue 必须是布尔值';
  }

  @override
  String pluginPackagePreferencesNumberDefaultValueMustBeNumber(String key) {
    return 'preferences.$key 类型为 number 时 defaultValue 必须是数字';
  }

  @override
  String get pluginPackageExtensionMissing => '功能增强插件缺少 extension 配置块';

  @override
  String get pluginPackageExtensionMountInvalid => '扩展挂载点 extension.mount 不对';

  @override
  String get pluginPackageExtensionActionInvalid =>
      '扩展动作类型 extension.action 不对';

  @override
  String get pluginPackageExtensionIdMissing => '扩展项缺少 id';

  @override
  String pluginPackageExtensionIdInvalidFormat(String id) {
    return '扩展项 id 格式不对：$id';
  }

  @override
  String pluginPackageExtensionLabelMissing(String id) {
    return '扩展项 $id 缺少按钮文案 extension.label';
  }

  @override
  String pluginPackageExtensionFileNamePrefixInvalid(String id) {
    return '扩展项 $id 的 fileNamePrefix 仅允许字母、数字、下划线或短横线';
  }

  @override
  String pluginPackageExtensionQuickJumpSupportedJumpTargetsInvalid(
    String id,
    String value,
  ) {
    return '扩展项 $id 的 quickJump 目标不对（支持：$value）';
  }

  @override
  String pluginPackageExtensionOpenWebPageWebUrlInvalidHttpsUrl(String id) {
    return '扩展项 $id 的 openWebPage.webUrl 必须是有效的 https:// 链接';
  }

  @override
  String pluginPackageExtensionWebUrlInvalidHttpsUrl(String id) {
    return '扩展项 $id 的 webUrl 必须是有效的 https:// 链接';
  }

  @override
  String pluginPackageExtensionAllowedHostsInvalid(String id, String host) {
    return '扩展项 $id 的 allowedHosts 包含不在白名单里的域名：$host';
  }

  @override
  String get pluginPackageHookMustBeObject => 'Hook 必须是对象';

  @override
  String get pluginPackageHookInvalidTarget => 'Hook 目标不是开放入口';

  @override
  String get pluginPackageHookInvalid => 'Hook 外观参数不对';

  @override
  String get pluginPackageHookClickActionInvalid => 'Hook 点击动作不对';

  @override
  String get pluginPackageHookRequired => 'Hook 至少需要一个接管通道';

  @override
  String get pluginPackageJsonContributesMustBeObject =>
      '插件贡献块 contributes 必须是 JSON 对象';

  @override
  String get pluginPackageMessageUnknown => '插件声明了未知贡献域';

  @override
  String get pluginPackageFeatureSectionsContributesMustBeArray =>
      'contributes.featureSections 必须是数组';

  @override
  String pluginPackageFeatureSectionsContributesDuplicate(String id) {
    return 'contributes.featureSections 存在重复分组 id：$id';
  }

  @override
  String pluginPackageIdDuplicate(String id) {
    return '功能区节点 id 在插件内重复：$id';
  }

  @override
  String get pluginPackageHomeworkProvidersContributesMustBeArray =>
      'contributes.homeworkProviders 必须是数组';

  @override
  String pluginPackageHomeworkProvidersContributesDuplicate(String id) {
    return 'contributes.homeworkProviders 存在重复作业源 id：$id';
  }

  @override
  String get pluginPackageExtensionsContributesMustBeArray =>
      'contributes.extensions 必须是数组';

  @override
  String pluginPackageExtensionsContributesDuplicate(String id) {
    return 'contributes.extensions 存在重复扩展 id：$id';
  }

  @override
  String get pluginPackageHookHooksMustBeArray => 'hooks 必须是数组';

  @override
  String get pluginPackageHookDuplicate => 'Hook 目标重复';

  @override
  String get pluginPackageHookParameterTypeInvalid => 'Hook 参数类型不对';

  @override
  String get pluginPackageContributesRequired => '插件 contributes 至少需要一个有效贡献';

  @override
  String get pluginPackagePluginJsonJSONEmpty => '插件 JSON 内容为空';

  @override
  String get pluginPackagePluginJsonJSONTooLarge => '插件 JSON 体积过大（上限 2 MB）';

  @override
  String get pluginPackageJsonInvalidFormat => 'JSON 语法格式不对，检查括号与引号';

  @override
  String get pluginPackagePluginJsonJSONMustBeObject => '插件 JSON 根节点必须是对象';

  @override
  String get pluginPackageMessageInvalid => '插件字段类型不对';

  @override
  String pluginPackageSchemaVersionHatuPluginSchemaVersionUnsupported(
    String schemaVersion,
    String supportedSchemaVersion,
  ) {
    return '不支持的 schemaVersion：$schemaVersion（仅支持 schemaVersion: $supportedSchemaVersion）';
  }

  @override
  String pluginPackageIdInvalid(String id) {
    return '插件 id 仅允许 2~64 位字母、数字、点、短横线或下划线：$id';
  }

  @override
  String pluginPackageIdConflict(String id) {
    return '插件 id 与系统保留标识冲突：$id';
  }

  @override
  String get pluginPackageNameInvalidLength => '插件名称 name 长度须在 1~48 字符之间';

  @override
  String get pluginPackageAuthorInvalidLength => '插件作者 author 长度须在 1~48 字符之间';

  @override
  String pluginPackageVersionInvalidFormat(String version) {
    return '插件版本 version 须符合语义化版本格式（如 1.0.0）：$version';
  }

  @override
  String get pluginPackageDescriptionInvalidLength =>
      '插件说明 description 长度须在 1~240 字符之间';

  @override
  String get pluginPackageCategoryInvalid =>
      'category 必须是 academic、homework 或 feature';

  @override
  String pluginPackageSourceUrlInvalidHttpsUrl(String sourceUrl) {
    return 'sourceUrl 必须是有效的 https:// 链接：$sourceUrl';
  }

  @override
  String get pluginPackageSha256InvalidFormat =>
      'sha256 校验值格式不对（必须为 64 位十六进制字符串）';

  @override
  String get pluginPackagePermissionsMustBeStringArray =>
      'permissions 必须是字符串数组';

  @override
  String get pluginPackageAllowedHostsMustBeStringArray =>
      'allowedHosts 必须是域名字符串数组';

  @override
  String pluginPackageAllowedHostsInvalid(String host) {
    return 'allowedHosts 包含不在白名单里的域名：$host';
  }

  @override
  String get pluginPackagePreferencesMustBeArray => 'preferences 必须是数组';

  @override
  String pluginPackagePreferencesDuplicate(String key) {
    return 'preferences 中存在重复 key：$key';
  }

  @override
  String get pluginPackageContributesMissing => '插件缺少 contributes 字段';

  @override
  String get pluginPackageCategoryMismatch => '贡献域与 category 不符';

  @override
  String get pluginRepoEntryMustBeObject => '仓库索引插件条目必须是 JSON 对象';

  @override
  String get pluginRepoCommunityAuthorFallback => '社区作者';

  @override
  String get pluginRepoEntryMissingRequiredFields =>
      '仓库索引条目缺少 id / name / version / downloadUrl';

  @override
  String pluginRepoDownloadUrlInvalidHttps(String id, String downloadUrl) {
    return '插件 $id 下载地址必须是有效的 https:// 链接：$downloadUrl';
  }

  @override
  String pluginRepoResolvedDownloadUrlInvalidHttps(
    String id,
    String resolvedUrl,
  ) {
    return '插件 $id 解析后下载地址不是有效的 https:// 链接：$resolvedUrl';
  }

  @override
  String pluginRepoEntrySha256Invalid(String id) {
    return '插件 $id 缺少 sha256 或 sha256 格式不对（须为 64 位十六进制）';
  }

  @override
  String get pluginRepoIndexMustBeObject => '仓库索引根节点必须是 JSON 对象';

  @override
  String pluginRepoIndexSchemaVersionUnsupported(
    String schemaVersion,
    String supportedSchemaVersion,
  ) {
    return '不支持的仓库索引 schemaVersion：$schemaVersion（仅支持 schemaVersion: $supportedSchemaVersion）';
  }

  @override
  String get pluginRepoIndexMissingPlugins => '仓库索引缺少 plugins 数组';

  @override
  String get pluginRepoDefaultName => '第三方插件仓库';

  @override
  String get pluginRepoPackageUrlInvalidHttps => '插件包链接必须是有效的 https:// 链接';

  @override
  String get pluginRepoExpectedSha256Invalid => '期望的 sha256 格式不对（必须为 64 位十六进制）';

  @override
  String pluginRepoPackageSha256Mismatch(String actualSha) {
    return '插件包 SHA-256 校验未通过：实际值为 $actualSha';
  }

  @override
  String get pluginRepoPackageInvalid => '插件包格式不对';

  @override
  String pluginRepoEmbeddedSha256Mismatch(String actualSha) {
    return '插件包内声明的 sha256 与实际文件摘要不一致：$actualSha';
  }

  @override
  String get pluginRepoIndexUrlInvalidHttps => '仓库索引链接必须是有效的 https:// 链接';

  @override
  String get pluginRepoIndexJsonInvalid => '仓库索引 JSON 解析失败';

  @override
  String get pluginRepoIndexInvalid => '仓库索引内容不对';

  @override
  String pluginRepoNetworkFailed(String error) {
    return '网络请求失败：$error';
  }

  @override
  String pluginRepoRedirectRejected(int code) {
    return '出于安全策略限制，拒绝自动跟随重定向（HTTP $code）';
  }

  @override
  String pluginRepoHttpError(int code) {
    return '远程服务器返回 HTTP $code';
  }

  @override
  String get pluginRepoEmptyResponse => '远程响应内容为空';

  @override
  String get pluginRepoDownloadTooLarge => '下载内容体积超过 2 MB 安全限制';

  @override
  String get pluginSelfTestSchemaLabel => 'Schema 与元数据校验';

  @override
  String pluginSelfTestSchemaPassDetail(int schemaVersion, int count) {
    return 'v$schemaVersion 规范通过，声明域名 $count 个';
  }

  @override
  String get pluginSelfTestSchemaRoundTripFailed => 'Schema 往返校验失败';

  @override
  String get pluginSelfTestTimetableMissingJsParser =>
      'aischedule_js 驱动缺少 jsParser / jsScript 解析脚本';

  @override
  String get pluginSelfTestTimetableMissingStaticData =>
      'static 课表驱动缺少 staticData 数据载荷';

  @override
  String pluginSelfTestTimetableProviderLabel(String value) {
    return '课表提供者 ($value)';
  }

  @override
  String get pluginSelfTestTimetableRealtimeReady => '完整实时合规：具备周历基准与节次作息时间表';

  @override
  String pluginSelfTestTimetableStaticOnly(String value) {
    return '仅静态课表可用：$value';
  }

  @override
  String pluginSelfTestWebNodeInvalidUrl(String id) {
    return '内置网页节点 $id 缺少合法 https:// url';
  }

  @override
  String pluginSelfTestExternalNodeMissingUrl(String id) {
    return '外跳节点 $id 缺少 deepLinkUrl 或 fallbackUrl';
  }

  @override
  String pluginSelfTestFeatureNodesLabel(int value) {
    return '功能区节点 ($value 项)';
  }

  @override
  String pluginSelfTestDuplicateFeatureNode(String duplicateNode) {
    return '存在跨分组重复节点 id：$duplicateNode';
  }

  @override
  String pluginSelfTestFeatureNodesPassDetail(int count, int value) {
    return '共 $count 个分组、$value 个节点，模板配置完整';
  }

  @override
  String pluginSelfTestDuplicateHomeworkProvider(String id) {
    return '存在重复作业源 id：$id';
  }

  @override
  String pluginSelfTestDeclarativeMissingCoursesEndpoint(String id) {
    return '声明式作业源 $id 缺少合法 coursesEndpoint';
  }

  @override
  String pluginSelfTestJsMissingScript(String id) {
    return 'JS 作业源 $id 缺少 jsScript 脚本';
  }

  @override
  String pluginSelfTestHomeworkProvidersLabel(int count) {
    return '作业供应商 ($count 项)';
  }

  @override
  String get pluginSelfTestHomeworkConfigPass => '提取字段映射与认证入口配置通过校验';

  @override
  String get pluginSelfTestHttpsProbeLabel => 'HTTPS 端点可达性探测';

  @override
  String get pluginSelfTestHttpsProbeNoEndpoint => '当前插件未配置远程 HTTPS 端点';

  @override
  String get pluginSelfTestHttpsProbeSkipped => '已按配置跳过联网探测';

  @override
  String pluginSelfTestProbeRedirectSameSite(String target, int code) {
    return '$target 返回重定向 HTTP $code（站内跳转）';
  }

  @override
  String pluginSelfTestProbeRedirectOutsideAllowlist(
    String target,
    String host,
    int code,
  ) {
    return '$target 重定向至白名单外域名 $host（HTTP $code）';
  }

  @override
  String pluginSelfTestProbeHttpError(String target, int code) {
    return '$target 响应 HTTP $code';
  }

  @override
  String pluginSelfTestProbeServerError(String target, int code) {
    return '$target 服务端返回 HTTP $code';
  }

  @override
  String pluginSelfTestProbeOffline(String target) {
    return '当前环境离线或暂时不能直连 $target（已按离线环境跳过）';
  }

  @override
  String pluginSelfTestProbeNetworkError(String target, String error) {
    return '$target TLS 或网络请求异常：$error';
  }

  @override
  String get featureTemplateQueryListLabel => '列表查询';

  @override
  String get featureTemplateFilterActionLabel => '筛选与申请';

  @override
  String get featureTemplateWebviewLabel => '内置网页';

  @override
  String get featureTemplateGuidePageLabel => '指南介绍';

  @override
  String get featureTemplateExternalLinkLabel => '外部应用跳转';

  @override
  String pluginFeatureSpecNextPathInvalidHttpsUrl(String url) {
    return '$url 必须是有效的 https:// 链接';
  }

  @override
  String pluginFeatureSpecNextPathUnsupportedScheme(String url) {
    return '$url 仅支持 https://、dingtalk://、intent:// 或 weixin:// 协议';
  }

  @override
  String get pluginFeatureSpecFeatureNodeJSONMustBeObject => '功能节点必须是 JSON 对象';

  @override
  String get pluginFeatureSpecFeatureNodeIdMissing => '功能节点缺少 id';

  @override
  String pluginFeatureSpecFeatureNodeTitleMissing(String id) {
    return '功能节点 $id 缺少 title';
  }

  @override
  String get pluginFeatureSpecOpenHookInvalid => '开放节点需要稳定标识和布尔 openHook';

  @override
  String pluginFeatureSpecFeatureNodeTemplateQueryListInvalid(String id) {
    return '功能节点 $id 的 template 不对（支持 queryList / filterAction / webview / guidePage / externalLink）';
  }

  @override
  String pluginFeatureSpecFeatureNodeConfigMustBeObject(String id) {
    return '功能节点 $id 的 config 必须是 JSON 对象';
  }

  @override
  String pluginFeatureSpecNodeUrlInvalidWrapper(String id, String urlError) {
    return '功能节点 $id 的 $urlError';
  }

  @override
  String get pluginFeatureSpecFeatureSectionJSONMustBeObject =>
      '功能分组必须是 JSON 对象';

  @override
  String get pluginFeatureSpecFeatureSectionIdMissing => '功能分组缺少 id';

  @override
  String pluginFeatureSpecFeatureSectionTitleMissing(String id) {
    return '功能分组 $id 缺少 title';
  }

  @override
  String pluginFeatureSpecFeatureSectionNodesMissing(String id) {
    return '功能分组 $id 缺少 nodes 数组';
  }

  @override
  String pluginFeatureSpecFeatureSectionParsedNodeDuplicate(
    String sectionId,
    String nodeId,
  ) {
    return '功能分组 $sectionId 中存在重复节点 id：$nodeId';
  }

  @override
  String pluginFeatureSpecFeatureSectionNodesRequired(String id) {
    return '功能分组 $id 的 nodes 不能为空';
  }

  @override
  String get homeworkDriverChaoxingLabel => '超星学习通';

  @override
  String get homeworkDriverItyxbLabel => '传智教育';

  @override
  String get homeworkDriverDeclarativeLabel => '声明式 HTTP';

  @override
  String get homeworkDriverJsLabel => 'JS 脚本沙箱';

  @override
  String get homeworkDefaultLoginHint => '登录后点击「登录完成」即可同步作业。';

  @override
  String get pluginHomeworkSpecHomeworkProviderMissing => '作业供应商插件缺少配置块';

  @override
  String get pluginHomeworkSpecHomeworkProviderDriverChaoxingInvalid =>
      '作业供应商 driver 不对（仅支持 chaoxing / ityxb / declarative / js）';

  @override
  String pluginHomeworkSpecBuiltInDriverIdMismatch(String defaultId) {
    return '内置作业驱动的平台标识必须是 $defaultId';
  }

  @override
  String get pluginHomeworkSpecHomeworkProviderIdMissing => '作业供应商插件缺少 id';

  @override
  String pluginHomeworkSpecHomeworkProviderIdInvalid(String id) {
    return '作业供应商 id 不对：$id';
  }

  @override
  String pluginHomeworkSpecHomeworkProviderIdConflict(String id) {
    return '作业供应商 id 与系统保留标识冲突：$id';
  }

  @override
  String pluginHomeworkSpecReservedIdDriverMismatch(String id) {
    return '保留作业供应商 id \"$id\" 仅允许对应内置驱动使用';
  }

  @override
  String pluginHomeworkSpecHomeworkProviderIsEmptyMissing(String value) {
    return '作业供应商 $value 缺少有效名称（1–48 字）';
  }

  @override
  String get pluginHomeworkSpecHomeworkProviderLoginUrlInvalidHttpsUrl =>
      '作业供应商插件 loginUrl 必须是有效的 https:// 链接';

  @override
  String get pluginHomeworkSpecHomeworkProviderCoursesEndpointInvalidHttpsUrl =>
      '作业供应商插件 coursesEndpoint 必须是有效的 https:// 链接';

  @override
  String
  get pluginHomeworkSpecHomeworkProviderCourseTasksEndpointInvalidHttpsUrl =>
      '作业供应商插件 courseTasksEndpoint 必须是有效的 https:// 链接';

  @override
  String get pluginHomeworkSpecHttpMethodUnsupported =>
      '作业供应商插件 httpMethod 仅支持 GET 或 POST';

  @override
  String get pluginHomeworkSpecTasksHttpMethodUnsupported =>
      '作业供应商插件 tasksHttpMethod 仅支持 GET 或 POST';

  @override
  String get pluginHomeworkSpecHomeworkProviderJsJsScriptRequired =>
      'js 驱动的作业供应商插件必须提供 jsScript';

  @override
  String homeworkDeclarativeLoginTitle(String platformName) {
    return '登录$platformName';
  }

  @override
  String get homeworkUnnamedCourse => '未命名课程';

  @override
  String get homeworkUnnamedTask => '未命名任务';

  @override
  String homeworkJsLoginTitle(String platformName) {
    return '登录$platformName';
  }

  @override
  String get pluginTimetableSpecPeriodTimeJSONMustBeObject =>
      '节次时刻项必须是 JSON 对象';

  @override
  String get pluginTimetableSpecPeriodTimePeriodInvalidRange =>
      '节次编号 period 必须是 >= 1 的整数';

  @override
  String pluginTimetableSpecPeriodInvalidTimeFormat(
    int period,
    String startTime,
    String endTime,
  ) {
    return '第 $period 节起止时间格式必须是 HH:mm（当前：$startTime–$endTime）';
  }

  @override
  String pluginTimetableSpecPeriodInvalidTimeRange(
    int period,
    String startTime,
    String endTime,
  ) {
    return '第 $period 节开始时间 $startTime 必须早于结束时间 $endTime';
  }

  @override
  String get pluginTimetableSpecCourseJSONMustBeObject => '课程项必须是 JSON 对象';

  @override
  String get pluginTimetableSpecJsonMustBeObject => '课表载荷必须是 JSON 对象';

  @override
  String get pluginTimetableSpecExplicitWeekDatesMustBeMap =>
      'explicitWeekDates 必须是周次映射对象';

  @override
  String get pluginTimetableSpecExplicitWeekDatesInvalid =>
      'explicitWeekDates 存在不符合要求周次或日期数组';

  @override
  String get pluginTimetableSpecExplicitWeekDatesDateMustBeString =>
      'explicitWeekDates 日期必须是字符串';

  @override
  String pluginTimetableSpecExplicitWeekDatesInvalidDateFormat(String value) {
    return 'explicitWeekDates 包含不符合要求日期格式：$value';
  }

  @override
  String get pluginTimetableSpecSectionTimesMustBeArray => 'sectionTimes 必须是数组';

  @override
  String get pluginTimetableSpecCoursesMustBeArray => 'courses 必须是数组';

  @override
  String get pluginTimetableSpecSemesterIdMissing => '缺少学期标识 semesterId';

  @override
  String pluginTimetableSpecPayloadMaxWeekInvalidRange(int maxWeek) {
    return 'maxWeek 必须在 1..60 之间（当前：$maxWeek）';
  }

  @override
  String get pluginTimetableCoursesEmpty => '课程列表为空';

  @override
  String pluginTimetableSpecSemesterStartMondayMustBeMonday(
    String semesterStartMonday,
  ) {
    return 'semesterStartMonday ($semesterStartMonday) 必须是周一';
  }

  @override
  String pluginTimetableSpecSemesterStartMondayYYYYDDInvalidFormat(
    String semesterStartMonday,
  ) {
    return 'semesterStartMonday 格式不对（应为 YYYY-MM-DD）：$semesterStartMonday';
  }

  @override
  String pluginTimetableSpecExplicitWeekDatesWeekOutOfRange(
    int maxWeek,
    int week,
  ) {
    return 'explicitWeekDates 包含超出 1..$maxWeek 的周次：$week';
  }

  @override
  String pluginTimetableSpecExplicitWeekDatesWeekMustBeMonday(int week) {
    return '第 $week 周 explicitWeekDates 必须是周一至周日连续 7 天';
  }

  @override
  String pluginTimetableSpecSectionTimesPeriodInvalid(
    int period,
    String startTime,
    String endTime,
  ) {
    return 'sectionTimes 存在不符合要求节次或起止时间（period=$period, $startTime-$endTime）';
  }

  @override
  String pluginTimetableSpecSectionTimesPeriodDuplicate(int period) {
    return 'sectionTimes 第 $period 节存在重复且冲突的时刻定义';
  }

  @override
  String pluginTimetableSpecCourseIMissing(int value) {
    return '第 $value 门课程缺少课程名称 name';
  }

  @override
  String pluginTimetableSpecCourseDayOfWeekInvalid(String name, int value) {
    return '课程「$name」dayOfWeek=$value 不符合要求（必须为 1..7）';
  }

  @override
  String pluginTimetableSpecCoursePeriodsRequired(String name) {
    return '课程「$name」periods 不能为空且必须全部为正整数';
  }

  @override
  String pluginTimetableSpecCourseStartTimeInvalidFormat(
    String name,
    String startTime,
  ) {
    return '课程「$name」startTime 格式不对（必须为 HH:mm）：$startTime';
  }

  @override
  String pluginTimetableSpecCourseEndTimeInvalidFormat(
    String name,
    String endTime,
  ) {
    return '课程「$name」endTime 格式不对（必须为 HH:mm）：$endTime';
  }

  @override
  String pluginTimetableSpecCourseInvalidTimeRange(
    String name,
    String startTime,
    String endTime,
  ) {
    return '课程「$name」开始时间 $startTime 必须早于结束时间 $endTime';
  }

  @override
  String get pluginTimetableSpecSemesterStartMondayMissing =>
      '缺少开学周一日期（semesterStartMonday）或完整周历日期';

  @override
  String pluginTimetableSpecSortedMissingMissing(String value) {
    return '第 $value 节缺少作息起止时间';
  }

  @override
  String get pluginTimetableSpecSectionTimesMissing =>
      '缺少节次作息时刻表（sectionTimes）';

  @override
  String get pluginTimetableSpecMaxWeekInvalidRange => 'maxWeek 必须在 1..60 之间';

  @override
  String pluginTimetableSpecSemesterStartMondayInvalidFormat(
    String semesterStartMonday,
  ) {
    return 'semesterStartMonday 格式不对：$semesterStartMonday';
  }

  @override
  String get pluginTimetableSpecStaticSemesterStartMondayMissing =>
      '未配置开学周一日期（semesterStartMonday）或内置周历源';

  @override
  String pluginTimetableSpecSectionTimeRangeInvalid(
    int period,
    String startTime,
    String endTime,
  ) {
    return 'sectionTimes 第 $period 节起止时刻不符合要求：$startTime-$endTime';
  }

  @override
  String get pluginTimetableSpecStaticSectionTimesMissing =>
      '未配置节次作息时刻表（sectionTimes）';

  @override
  String pluginTimetableWeekListCompact(String value) {
    return '$value周';
  }

  @override
  String get pluginTimetableNoticeBellDefaultName => '通知公告';

  @override
  String get pluginTimetableSpecNoticeBellMustBeObject =>
      'noticeBell 必须是 JSON 对象';

  @override
  String get pluginTimetableSpecNoticeBellDriverQiangzhiNoticeInvalid =>
      'noticeBell.driver 不对（仅支持 qiangzhi_notice / declarative）';

  @override
  String get pluginTimetableSpecNoticeBellEndpointApiBaseUrlInvalidHttpsUrl =>
      'noticeBell.endpoint 必须是有效的 https:// 链接（或配合 apiBaseUrl 的绝对路径）';

  @override
  String get pluginTimetableSpecJsonContributesTimetableMustBeObject =>
      '课表配置 contributes.timetable 必须是 JSON 对象';

  @override
  String get pluginTimetableSpecTimetableDriverQiangzhiAppInvalid =>
      'timetable.driver 不对（支持 qiangzhi_app / zfsoft_new / shuwei / aischedule_js / declarative / static）';

  @override
  String get pluginTimetableSpecTimetableSchoolNameMissing =>
      'timetable 缺少 schoolName（院校名称）';

  @override
  String get pluginTimetableSpecTimetableWebLoginUrlInvalidHttpsUrl =>
      'timetable.webLoginUrl 必须是有效的 https:// 链接';

  @override
  String get pluginTimetableSpecTimetableApiBaseUrlInvalidHttpsUrl =>
      'timetable.apiBaseUrl 必须是有效的 https:// 链接';

  @override
  String get pluginTimetableSpecTimetableEndpointInvalidHttpsUrl =>
      'timetable.endpoint 必须是有效的 https:// 链接';

  @override
  String pluginTimetableSpecTimetableAllowedHostsInvalid(String host) {
    return 'timetable.allowedHosts 包含不在白名单里的域名：$host';
  }

  @override
  String pluginTimetableSpecSemesterStartMondayTimetableMustBeMonday(
    String value,
  ) {
    return 'timetable.semesterStartMonday ($value) 必须是周一';
  }

  @override
  String pluginTimetableSpecSemesterStartMondayTimetableYYYYInvalidFormat(
    String value,
  ) {
    return 'timetable.semesterStartMonday 格式不对（必须为 YYYY-MM-DD）：$value';
  }

  @override
  String get pluginTimetableSpecTimetableMaxWeekInvalidRange =>
      'timetable.maxWeek 必须在 1..60 之间';

  @override
  String get pluginTimetableSpecSectionTimesTimetableMustBeArray =>
      'timetable.sectionTimes 必须是数组';

  @override
  String pluginTimetableSpecTimetableStaticDataErrorsInvalid(String value) {
    return 'timetable.staticData 校验失败：$value';
  }

  @override
  String get aiSharedImportTitle => '系统分享内容';

  @override
  String get aiSharedImportTextTitle => '文字内容';

  @override
  String get aiSharedImportFilesTitle => '文件列表';

  @override
  String get aiSharedImportPreparing => '正在解析文件，完成后即可发送';

  @override
  String get aiSharedImportSendHint => '确认内容与文件后，点击发送按钮';

  @override
  String get aiSharedImportReady => '已就绪';

  @override
  String get aiSharedImportImporting => '解析中…';

  @override
  String get aiSharedImportFailed => '无法导入';

  @override
  String aiSharedImportCopyFailed(int count) {
    return '$count 个文件接收失败';
  }

  @override
  String aiSharedImportTooLarge(int count) {
    return '$count 个文件超过大小限制';
  }

  @override
  String aiSharedImportExcess(int count, int limit) {
    return '超出单次最多 $limit 个文件的限制，已忽略 $count 个';
  }

  @override
  String get homeworkHiddenTaskToast => '已隐藏此作业，可在「已隐藏作业」中恢复';

  @override
  String get homeworkHiddenCourseToast => '已隐藏该课程作业，可在「已隐藏作业」中恢复';

  @override
  String get homeworkHideTaskAction => '隐藏此作业';

  @override
  String get homeworkHideCourseAction => '隐藏该课程作业';

  @override
  String get homeworkHiddenManageAction => '已隐藏作业';

  @override
  String get homeworkHiddenRestoredToast => '已恢复显示';

  @override
  String get homeworkHiddenActionFailed => '操作失败，请重试';

  @override
  String get homeworkHiddenManageTitle => '已隐藏作业';

  @override
  String get homeworkHiddenEmpty => '没有已隐藏的作业';

  @override
  String homeworkHiddenCourseMetaTemplate(String platform, String course) {
    return '整门课程 · $platform · $course';
  }

  @override
  String homeworkHiddenTaskMetaTemplate(String platform, String course) {
    return '单个作业 · $platform · $course';
  }

  @override
  String get homeworkHiddenBadge => '已隐藏';

  @override
  String get homeworkHiddenRestoreAction => '恢复显示';

  @override
  String accountPluginDataSyncTitle(String name) {
    return '$name作业同步';
  }

  @override
  String accountPluginSyncCoursesTemplate(int count) {
    return '$count 门课程';
  }

  @override
  String get accountPluginSyncFailed => '同步失败，可重试';

  @override
  String accountPluginSyncUpdateFailedTemplate(String name) {
    return '$name作业同步失败，请重试';
  }

  @override
  String accountPluginSyncUpdatedTemplate(String name) {
    return '$name作业已同步';
  }

  @override
  String get settingsAppearanceColorPreview => '当前颜色预览';

  @override
  String get settingsSchoolSyncTitle => '教务数据同步';

  @override
  String get settingsSyncFrequencySaveFailed => '更新频率保存失败，请重试';

  @override
  String get settingsSyncFrequencyTitle => '课表自动更新频率';

  @override
  String settingsSyncFrequencyUpdatedTemplate(String label) {
    return '课表自动更新已设为：$label';
  }

  @override
  String get settingsSyncIntervalEveryOpen => '每次打开应用';

  @override
  String get settingsSyncIntervalEveryOpenSubtitle => '进入前台时自动检查更新';

  @override
  String settingsSyncIntervalHoursSubtitleTemplate(int hours) {
    return '距离上次同步超过 $hours 小时后自动更新';
  }

  @override
  String settingsSyncIntervalHoursTemplate(int hours) {
    return '每 $hours 小时';
  }

  @override
  String get settingsSyncIntervalManualSubtitle => '不自动同步，仅在你点击同步按钮时更新';

  @override
  String get settingsSyncIntervalThreeHoursSubtitle => '平衡课表时效与电量的推荐间隔';

  @override
  String get reminderDisplaySectionTitle => '提醒展示';

  @override
  String get settingsAboutThirdPartyNote =>
      '以下为本应用使用的主要第三方组件与许可范围；完整清单随安装包由系统许可登记表提供。';

  @override
  String get featureEntryExam => '考试安排';

  @override
  String get featureEntryLevelExam => '等级考试';

  @override
  String get featureEntryResitRelearn => '重修查询';

  @override
  String get featureEntryGradeRanking => '成绩排名与加分';

  @override
  String get featureRestoreFailed => '数据恢复失败，请重试';

  @override
  String get featureRefreshAction => '同步数据';

  @override
  String get featureSearchHint => '搜索关键词';

  @override
  String get featureSearchEmpty => '没有匹配的结果';

  @override
  String featureCountTemplate(int count) {
    return '共 $count 条';
  }

  @override
  String get featureDetailLoadFailed => '详情加载失败，请重试';

  @override
  String get featureDetailEmpty => '暂无明细数据';

  @override
  String get examScheduleReadFailed => '考试安排读取失败，请重试';

  @override
  String get examScheduleEmpty => '暂无考试安排';

  @override
  String get examScheduleSearchHint => '搜索课程名、考场或时间';

  @override
  String get examFieldPlace => '考试地点';

  @override
  String get examFieldTime => '考试时间';

  @override
  String get examFieldTeacher => '任课教师';

  @override
  String get levelExamScoresTab => '考试成绩';

  @override
  String get levelExamAppsTab => '我的报名';

  @override
  String get levelExamScoresReadFailed => '等级考试成绩读取失败，请重试';

  @override
  String get levelExamAppsReadFailed => '等级考试报名记录读取失败，请重试';

  @override
  String get levelExamScoresEmpty => '暂无等级考试成绩';

  @override
  String get levelExamAppsEmpty => '暂无等级考试报名记录';

  @override
  String get levelExamSearchHint => '搜索考试名称、等级或准考证号';

  @override
  String get levelExamFieldOverall => '总成绩';

  @override
  String get levelExamFieldWritten => '笔试成绩';

  @override
  String get levelExamFieldPractice => '机试成绩';

  @override
  String get levelExamFieldDate => '考试时间';

  @override
  String get levelExamFieldTicket => '准考证号';

  @override
  String get levelExamFieldDeadline => '截止时间';

  @override
  String get levelExamFieldStatus => '审核状态';

  @override
  String get levelExamDetailTitle => '等级考试成绩详情';

  @override
  String get relearnReadFailed => '重修信息读取失败，请重试';

  @override
  String get relearnEmpty => '暂无重修记录';

  @override
  String get relearnFieldSemester => '学年学期';

  @override
  String get relearnFieldOpenSemester => '开课学期';

  @override
  String get relearnFieldHours => '学时';

  @override
  String get relearnFieldBestScore => '最好成绩';

  @override
  String get relearnFieldEnrolled => '是否报名';

  @override
  String get relearnFieldPaid => '是否缴费';

  @override
  String get relearnFieldSelected => '是否选课';

  @override
  String get gradeRankingDetailTab => '成绩明细';

  @override
  String get gradeRankingPointsTab => '附加分';

  @override
  String get gradeRankingReadFailed => '成绩排名明细读取失败，请重试';

  @override
  String get gradeRankingPointsReadFailed => '附加分读取失败，请重试';

  @override
  String get gradeRankingEmpty => '暂无排名明细';

  @override
  String get gradeRankingPointsEmpty => '暂无附加分记录';

  @override
  String get gradeRankingSearchHint => '搜索课程名称或编号';

  @override
  String get gradeRankingFieldFirstScore => '首次成绩';

  @override
  String get gradeRankingFieldParticipates => '是否参与';

  @override
  String get gradeRankingFieldExempt => '免修';

  @override
  String get gradeRankingFieldGroup => '选课组';

  @override
  String get gradeRankingFieldEffectiveScore => '参与计算分值';

  @override
  String get gradeRankingFieldRemark => '备注';

  @override
  String get gradeRankingFieldPoints => '附加分';

  @override
  String get gradeRankingDetailTitle => '排名课程详情';

  @override
  String get featureEntryStudentStatus => '学籍信息';

  @override
  String get featureEntryStatusAlerts => '预警与异动';

  @override
  String get studentRollReadFailed => '学籍信息读取失败，请重试';

  @override
  String get studentRollEmpty => '暂无学籍信息';

  @override
  String get studentRollFieldId => '学号';

  @override
  String get studentRollFieldName => '姓名';

  @override
  String get studentRollFieldGender => '性别';

  @override
  String get studentRollFieldDepartment => '院系';

  @override
  String get studentRollFieldMajor => '专业';

  @override
  String get studentRollFieldClass => '班级';

  @override
  String get studentRollFieldEthnicity => '民族';

  @override
  String get studentRollFieldBirthday => '出生日期';

  @override
  String get studentRollFieldIdNumber => '身份证件号';

  @override
  String get studentRollRevealSensitiveHint => '点击显示完整证件号';

  @override
  String get studentRollHideSensitiveHint => '点击隐藏证件号';

  @override
  String get statusAlertsWarningsTab => '学籍预警';

  @override
  String get statusAlertsAlienationsTab => '学籍异动';

  @override
  String get statusWarningsScopeCurrent => '当前预警';

  @override
  String get statusWarningsScopeAll => '全部预警';

  @override
  String get statusWarningsReadFailed => '学籍预警读取失败，请重试';

  @override
  String get statusWarningsEmpty => '暂无学籍预警';

  @override
  String get statusWarningFieldMajor => '上课专业';

  @override
  String get statusWarningFieldResult => '处理结果';

  @override
  String get statusWarningFieldTime => '预警时间';

  @override
  String get statusWarningFieldName => '预警名称';

  @override
  String get statusWarningDetailTitle => '学籍预警详情';

  @override
  String get statusAlienationsReadFailed => '学籍异动读取失败，请重试';

  @override
  String get statusAlienationsEmpty => '暂无学籍异动记录';

  @override
  String get statusAlienationFieldType => '异动类别';

  @override
  String get statusAlienationFieldState => '审核状态';

  @override
  String get statusAlienationFieldReason => '异动原因';

  @override
  String get statusAlienationFieldNewAcademy => '新学院';

  @override
  String get statusAlienationFieldNewMajor => '新专业';

  @override
  String get statusAlienationFieldNewClass => '新班级';

  @override
  String get statusAlienationFieldNewStatus => '新学籍';

  @override
  String get statusAlienationFieldNewInSchool => '新在校状态';

  @override
  String get statusAlienationFieldOldAcademy => '原学院';

  @override
  String get statusAlienationFieldOldMajor => '原专业';

  @override
  String get statusAlienationFieldOldClass => '原班级';

  @override
  String get statusAlienationFieldOldStatus => '原学籍';

  @override
  String get statusAlienationFieldOldInSchool => '原在校状态';

  @override
  String get statusAlienationDetailTitle => '学籍异动详情';

  @override
  String get featureEntryCultivatePlan => '培养方案';

  @override
  String get featureEntryAcademicProgress => '学业进度';

  @override
  String get featureEntrySyllabus => '教学进度';

  @override
  String get featureEntryTextbook => '教材查询';

  @override
  String get cultivateCoursesTab => '课程设置总表';

  @override
  String get cultivateOverviewTab => '培养目标与说明';

  @override
  String get cultivateCoursesReadFailed => '培养方案课程读取失败，请重试';

  @override
  String get cultivateOverviewReadFailed => '培养目标与说明读取失败，请重试';

  @override
  String get cultivateCoursesEmpty => '暂无培养方案课程';

  @override
  String get cultivateOverviewEmpty => '暂无培养目标与说明';

  @override
  String get cultivateTargetTitle => '培养目标';

  @override
  String get cultivateExplainTitle => '详细说明';

  @override
  String get cultivateCourseDetailTitle => '培养方案课程详情';

  @override
  String get cultivateFieldTotalHours => '总学时';

  @override
  String get cultivateFieldOpenSemester => '开设学期';

  @override
  String get cultivateHoursBreakdownTitle => '学时分类';

  @override
  String get academicProgressOverviewTab => '学习完成情况';

  @override
  String get academicProgressReadFailed => '学习完成情况读取失败，请重试';

  @override
  String get academicProgressEmpty => '暂无学习完成情况';

  @override
  String get academicProgressAllCategories => '全部';

  @override
  String get academicProgressEarnedCredits => '已修学分';

  @override
  String get academicProgressInProgressCredits => '正修读学分';

  @override
  String get syllabusReadFailed => '教学进度读取失败，请重试';

  @override
  String get syllabusEmpty => '暂无教学进度';

  @override
  String syllabusWeekTitleTemplate(int week) {
    return '第 $week 周';
  }

  @override
  String get textbookReadFailed => '教材信息读取失败，请重试';

  @override
  String get textbookEmpty => '暂无教材信息';

  @override
  String get textbookSearchHint => '搜索教材名、作者、出版社或 ISBN';

  @override
  String get textbookFilterCourse => '课程';

  @override
  String get textbookAllCourses => '全部课程';

  @override
  String get textbookFieldAuthor => '作者';

  @override
  String get textbookFieldPublisher => '出版社';

  @override
  String get textbookFieldIsbn => 'ISBN 书号';

  @override
  String get textbookFieldEdition => '版次';

  @override
  String get textbookFieldUnitPrice => '单价';

  @override
  String get textbookDetailTitle => '教材详情';

  @override
  String get featureEntryLabTimetable => '实验课表';

  @override
  String get featureEntryClassTimetable => '班级课表';

  @override
  String get featureEntryAnnouncement => '教务公告';

  @override
  String get featureWeekdayMon => '周一';

  @override
  String get featureWeekdayTue => '周二';

  @override
  String get featureWeekdayWed => '周三';

  @override
  String get featureWeekdayThu => '周四';

  @override
  String get featureWeekdayFri => '周五';

  @override
  String get featureWeekdaySat => '周六';

  @override
  String get featureWeekdaySun => '周日';

  @override
  String get featureWeekDefault => '当前周';

  @override
  String get featureTimeModeFilter => '时间模式';

  @override
  String get featureTimeModeDefault => '默认节次模式';

  @override
  String get featureWeekFilter => '教学周';

  @override
  String featureWeekOptionTemplate(String week) {
    return '第 $week 周';
  }

  @override
  String get featureFieldPeriods => '节次';

  @override
  String get featureFieldClassGroup => '课堂/班级';

  @override
  String get featureFieldTimeSpan => '上课时间';

  @override
  String get labTimetableReadFailed => '实验课表读取失败，请重试';

  @override
  String get labTimetableEmpty => '本周暂无实验课安排';

  @override
  String get labTimetableRemarkTitle => '备注';

  @override
  String get classTimetableReadFailed => '班级课表读取失败，请重试';

  @override
  String get classTimetableFilterAcademy => '上课院系';

  @override
  String get classTimetableFilterGrade => '上课年级';

  @override
  String get classTimetableFilterMajor => '上课专业';

  @override
  String get classTimetableFilterClass => '上课班级';

  @override
  String get classTimetableSelectHint => '请选择';

  @override
  String get classTimetablePromptBeforeQuery => '选好院系、年级、专业和班级后，点「查询」查看班级课表。';

  @override
  String get classTimetableEmpty => '本周暂无班级课程';

  @override
  String get announcementTabList => '教务公告';

  @override
  String get announcementTabSummary => '消息汇总';

  @override
  String get announcementsReadFailed => '教务公告读取失败，请重试';

  @override
  String get messageSummaryReadFailed => '消息汇总读取失败，请重试';

  @override
  String get announcementsEmpty => '暂无教务公告';

  @override
  String get messageSummaryEmpty => '暂无消息汇总';

  @override
  String get announcementBadgePinned => '置顶';

  @override
  String get announcementBadgeUnread => '未读';

  @override
  String get announcementFieldCategory => '公告类别';

  @override
  String get announcementFieldPublisher => '发布人';

  @override
  String get announcementFieldPublishedAt => '发布时间';

  @override
  String get announcementFieldValidity => '有效期';

  @override
  String get announcementFieldAttachment => '附件';

  @override
  String get announcementDetailTitle => '公告详情';

  @override
  String get messageSummaryPending => '待处理消息';

  @override
  String get messageSummaryUnread => '未读消息';

  @override
  String get messageSummaryRead => '已读消息';

  @override
  String get messageSummaryUnreadNotices => '未读通知数';

  @override
  String get messageSummaryUnreadAnnouncements => '未读公告数';

  @override
  String get messageSummaryWarnings => '学籍预警数';

  @override
  String get settingsEntryWidgets => '桌面小组件';

  @override
  String get widgetSettingsTitle => '桌面小组件';

  @override
  String get widgetSettingsRefreshAction => '刷新列表';

  @override
  String get widgetSettingsSyncNowAction => '立即同步桌面数据';

  @override
  String get widgetSettingsSyncedToast => '已刷新桌面小组件数据';

  @override
  String get widgetSettingsSyncFailedToast => '桌面小组件同步失败，请稍后重试';

  @override
  String get widgetSettingsActiveSection => '已添加到桌面';

  @override
  String get widgetSettingsActiveEmptyTitle => '桌面还没有添加小组件';

  @override
  String get widgetSettingsActiveEmptyDesc =>
      '点击下方模板一键添加到桌面，或在系统桌面长按空白处添加「湖应通」小组件。';

  @override
  String get widgetSettingsLoadFailed => '未能读取桌面小组件列表';

  @override
  String get widgetSettingsRetryAction => '重试';

  @override
  String get widgetSettingsTemplatesSection => '小组件样式与模板';

  @override
  String get widgetSettingsFooterHint =>
      '可在「设置 → 桌面小组件」随时自定义每个小组件的外观与快捷槽，保存后立即生效。';

  @override
  String get widgetKindNextCourseTitle => '下一节课程';

  @override
  String get widgetKindNextCourseSize => '2×2';

  @override
  String get widgetKindNextCourseDesc => '智能切换上课倒计时、放学明日预告、待办角标与情景贴图';

  @override
  String get widgetKindTodayHubTitle => '今日融合看板';

  @override
  String get widgetKindTodayHubSize => '4×2';

  @override
  String get widgetKindTodayHubDesc => '左栏展示今日课程卡片，右上直勾日程与作业 DDL，右下自定义双快捷入口';

  @override
  String get widgetKindWeekGridTitle => '全局周课表';

  @override
  String get widgetKindWeekGridSize => '4×4';

  @override
  String get widgetKindWeekGridDesc => '整周课程网格，支持桌面离线翻周、5/7 天切换与透明壁纸融合';

  @override
  String get widgetTemplatePreviewAction => '预览与定制';

  @override
  String get widgetPinToDesktopAction => '添加到桌面';

  @override
  String get widgetPinRequestedToast => '已请求系统添加到桌面';

  @override
  String get widgetPinUnsupportedToast => '当前桌面不支持一键固定，请在桌面长按空白处手动添加小组件';

  @override
  String get widgetPinFailedToast => '添加到桌面失败，请重试';

  @override
  String widgetInstanceTitleTemplate(String kind, int id) {
    return '$kind #$id';
  }

  @override
  String widgetInstanceMetaTemplate(String art, String background) {
    return '$art · $background';
  }

  @override
  String widgetInstanceGridMetaTemplate(String days, String background) {
    return '$days · $background';
  }

  @override
  String get widgetEditorTitle => '小组件自定义';

  @override
  String get widgetEditorPreviewTitle => '实时预览';

  @override
  String get widgetEditorPreviewOnlyHint => '当前为模板预览模式，添加到桌面后可独立保存每个实例的外观设置。';

  @override
  String get widgetEditorSaveAction => '保存并应用';

  @override
  String get widgetEditorSavingAction => '正在应用…';

  @override
  String get widgetEditorSavedToast => '已应用到桌面小组件';

  @override
  String get widgetEditorSaveFailedToast => '保存小组件设置失败，请重试';

  @override
  String get widgetEditorResetAction => '恢复默认';

  @override
  String get widgetEditorResetToast => '已恢复默认样式，记得保存应用';

  @override
  String get widgetEditorArtSection => '情景贴图风格';

  @override
  String get widgetEditorArtClay => '3D 黏土';

  @override
  String get widgetEditorArtSticker => '潮玩贴纸';

  @override
  String get widgetEditorArtNone => '隐藏贴图';

  @override
  String get widgetEditorArtSceneHint => '预览情景';

  @override
  String get widgetEditorSceneInClass => '上课中';

  @override
  String get widgetEditorSceneMorning => '早八出发';

  @override
  String get widgetEditorSceneFreeDay => '无课放松';

  @override
  String get widgetEditorSceneNight => '晚间预告';

  @override
  String get widgetEditorBackgroundSection => '卡片背景';

  @override
  String get widgetEditorBgTheme => '跟随主题';

  @override
  String get widgetEditorBgColor => '纯色';

  @override
  String get widgetEditorBgImage => '相册图片';

  @override
  String get widgetEditorPickColorLabel => '背景纯色';

  @override
  String get widgetEditorCustomColorAction => '自定义颜色';

  @override
  String get widgetEditorPickImageAction => '从相册选择图片';

  @override
  String get widgetEditorReplaceImageAction => '更换背景图片';

  @override
  String get widgetEditorClearImageAction => '清除背景图';

  @override
  String get widgetEditorImageSelectedHint => '已设置自定义背景图';

  @override
  String get widgetEditorImageEmptyHint => '尚未选择背景图，点击下方从相册选取';

  @override
  String get widgetEditorImagePreviewOnlyHint => '先将小组件添加到桌面，即可从相册选取专属背景图';

  @override
  String get widgetEditorImagePickedToast => '背景图已更新到桌面';

  @override
  String get widgetEditorImageClearedToast => '已清除自定义背景图';

  @override
  String get widgetEditorImageFailedToast => '处理背景图片失败，请重试';

  @override
  String get widgetEditorAppearanceSection => '透明、圆角与字号';

  @override
  String get widgetEditorAlphaLabel => '背景不透明度';

  @override
  String get widgetEditorScrimLabel => '可读性遮罩';

  @override
  String get widgetEditorCornerLabel => '卡片圆角';

  @override
  String get widgetEditorFontScaleLabel => '字体大小';

  @override
  String widgetEditorPercentTemplate(int percent) {
    return '$percent%';
  }

  @override
  String widgetEditorDpTemplate(int dp) {
    return '$dp dp';
  }

  @override
  String get widgetEditorTextColorLabel => '文字颜色';

  @override
  String get widgetEditorTextColorAuto => '自动对比色';

  @override
  String get widgetEditorTextColorWhite => '纯白';

  @override
  String get widgetEditorTextColorDark => '深炭黑';

  @override
  String get widgetEditorTextColorWarm => '暖米白';

  @override
  String get widgetEditorTextColorAccent => '主题主色';

  @override
  String get widgetEditorShortcutsSection => '右下快捷入口（2 槽位）';

  @override
  String get widgetEditorShortcutSlot1 => '快捷槽 1';

  @override
  String get widgetEditorShortcutSlot2 => '快捷槽 2';

  @override
  String get widgetEditorShortcutEmpty => '留空（显示 + 号）';

  @override
  String widgetEditorShortcutPickerTitleTemplate(int slot) {
    return '选择快捷槽 $slot 功能';
  }

  @override
  String get widgetEditorGridSection => '周课表显示';

  @override
  String get widgetEditorShowWeekendTitle => '显示周末（7 天视图）';

  @override
  String get widgetEditorShowWeekendSubtitle => '关闭为仅显示周一至周五（5 天）';

  @override
  String get widgetEditorDaysFive => '5 天视图';

  @override
  String get widgetEditorDaysSeven => '7 天视图';

  @override
  String get widgetEditorDaysAuto => '智能 5/7 天';

  @override
  String get widgetShortcutClassroom => '空教室';

  @override
  String get widgetShortcutAi => 'AI 助手';

  @override
  String get widgetShortcutQuickSchedule => '快录日程';

  @override
  String get widgetShortcutHomework => '作业';

  @override
  String get widgetShortcutGrades => '成绩';

  @override
  String get widgetShortcutCultivatePlan => '培养方案';

  @override
  String get widgetShortcutAnnouncement => '站内通知';

  @override
  String get widgetShortcutLibrary => '图书馆';

  @override
  String get widgetShortcutTimetable => '课表';

  @override
  String get widgetShortcutNightCheckin => '晚归打卡';

  @override
  String get widgetPreviewStatusUpcoming => '距上课 15 分钟';

  @override
  String get widgetPreviewSampleCourse1 => '高等数学 A';

  @override
  String get widgetPreviewSampleCourse1Meta => '08:00–09:40 · 教二 301';

  @override
  String get widgetPreviewSampleCourse2 => '大学英语';

  @override
  String get widgetPreviewSampleCourse2Meta => '10:00–11:40 · 外语楼 204';

  @override
  String get widgetPreviewSampleCourse3 => '数据结构';

  @override
  String get widgetPreviewSampleCourse3Meta => '14:00–15:40 · 实验楼 402';

  @override
  String get widgetPreviewSampleTodo1 => '提交实验报告';

  @override
  String get widgetPreviewSampleTodo1Meta => '18:00';

  @override
  String get widgetPreviewSampleTodo2 => '高数第三章作业';

  @override
  String get widgetPreviewSampleTodo2Meta => '明日截止';

  @override
  String get widgetPreviewHubCoursesTitle => '今日课程';

  @override
  String get widgetPreviewHubTodosTitle => '待办与作业 (2)';

  @override
  String widgetPreviewWeekHeaderTemplate(int week) {
    return '第 $week 周';
  }

  @override
  String get widgetPreviewWeekdayMon => '一';

  @override
  String get widgetPreviewWeekdayTue => '二';

  @override
  String get widgetPreviewWeekdayWed => '三';

  @override
  String get widgetPreviewWeekdayThu => '四';

  @override
  String get widgetPreviewWeekdayFri => '五';

  @override
  String get widgetPreviewWeekdaySat => '六';

  @override
  String get widgetPreviewWeekdaySun => '日';

  @override
  String aiHubThinkingDurationLive(String seconds) {
    return '正在思考 ${seconds}s';
  }

  @override
  String aiHubThinkingDurationDone(String seconds) {
    return '已思考 $seconds 秒';
  }

  @override
  String aiHubToolsCompleted(int count) {
    return '已调用 $count 项能力';
  }

  @override
  String get aiHubToolDetailsTitle => '工具调用明细';

  @override
  String get aiHubContinueGenerate => '继续生成';

  @override
  String get aiHubStreamInterrupted => '连接中断，已保留已生成内容';

  @override
  String get aiHubCopyPlainText => '复制纯文本';

  @override
  String get aiHubCopyMarkdown => '复制 Markdown';

  @override
  String get aiHubRegenerateAction => '重新生成';

  @override
  String get aiFileUploading => '解析中…';

  @override
  String get aiFileUploadFailed => '解析失败，点击重试';

  @override
  String get aiHubVoiceCancelAction => '取消语音录入';

  @override
  String get aiHubVoiceConfirmAction => '填入输入框';

  @override
  String get aiHubVoiceDictatingHint => '正在聆听，请说话…';
}
