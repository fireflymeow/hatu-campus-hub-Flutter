import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('zh')];

  /// No description provided for @gradeReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'成绩没同步上'**
  String get gradeReadFailed;

  /// No description provided for @noticeReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'通知没同步上'**
  String get noticeReadFailed;

  /// No description provided for @planReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'执行计划没同步上'**
  String get planReadFailed;

  /// No description provided for @noticeUntitled.
  ///
  /// In zh, this message translates to:
  /// **'无标题通知'**
  String get noticeUntitled;

  /// No description provided for @settingsAboutVersionUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'现在读不到版本号'**
  String get settingsAboutVersionUnavailable;

  /// No description provided for @settingsAccountSessionNotSaved.
  ///
  /// In zh, this message translates to:
  /// **'登录状态未保存'**
  String get settingsAccountSessionNotSaved;

  /// No description provided for @accountPluginSyncHint.
  ///
  /// In zh, this message translates to:
  /// **'登录后同步{name}课程和作业'**
  String accountPluginSyncHint(String name);

  /// No description provided for @appearanceGridAnimSharedAxisDesc.
  ///
  /// In zh, this message translates to:
  /// **'横向平稳滑动并柔和淡入淡出'**
  String get appearanceGridAnimSharedAxisDesc;

  /// No description provided for @settingsAppearanceMode.
  ///
  /// In zh, this message translates to:
  /// **'明暗模式'**
  String get settingsAppearanceMode;

  /// No description provided for @settingsAppearanceSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get settingsAppearanceSystem;

  /// No description provided for @settingsAppearanceLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get settingsAppearanceLight;

  /// No description provided for @settingsAppearanceDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get settingsAppearanceDark;

  /// No description provided for @settingsAppearancePureBlack.
  ///
  /// In zh, this message translates to:
  /// **'纯黑背景'**
  String get settingsAppearancePureBlack;

  /// No description provided for @settingsAppearanceSeed.
  ///
  /// In zh, this message translates to:
  /// **'主题色'**
  String get settingsAppearanceSeed;

  /// No description provided for @settingsAppearanceStyle.
  ///
  /// In zh, this message translates to:
  /// **'色彩风格'**
  String get settingsAppearanceStyle;

  /// No description provided for @settingsAppearanceVivid.
  ///
  /// In zh, this message translates to:
  /// **'鲜明'**
  String get settingsAppearanceVivid;

  /// No description provided for @settingsAppearanceTinted.
  ///
  /// In zh, this message translates to:
  /// **'染色'**
  String get settingsAppearanceTinted;

  /// No description provided for @settingsAppearanceSoft.
  ///
  /// In zh, this message translates to:
  /// **'柔和'**
  String get settingsAppearanceSoft;

  /// No description provided for @settingsAppearanceMonochrome.
  ///
  /// In zh, this message translates to:
  /// **'单色'**
  String get settingsAppearanceMonochrome;

  /// No description provided for @settingsAppearanceLiquidGlass.
  ///
  /// In zh, this message translates to:
  /// **'液态玻璃'**
  String get settingsAppearanceLiquidGlass;

  /// No description provided for @settingsAppearanceGlassNone.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get settingsAppearanceGlassNone;

  /// No description provided for @settingsAppearanceGlassStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get settingsAppearanceGlassStandard;

  /// No description provided for @settingsAppearanceGlassUltra.
  ///
  /// In zh, this message translates to:
  /// **'增强'**
  String get settingsAppearanceGlassUltra;

  /// No description provided for @settingsAppearanceTabAnimation.
  ///
  /// In zh, this message translates to:
  /// **'页面切换动画'**
  String get settingsAppearanceTabAnimation;

  /// No description provided for @settingsAppearanceTabSlide.
  ///
  /// In zh, this message translates to:
  /// **'滑动'**
  String get settingsAppearanceTabSlide;

  /// No description provided for @settingsAppearanceTabFade.
  ///
  /// In zh, this message translates to:
  /// **'淡入淡出'**
  String get settingsAppearanceTabFade;

  /// No description provided for @settingsAppearanceTextScale.
  ///
  /// In zh, this message translates to:
  /// **'字号'**
  String get settingsAppearanceTextScale;

  /// No description provided for @settingsAppearanceScalePercent.
  ///
  /// In zh, this message translates to:
  /// **'{percent}%'**
  String settingsAppearanceScalePercent(int percent);

  /// No description provided for @settingsAppearanceLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取显示设置，当前使用默认外观。'**
  String get settingsAppearanceLoadFailed;

  /// No description provided for @settingsAppearanceRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get settingsAppearanceRetry;

  /// No description provided for @settingsAppearanceSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'显示设置未保存，请重新选择。'**
  String get settingsAppearanceSaveFailed;

  /// prism_ui UiLocalizations.back
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get uiBack;

  /// prism_ui UiLocalizations.cancel
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get uiCancel;

  /// prism_ui UiLocalizations.clearSearch
  ///
  /// In zh, this message translates to:
  /// **'清除搜索'**
  String get uiClearSearch;

  /// prism_ui UiLocalizations.close
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get uiClose;

  /// prism_ui UiLocalizations.copy
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get uiCopy;

  /// prism_ui UiLocalizations.cut
  ///
  /// In zh, this message translates to:
  /// **'剪切'**
  String get uiCut;

  /// prism_ui UiLocalizations.dialog
  ///
  /// In zh, this message translates to:
  /// **'对话框'**
  String get uiDialog;

  /// prism_ui UiLocalizations.hidePassword
  ///
  /// In zh, this message translates to:
  /// **'隐藏密码'**
  String get uiHidePassword;

  /// prism_ui UiLocalizations.more
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get uiMore;

  /// prism_ui UiLocalizations.noSearchResults
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的结果'**
  String get uiNoSearchResults;

  /// prism_ui UiLocalizations.paste
  ///
  /// In zh, this message translates to:
  /// **'粘贴'**
  String get uiPaste;

  /// prism_ui UiLocalizations.reset
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get uiReset;

  /// prism_ui UiLocalizations.search
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get uiSearch;

  /// prism_ui UiLocalizations.select
  ///
  /// In zh, this message translates to:
  /// **'选中'**
  String get uiSelect;

  /// prism_ui UiLocalizations.selectAll
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get uiSelectAll;

  /// prism_ui UiLocalizations.showLess
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get uiShowLess;

  /// prism_ui UiLocalizations.showMore
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get uiShowMore;

  /// prism_ui UiLocalizations.showPassword
  ///
  /// In zh, this message translates to:
  /// **'显示密码'**
  String get uiShowPassword;

  /// prism_ui UiLocalizations.sort
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get uiSort;

  /// prism_ui UiLocalizations.submit
  ///
  /// In zh, this message translates to:
  /// **'提交'**
  String get uiSubmit;

  /// strings.xml · app_name · ===== 既有键：值不得改动（A 侧既有引用） =====
  ///
  /// In zh, this message translates to:
  /// **'湖应通'**
  String get appName;

  /// strings.xml · action_confirm · common：跨模块通用动作与兜底
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get actionConfirm;

  /// strings_common.xml · common_error_retry · common：通用兜底
  ///
  /// In zh, this message translates to:
  /// **'刚才那一下没完成，再试一次。'**
  String get commonErrorRetry;

  /// strings_common.xml · school_error_session_expired · school：教务接口异常（core/data）
  ///
  /// In zh, this message translates to:
  /// **'教务会话已失效，请重新登录'**
  String get schoolErrorSessionExpired;

  /// strings_common.xml · school_error_login_captcha · school：教务接口异常（core/data）
  ///
  /// In zh, this message translates to:
  /// **'请完成验证码后重新登录'**
  String get schoolErrorLoginCaptcha;

  /// strings_common.xml · school_error_login_failed · school：教务接口异常（core/data）
  ///
  /// In zh, this message translates to:
  /// **'登录未成功，请检查账号和密码'**
  String get schoolErrorLoginFailed;

  /// strings_common.xml · school_error_rate_limited · school：教务接口异常（core/data）
  ///
  /// In zh, this message translates to:
  /// **'教务这会儿太忙，等会儿再来。'**
  String get schoolErrorRateLimited;

  /// strings_common.xml · school_error_network · school：教务接口异常（core/data）
  ///
  /// In zh, this message translates to:
  /// **'教务那边连不上。先看看网络，再试一次。'**
  String get schoolErrorNetwork;

  /// strings_core.xml · core_action_cancel · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get coreActionCancel;

  /// strings_core.xml · core_action_save · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get coreActionSave;

  /// strings_core.xml · core_action_dont_save · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'不保存'**
  String get coreActionDontSave;

  /// strings_core.xml · core_action_got_it · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'知道了'**
  String get coreActionGotIt;

  /// strings_core.xml · core_action_relogin · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'重新登录'**
  String get coreActionRelogin;

  /// strings_core.xml · core_weekday_short_1 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'一'**
  String get coreWeekdayShort1;

  /// strings_core.xml · core_weekday_short_2 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'二'**
  String get coreWeekdayShort2;

  /// strings_core.xml · core_weekday_short_3 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'三'**
  String get coreWeekdayShort3;

  /// strings_core.xml · core_weekday_short_4 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'四'**
  String get coreWeekdayShort4;

  /// strings_core.xml · core_weekday_short_5 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'五'**
  String get coreWeekdayShort5;

  /// strings_core.xml · core_weekday_short_6 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'六'**
  String get coreWeekdayShort6;

  /// strings_core.xml · core_weekday_short_7 · core：通用操作
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get coreWeekdayShort7;

  /// strings_core.xml · core_tab_timetable · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'课表'**
  String get coreTabTimetable;

  /// strings_core.xml · core_tab_schedule · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'日程'**
  String get coreTabSchedule;

  /// strings_core.xml · core_tab_homework · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get coreTabHomework;

  /// strings_core.xml · core_tab_profile · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'我的'**
  String get coreTabProfile;

  /// strings_core.xml · core_save_credentials_title · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'保存账号密码？'**
  String get coreSaveCredentialsTitle;

  /// strings_core.xml · core_save_credentials_body · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'保存后可自动更新课表与成绩；密码使用本机硬件密钥加密，不会上传或写入日志。不保存则下次打开需重新登录。'**
  String get coreSaveCredentialsBody;

  /// 教务保存密码询问的 debug 版说明
  ///
  /// In zh, this message translates to:
  /// **'保存后可自动更新课表与成绩。密码优先使用本机硬件密钥加密，设备不支持时，debug 版改用软件加密。密码不会上传或写入日志。不保存则下次打开需重新登录。'**
  String get coreSaveCredentialsDebugBody;

  /// No description provided for @coreCredentialsNotClearedTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录信息未清除'**
  String get coreCredentialsNotClearedTitle;

  /// strings_core.xml · core_credentials_not_saved_title · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'密码未保存'**
  String get coreCredentialsNotSavedTitle;

  /// strings_core.xml · core_logout_confirm · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'确认退出'**
  String get coreLogoutConfirm;

  /// strings_core.xml · core_logout_body · core：App 外壳、底栏与弹窗
  ///
  /// In zh, this message translates to:
  /// **'退出后清除本账号的登录凭据、课表缓存和个人资料。'**
  String get coreLogoutBody;

  /// strings_core.xml · core_profile_logged_out · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get coreProfileLoggedOut;

  /// strings_core.xml · core_profile_logged_out_hint · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'登录后读取课表与个人资料'**
  String get coreProfileLoggedOutHint;

  /// strings_core.xml · core_profile_title · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'个人资料'**
  String get coreProfileTitle;

  /// strings_core.xml · core_profile_field_account · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'学号'**
  String get coreProfileFieldAccount;

  /// strings_core.xml · core_profile_field_department · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'院系'**
  String get coreProfileFieldDepartment;

  /// strings_core.xml · core_profile_field_major · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'专业'**
  String get coreProfileFieldMajor;

  /// strings_core.xml · core_profile_field_class · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'班级'**
  String get coreProfileFieldClass;

  /// strings_core.xml · core_profile_field_enrollment_year · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'入学年份'**
  String get coreProfileFieldEnrollmentYear;

  /// strings_core.xml · core_profile_field_birthday · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'生日'**
  String get coreProfileFieldBirthday;

  /// strings_core.xml · core_profile_field_missing · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'未提供'**
  String get coreProfileFieldMissing;

  /// strings_core.xml · core_profile_login · core：「我的」页
  ///
  /// In zh, this message translates to:
  /// **'登录'**
  String get coreProfileLogin;

  /// strings_core.xml · core_sync_running · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'正在同步'**
  String get coreSyncRunning;

  /// strings_core.xml · core_sync_explanation_title · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'同步说明'**
  String get coreSyncExplanationTitle;

  /// strings_core.xml · core_sync_failed_template · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'同步失败：{arg1}'**
  String coreSyncFailedTemplate(String arg1);

  /// strings_core.xml · core_sync_continue · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'继续同步'**
  String get coreSyncContinue;

  /// strings_core.xml · core_sync_error_description · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'没同步上'**
  String get coreSyncErrorDescription;

  /// No description provided for @coreSyncErrorRetrySemantics.
  ///
  /// In zh, this message translates to:
  /// **'再同步一次'**
  String get coreSyncErrorRetrySemantics;

  /// strings_core.xml · core_sync_warning_description · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'登录已失效，查看说明'**
  String get coreSyncWarningDescription;

  /// strings_core.xml · core_sync_warning_session_expired · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'登录已失效：当前没有有效登录会话，请重新登录。'**
  String get coreSyncWarningSessionExpired;

  /// strings_core.xml · core_header_source_cache · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'离线缓存'**
  String get coreHeaderSourceCache;

  /// strings_core.xml · core_header_source_cache_short · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'缓存'**
  String get coreHeaderSourceCacheShort;

  /// strings_core.xml · core_header_source_read · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'最近读取'**
  String get coreHeaderSourceRead;

  /// strings_core.xml · core_header_source_sync · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'最近同步'**
  String get coreHeaderSourceSync;

  /// strings_core.xml · core_header_source_sync_short · core：同步按钮与页头元信息
  ///
  /// In zh, this message translates to:
  /// **'同步'**
  String get coreHeaderSourceSyncShort;

  /// strings_core.xml · core_homework_title · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get coreHomeworkTitle;

  /// strings_core.xml · core_homework_view_course · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'按课程'**
  String get coreHomeworkViewCourse;

  /// strings_core.xml · core_homework_view_todo · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'未完成'**
  String get coreHomeworkViewTodo;

  /// strings_core.xml · core_homework_sync_failed · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'未能同步'**
  String get coreHomeworkSyncFailed;

  /// strings_core.xml · core_homework_no_todo · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'暂无未完成'**
  String get coreHomeworkNoTodo;

  /// strings_core.xml · core_homework_todo_count_template · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'{arg1} 项待完成'**
  String coreHomeworkTodoCountTemplate(int arg1);

  /// strings_core.xml · core_homework_ityxb_save_title · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'保存账密以便自动续期？'**
  String get coreHomeworkItyxbSaveTitle;

  /// strings_core.xml · core_homework_ityxb_save_body · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'传智的登录状态会过期。存好账号密码后，过期了会自动重新登录。密码会加密存在这台手机上，不会上传，也不会写进日志。'**
  String get coreHomeworkItyxbSaveBody;

  /// 传智保存密码询问的 debug 版说明
  ///
  /// In zh, this message translates to:
  /// **'传智 cookie 会过期且服务端不再续期，存下账密才能在过期后自动重新登录。密码优先使用本机硬件密钥加密，设备不支持时，debug 版改用软件加密。密码不会上传或写入日志。'**
  String get coreHomeworkItyxbSaveDebugBody;

  /// strings_core.xml · core_homework_ityxb_account · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'手机号 / 账号'**
  String get coreHomeworkItyxbAccount;

  /// strings_core.xml · core_homework_ityxb_password · core：作业页公共部分
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get coreHomeworkItyxbPassword;

  /// strings_core.xml · core_error_sync_failed · core：FeatureError 映射（core/model/FeatureError.kt）
  ///
  /// In zh, this message translates to:
  /// **'没同步上'**
  String get coreErrorSyncFailed;

  /// strings_core.xml · core_school_error_incomplete · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'教务返回的数据不完整，请重新同步'**
  String get coreSchoolErrorIncomplete;

  /// strings_core.xml · core_school_error_unavailable · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'教务系统这会儿不可用，等会儿再来。'**
  String get coreSchoolErrorUnavailable;

  /// strings_core.xml · core_school_error_profile_mismatch · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'个人资料账号不匹配'**
  String get coreSchoolErrorProfileMismatch;

  /// strings_core.xml · core_school_error_login_no_session · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'登录响应缺少会话'**
  String get coreSchoolErrorLoginNoSession;

  /// strings_core.xml · core_school_error_students_only · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'目前仅支持学生账号'**
  String get coreSchoolErrorStudentsOnly;

  /// strings_core.xml · core_semester_error_partial_template · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'{arg1} 周的课表没更新上，其他周已保存。等会儿再同步一次。'**
  String coreSemesterErrorPartialTemplate(int arg1);

  /// strings_core.xml · core_semester_error_timeout_template · core：教务接口与整学期导入（core/data）
  ///
  /// In zh, this message translates to:
  /// **'更新超过 {arg1} 秒，已保留完成的课表。等会儿再同步一次。'**
  String coreSemesterErrorTimeoutTemplate(int arg1);

  /// strings_core.xml · core_password_protection_strongbox · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'密码：StrongBox 独立安全芯片保护'**
  String get corePasswordProtectionStrongbox;

  /// strings_core.xml · core_password_protection_tee · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'密码：TEE 硬件安全区保护'**
  String get corePasswordProtectionTee;

  /// strings_core.xml · core_password_protection_legacy_hardware · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'密码：硬件密钥保护，系统无法区分 TEE / StrongBox'**
  String get corePasswordProtectionLegacyHardware;

  /// strings_core.xml · core_password_protection_software · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'仅软件 Keystore，不保存密码；会话仍加密保存'**
  String get corePasswordProtectionSoftware;

  /// debug 版的本机软件加密保护级别
  ///
  /// In zh, this message translates to:
  /// **'软件加密（仅 debug 版）'**
  String get coreProtectionDebugSoftware;

  /// strings_core.xml · core_password_protection_unavailable · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'硬件密钥不可用，不保存密码；请重新输入密码'**
  String get corePasswordProtectionUnavailable;

  /// strings_core.xml · core_session_protection_not_saved · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'登录状态还没存好'**
  String get coreSessionProtectionNotSaved;

  /// strings_core.xml · core_session_protection_strongbox · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话：StrongBox 独立安全芯片保护'**
  String get coreSessionProtectionStrongbox;

  /// strings_core.xml · core_session_protection_tee · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话：TEE 硬件密钥保护'**
  String get coreSessionProtectionTee;

  /// strings_core.xml · core_session_protection_software · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话：系统软件密钥加密，无硬件保护'**
  String get coreSessionProtectionSoftware;

  /// strings_core.xml · core_session_protection_unverified · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话：系统密钥加密，具体硬件级别无法核实'**
  String get coreSessionProtectionUnverified;

  /// strings_core.xml · core_session_protection_hardware_unverified · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话：硬件密钥保护，具体级别无法核实'**
  String get coreSessionProtectionHardwareUnverified;

  /// strings_core.xml · core_session_protection_unavailable · core：本机密钥保护说明（core/security）
  ///
  /// In zh, this message translates to:
  /// **'会话保护状态不可用'**
  String get coreSessionProtectionUnavailable;

  /// strings_core.xml · app_sync_restore_failed · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'本地资料没恢复好。再试一次。'**
  String get appSyncRestoreFailed;

  /// strings_core.xml · app_sync_error_session_expired · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'登录已失效'**
  String get appSyncErrorSessionExpired;

  /// strings_core.xml · app_sync_running · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'正在同步课表'**
  String get appSyncRunning;

  /// strings_core.xml · app_sync_progress_template · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'正在同步课表 {arg1}/{arg2}'**
  String appSyncProgressTemplate(int arg1, int arg2);

  /// No description provided for @appCredentialsClearFailed.
  ///
  /// In zh, this message translates to:
  /// **'本机已保存的登录信息未能清除，下次打开可能仍会自动登录。'**
  String get appCredentialsClearFailed;

  /// strings_core.xml · app_credentials_save_failed · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'本机无法安全保存密码，下次打开需重新登录'**
  String get appCredentialsSaveFailed;

  /// strings_core.xml · app_logout_cleanup_failed · app：AppViewModel 的同步状态与借用校验
  ///
  /// In zh, this message translates to:
  /// **'账号已退出，但这台手机上的资料还没清完。再退出一次试试。'**
  String get appLogoutCleanupFailed;

  /// strings_core.xml · settings_title · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// strings_core.xml · settings_entry_reminders · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'课程提醒'**
  String get settingsEntryReminders;

  /// 设置页诊断报告导出入口
  ///
  /// In zh, this message translates to:
  /// **'导出诊断报告'**
  String get settingsDiagnosticReportTitle;

  /// 诊断报告导出确认弹窗标题
  ///
  /// In zh, this message translates to:
  /// **'导出诊断报告？'**
  String get settingsDiagnosticReportConfirmTitle;

  /// 诊断报告导出确认弹窗正文
  ///
  /// In zh, this message translates to:
  /// **'报告仅包含应用版本、设备型号与系统版本、插件套组数量与开关状态、账号登录布尔状态、AI 配置状态、提醒权限状态，以及最近已脱敏的错误摘要。已自动剔除学号、姓名、密码、Cookie、Token 与 API Key 等个人隐私。'**
  String get settingsDiagnosticReportConfirmBody;

  /// 诊断报告导出确认按钮
  ///
  /// In zh, this message translates to:
  /// **'导出'**
  String get settingsDiagnosticReportExport;

  /// 诊断报告导出失败通用提示
  ///
  /// In zh, this message translates to:
  /// **'暂时无法导出诊断报告，请稍后再试'**
  String get settingsDiagnosticReportFailed;

  /// strings_core.xml · settings_logout_notice · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'退出登录会删除本机保存的登录状态、课表缓存与个人资料。'**
  String get settingsLogoutNotice;

  /// strings_core.xml · settings_about_title · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get settingsAboutTitle;

  /// No description provided for @settingsAboutVersionBuild.
  ///
  /// In zh, this message translates to:
  /// **'{version} ({build})'**
  String settingsAboutVersionBuild(String version, String build);

  /// No description provided for @settingsAboutGplPill.
  ///
  /// In zh, this message translates to:
  /// **'GPL-3.0 开源'**
  String get settingsAboutGplPill;

  /// strings_core.xml · settings_about_source · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'湖南应用技术学院 · 数据来源：学校移动教务系统'**
  String get settingsAboutSource;

  /// strings_core.xml · settings_about_privacy_title · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'隐私与数据说明'**
  String get settingsAboutPrivacyTitle;

  /// strings_core.xml · settings_about_feedback · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'试用反馈请提供应用版本、操作步骤及错误提示；截图请遮盖学号、姓名等个人信息。'**
  String get settingsAboutFeedback;

  /// No description provided for @settingsAboutWhatTitle.
  ///
  /// In zh, this message translates to:
  /// **'特性'**
  String get settingsAboutWhatTitle;

  /// No description provided for @settingsAboutFeaturePluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件化空白容器'**
  String get settingsAboutFeaturePluginsTitle;

  /// No description provided for @settingsAboutFeaturePluginsBody.
  ///
  /// In zh, this message translates to:
  /// **'功能页与数据源由已安装套组提供，可逐项开关'**
  String get settingsAboutFeaturePluginsBody;

  /// No description provided for @settingsAboutFeatureCanvasTitle.
  ///
  /// In zh, this message translates to:
  /// **'全自绘界面'**
  String get settingsAboutFeatureCanvasTitle;

  /// No description provided for @settingsAboutFeatureCanvasBody.
  ///
  /// In zh, this message translates to:
  /// **'控件、图标与动效自绘，深浅双色同一套语言'**
  String get settingsAboutFeatureCanvasBody;

  /// No description provided for @settingsAboutFeatureAiTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 只读助手'**
  String get settingsAboutFeatureAiTitle;

  /// No description provided for @settingsAboutFeatureAiBody.
  ///
  /// In zh, this message translates to:
  /// **'支持校园查询与日程管理，受控操作按助手权限设置审批'**
  String get settingsAboutFeatureAiBody;

  /// No description provided for @settingsAboutFeatureFooter.
  ///
  /// In zh, this message translates to:
  /// **'无自建后端：查询直接连接学校与相关平台系统。'**
  String get settingsAboutFeatureFooter;

  /// No description provided for @settingsAboutPrivacyLocalTitle.
  ///
  /// In zh, this message translates to:
  /// **'只保存在本机'**
  String get settingsAboutPrivacyLocalTitle;

  /// No description provided for @settingsAboutPrivacyLocalBody.
  ///
  /// In zh, this message translates to:
  /// **'资料、课表和查询缓存保存在本机应用私有空间'**
  String get settingsAboutPrivacyLocalBody;

  /// No description provided for @settingsAboutPrivacyNoServerTitle.
  ///
  /// In zh, this message translates to:
  /// **'无自建服务器'**
  String get settingsAboutPrivacyNoServerTitle;

  /// No description provided for @settingsAboutPrivacyNoServerBody.
  ///
  /// In zh, this message translates to:
  /// **'不上传自建服务器，也不随系统备份迁移'**
  String get settingsAboutPrivacyNoServerBody;

  /// No description provided for @settingsAboutPrivacyRealtimeTitle.
  ///
  /// In zh, this message translates to:
  /// **'按需实时查询'**
  String get settingsAboutPrivacyRealtimeTitle;

  /// No description provided for @settingsAboutPrivacyRealtimeBody.
  ///
  /// In zh, this message translates to:
  /// **'空闲教室仅实时查询；通知展开不会标记学校消息已读'**
  String get settingsAboutPrivacyRealtimeBody;

  /// No description provided for @settingsAboutSupportTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本与支持'**
  String get settingsAboutSupportTitle;

  /// No description provided for @settingsAboutUpdateTitle.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get settingsAboutUpdateTitle;

  /// No description provided for @settingsAboutUpdateIdleBody.
  ///
  /// In zh, this message translates to:
  /// **'点按检查 GitHub 新版本'**
  String get settingsAboutUpdateIdleBody;

  /// No description provided for @settingsAboutUpdateCheckingBody.
  ///
  /// In zh, this message translates to:
  /// **'正在检查更新...'**
  String get settingsAboutUpdateCheckingBody;

  /// No description provided for @settingsAboutUpdateLatestBody.
  ///
  /// In zh, this message translates to:
  /// **'已是最新版 · 当前 {version}'**
  String settingsAboutUpdateLatestBody(String version);

  /// No description provided for @settingsAboutUpdateAvailableBody.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 {version} · {abi}'**
  String settingsAboutUpdateAvailableBody(String version, String abi);

  /// No description provided for @settingsAboutUpdateAvailablePageBody.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本 {version} · 打开发布页'**
  String settingsAboutUpdateAvailablePageBody(String version);

  /// No description provided for @settingsAboutUpdateErrorBody.
  ///
  /// In zh, this message translates to:
  /// **'检查失败，点按重试'**
  String get settingsAboutUpdateErrorBody;

  /// No description provided for @settingsAboutUpdateDownloadSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'下载 {version}'**
  String settingsAboutUpdateDownloadSheetTitle(String version);

  /// No description provided for @settingsAboutUpdateDownloadSheetBody.
  ///
  /// In zh, this message translates to:
  /// **'已匹配 {abi} 安装包。国内网络可优先尝试镜像，失败时可切换 GitHub 官方原链。'**
  String settingsAboutUpdateDownloadSheetBody(String abi);

  /// No description provided for @settingsAboutUpdateDownloadMirrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'国内镜像加速下载'**
  String get settingsAboutUpdateDownloadMirrorTitle;

  /// No description provided for @settingsAboutUpdateDownloadMirrorBody.
  ///
  /// In zh, this message translates to:
  /// **'经 {host} 镜像打开'**
  String settingsAboutUpdateDownloadMirrorBody(String host);

  /// No description provided for @settingsAboutUpdateDownloadOfficialTitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 官方原链'**
  String get settingsAboutUpdateDownloadOfficialTitle;

  /// No description provided for @settingsAboutUpdateDownloadOfficialBody.
  ///
  /// In zh, this message translates to:
  /// **'直连 GitHub Release 原始地址'**
  String get settingsAboutUpdateDownloadOfficialBody;

  /// No description provided for @settingsAboutCopyVersionTitle.
  ///
  /// In zh, this message translates to:
  /// **'复制版本信息'**
  String get settingsAboutCopyVersionTitle;

  /// No description provided for @settingsAboutCopyVersionBody.
  ///
  /// In zh, this message translates to:
  /// **'版本、构建号与包名'**
  String get settingsAboutCopyVersionBody;

  /// No description provided for @settingsAboutCopyVersionValue.
  ///
  /// In zh, this message translates to:
  /// **'{appName} {version} ({build})\n{packageName}'**
  String settingsAboutCopyVersionValue(
    String appName,
    String version,
    String build,
    String packageName,
  );

  /// No description provided for @settingsAboutCopyVersionDone.
  ///
  /// In zh, this message translates to:
  /// **'已复制版本信息'**
  String get settingsAboutCopyVersionDone;

  /// No description provided for @settingsAboutCopyVersionFailed.
  ///
  /// In zh, this message translates to:
  /// **'复制失败，请稍后重试'**
  String get settingsAboutCopyVersionFailed;

  /// No description provided for @settingsAboutContributorsTitle.
  ///
  /// In zh, this message translates to:
  /// **'开发贡献者'**
  String get settingsAboutContributorsTitle;

  /// No description provided for @settingsAboutContributorBody.
  ///
  /// In zh, this message translates to:
  /// **'Git 提交身份 · 以 GPL-3.0 维护本项目'**
  String get settingsAboutContributorBody;

  /// No description provided for @settingsAboutContributorInitial.
  ///
  /// In zh, this message translates to:
  /// **'湖'**
  String get settingsAboutContributorInitial;

  /// No description provided for @settingsAboutLegalTitle.
  ///
  /// In zh, this message translates to:
  /// **'许可与声明'**
  String get settingsAboutLegalTitle;

  /// No description provided for @settingsAboutLicenseTitle.
  ///
  /// In zh, this message translates to:
  /// **'开源许可'**
  String get settingsAboutLicenseTitle;

  /// No description provided for @settingsAboutLicenseBody.
  ///
  /// In zh, this message translates to:
  /// **'GNU GPL-3.0'**
  String get settingsAboutLicenseBody;

  /// No description provided for @settingsAboutThirdPartyTitle.
  ///
  /// In zh, this message translates to:
  /// **'第三方声明'**
  String get settingsAboutThirdPartyTitle;

  /// No description provided for @settingsAboutThirdPartyBody.
  ///
  /// In zh, this message translates to:
  /// **'prism_ui、FlClash、Lucide、Lobe Icons 等'**
  String get settingsAboutThirdPartyBody;

  /// No description provided for @settingsAboutUnofficialTitle.
  ///
  /// In zh, this message translates to:
  /// **'非官方声明'**
  String get settingsAboutUnofficialTitle;

  /// No description provided for @settingsAboutUnofficialBody.
  ///
  /// In zh, this message translates to:
  /// **'第三方非官方学生校园辅助工具'**
  String get settingsAboutUnofficialBody;

  /// No description provided for @settingsAboutLicensesOwnTitle.
  ///
  /// In zh, this message translates to:
  /// **'本应用'**
  String get settingsAboutLicensesOwnTitle;

  /// No description provided for @settingsAboutLicensesOwnBody.
  ///
  /// In zh, this message translates to:
  /// **'湖应通以 GNU GPL-3.0 授权，许可原文随仓库 LICENSE 提供。'**
  String get settingsAboutLicensesOwnBody;

  /// No description provided for @settingsAboutLicensesDependenciesTitle.
  ///
  /// In zh, this message translates to:
  /// **'依赖与第三方许可'**
  String get settingsAboutLicensesDependenciesTitle;

  /// No description provided for @settingsAboutLicensesFooter.
  ///
  /// In zh, this message translates to:
  /// **'清单由 Flutter LicenseRegistry 从随包许可读取。'**
  String get settingsAboutLicensesFooter;

  /// No description provided for @settingsAboutLicenseEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看许可原文'**
  String get settingsAboutLicenseEntrySubtitle;

  /// No description provided for @settingsAboutLicenseEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有读取到许可条目'**
  String get settingsAboutLicenseEmpty;

  /// No description provided for @settingsAboutLicenseError.
  ///
  /// In zh, this message translates to:
  /// **'许可清单读取失败'**
  String get settingsAboutLicenseError;

  /// No description provided for @settingsAboutLicenseRetry.
  ///
  /// In zh, this message translates to:
  /// **'重新读取'**
  String get settingsAboutLicenseRetry;

  /// settings：我的 → 设置 → 关于 → 开源许可；LicenseRegistry 中未声明包名的条目
  ///
  /// In zh, this message translates to:
  /// **'其他许可'**
  String get settingsAboutLicensesUnnamedTitle;

  /// No description provided for @settingsAboutThirdPartyCaption.
  ///
  /// In zh, this message translates to:
  /// **'与学校及各平台官方无隶属关系'**
  String get settingsAboutThirdPartyCaption;

  /// No description provided for @settingsAboutThirdPartyDataTitle.
  ///
  /// In zh, this message translates to:
  /// **'数据来源'**
  String get settingsAboutThirdPartyDataTitle;

  /// No description provided for @settingsAboutThirdPartyDataBody.
  ///
  /// In zh, this message translates to:
  /// **'学校移动教务系统、学习通、传智教育与图书馆系统；不含自建后端'**
  String get settingsAboutThirdPartyDataBody;

  /// No description provided for @settingsAboutThirdPartyUiTitle.
  ///
  /// In zh, this message translates to:
  /// **'界面与图标'**
  String get settingsAboutThirdPartyUiTitle;

  /// No description provided for @settingsAboutThirdPartyUiBody.
  ///
  /// In zh, this message translates to:
  /// **'prism_ui / FlClash / Lucide / Feather / Lobe Icons，逐文件溯源见 THIRD_PARTY_NOTICES.md'**
  String get settingsAboutThirdPartyUiBody;

  /// No description provided for @settingsAboutThirdPartyRegistryTitle.
  ///
  /// In zh, this message translates to:
  /// **'许可清单'**
  String get settingsAboutThirdPartyRegistryTitle;

  /// No description provided for @settingsAboutThirdPartyRegistryBody.
  ///
  /// In zh, this message translates to:
  /// **'完整第三方许可由 LicenseRegistry 随 APK 提供，见「开源许可」。'**
  String get settingsAboutThirdPartyRegistryBody;

  /// No description provided for @settingsAboutUnofficialSheetBody.
  ///
  /// In zh, this message translates to:
  /// **'湖应通是第三方非官方学生校园辅助工具，由学生自行开发维护，与湖南应用技术学院及各平台官方无隶属、赞助或背书关系。'**
  String get settingsAboutUnofficialSheetBody;

  /// No description provided for @settingsAboutColophonRuntime.
  ///
  /// In zh, this message translates to:
  /// **'prism_ui · 仅 Android（minSdk 26）'**
  String get settingsAboutColophonRuntime;

  /// No description provided for @settingsAboutSponsorTitle.
  ///
  /// In zh, this message translates to:
  /// **'支持开发'**
  String get settingsAboutSponsorTitle;

  /// No description provided for @settingsAboutSponsorCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'赞赏支持'**
  String get settingsAboutSponsorCardTitle;

  /// No description provided for @settingsAboutSponsorBody.
  ///
  /// In zh, this message translates to:
  /// **'如果湖应通帮到了你，可以扫码请开发组喝一杯；赞赏完全自愿，不涉及任何功能差异。'**
  String get settingsAboutSponsorBody;

  /// No description provided for @settingsAboutSponsorFooter.
  ///
  /// In zh, this message translates to:
  /// **'青丝的赞赏码 · 点二维码可放大。'**
  String get settingsAboutSponsorFooter;

  /// No description provided for @settingsAboutSponsorExpand.
  ///
  /// In zh, this message translates to:
  /// **'放大赞赏码'**
  String get settingsAboutSponsorExpand;

  /// No description provided for @settingsAboutSponsorQrLabel.
  ///
  /// In zh, this message translates to:
  /// **'青丝的微信赞赏码'**
  String get settingsAboutSponsorQrLabel;

  /// No description provided for @settingsAboutSponsorSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'赞赏码'**
  String get settingsAboutSponsorSheetTitle;

  /// No description provided for @settingsAboutSponsorSheetCaption.
  ///
  /// In zh, this message translates to:
  /// **'青丝的赞赏码 · 微信扫码'**
  String get settingsAboutSponsorSheetCaption;

  /// No description provided for @settingsAboutSponsorSheetNote.
  ///
  /// In zh, this message translates to:
  /// **'赞赏完全自愿，不涉及功能解锁或任何差别对待。如果二维码失效，请告知开发组更换。'**
  String get settingsAboutSponsorSheetNote;

  /// No description provided for @settingsAboutSponsorsEntryBody.
  ///
  /// In zh, this message translates to:
  /// **'查看捐赠者名单与赞赏方式'**
  String get settingsAboutSponsorsEntryBody;

  /// No description provided for @settingsAboutSponsorsTitle.
  ///
  /// In zh, this message translates to:
  /// **'捐赠者名单'**
  String get settingsAboutSponsorsTitle;

  /// No description provided for @settingsAboutSponsorsLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在获取捐赠者名单...'**
  String get settingsAboutSponsorsLoading;

  /// No description provided for @settingsAboutSponsorsRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新名单'**
  String get settingsAboutSponsorsRefresh;

  /// No description provided for @settingsAboutSponsorsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'虚位以待，成为第一位支持者'**
  String get settingsAboutSponsorsEmptyTitle;

  /// No description provided for @settingsAboutSponsorsEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'感谢每一份心意，名单确认后会认真记录在这里。'**
  String get settingsAboutSponsorsEmptyBody;

  /// No description provided for @settingsAboutSponsorsError.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取捐赠者名单'**
  String get settingsAboutSponsorsError;

  /// No description provided for @settingsAboutSponsorsUpdatedAt.
  ///
  /// In zh, this message translates to:
  /// **'名单更新于 {date}'**
  String settingsAboutSponsorsUpdatedAt(String date);

  /// No description provided for @settingsAboutColophonLicense.
  ///
  /// In zh, this message translates to:
  /// **'以 GNU GPL-3.0 授权，许可原文见仓库 LICENSE'**
  String get settingsAboutColophonLicense;

  /// No description provided for @settingsAboutActionSource.
  ///
  /// In zh, this message translates to:
  /// **'源码仓库'**
  String get settingsAboutActionSource;

  /// No description provided for @settingsAboutActionIssues.
  ///
  /// In zh, this message translates to:
  /// **'反馈问题'**
  String get settingsAboutActionIssues;

  /// No description provided for @settingsAboutActionCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制版本'**
  String get settingsAboutActionCopy;

  /// No description provided for @settingsAboutBentoFeaturesSummary.
  ///
  /// In zh, this message translates to:
  /// **'空白容器 · 液态玻璃 · AI 助手'**
  String get settingsAboutBentoFeaturesSummary;

  /// No description provided for @settingsAboutBentoPrivacySummary.
  ///
  /// In zh, this message translates to:
  /// **'零自建后端 · 本机硬件加密'**
  String get settingsAboutBentoPrivacySummary;

  /// No description provided for @settingsAboutBentoDetailHint.
  ///
  /// In zh, this message translates to:
  /// **'查看详情'**
  String get settingsAboutBentoDetailHint;

  /// No description provided for @settingsAboutGithubRepoTitle.
  ///
  /// In zh, this message translates to:
  /// **'GitHub 开源仓库'**
  String get settingsAboutGithubRepoTitle;

  /// No description provided for @settingsAboutGithubRepoBody.
  ///
  /// In zh, this message translates to:
  /// **'fireflymeow/hatu-campus-hub-Flutter'**
  String get settingsAboutGithubRepoBody;

  /// No description provided for @settingsAboutRepoSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'开源与反馈'**
  String get settingsAboutRepoSectionTitle;

  /// No description provided for @settingsAboutGithubIssuesTitle.
  ///
  /// In zh, this message translates to:
  /// **'问题与建议反馈'**
  String get settingsAboutGithubIssuesTitle;

  /// No description provided for @settingsAboutGithubIssuesBody.
  ///
  /// In zh, this message translates to:
  /// **'GitHub Issues · 报告缺陷或提交想法'**
  String get settingsAboutGithubIssuesBody;

  /// No description provided for @settingsAboutContributorsAllTitle.
  ///
  /// In zh, this message translates to:
  /// **'全部贡献者'**
  String get settingsAboutContributorsAllTitle;

  /// No description provided for @settingsAboutContributorsAllBody.
  ///
  /// In zh, this message translates to:
  /// **'在 GitHub 查看项目贡献者列表'**
  String get settingsAboutContributorsAllBody;

  /// No description provided for @settingsAboutContributorsLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在从 GitHub 获取贡献者...'**
  String get settingsAboutContributorsLoading;

  /// No description provided for @settingsAboutContributorsError.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法获取 GitHub 贡献者列表'**
  String get settingsAboutContributorsError;

  /// No description provided for @settingsAboutContributorsRetry.
  ///
  /// In zh, this message translates to:
  /// **'点按重试'**
  String get settingsAboutContributorsRetry;

  /// No description provided for @settingsAboutContributorCommits.
  ///
  /// In zh, this message translates to:
  /// **'{count} 次提交'**
  String settingsAboutContributorCommits(int count);

  /// No description provided for @settingsAboutContributorHandleCommits.
  ///
  /// In zh, this message translates to:
  /// **'@{login} · {count} 次提交'**
  String settingsAboutContributorHandleCommits(String login, int count);

  /// No description provided for @settingsAboutOpenLinkFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开外部链接，请检查浏览器'**
  String get settingsAboutOpenLinkFailed;

  /// strings_core.xml · settings_account_logged_in · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get settingsAccountLoggedIn;

  /// strings_core.xml · settings_account_logged_out · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get settingsAccountLoggedOut;

  /// strings_core.xml · settings_account_session_saved · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'登录状态已保存'**
  String get settingsAccountSessionSaved;

  /// strings_core.xml · settings_account_session_temporary · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'登录状态仅本次有效'**
  String get settingsAccountSessionTemporary;

  /// strings_core.xml · settings_account_auto_update_on · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'自动更新：已开启'**
  String get settingsAccountAutoUpdateOn;

  /// strings_core.xml · settings_account_auto_update_off · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'自动更新：未开启'**
  String get settingsAccountAutoUpdateOff;

  /// strings_core.xml · settings_account_relogin · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'重新登录'**
  String get settingsAccountRelogin;

  /// strings_core.xml · settings_account_login · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'登录'**
  String get settingsAccountLogin;

  /// strings_core.xml · settings_appearance_title · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'显示与效果'**
  String get settingsAppearanceTitle;

  /// strings_core.xml · settings_sync_title · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'同步与缓存'**
  String get settingsSyncTitle;

  /// strings_core.xml · settings_sync_never · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'尚未同步'**
  String get settingsSyncNever;

  /// strings_core.xml · settings_sync_cached_weeks_template · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'已缓存 {arg1} / {arg2} 周'**
  String settingsSyncCachedWeeksTemplate(int arg1, int arg2);

  /// strings_core.xml · settings_sync_last_template · settings：我的 → 设置及其二级页
  ///
  /// In zh, this message translates to:
  /// **'最近同步：{arg1}'**
  String settingsSyncLastTemplate(String arg1);

  /// strings_core.xml · settings_sync_last_time_pattern · 只用于显示的日期格式（DateTimeFormatter 模式）
  ///
  /// In zh, this message translates to:
  /// **'M月d日 HH:mm'**
  String get settingsSyncLastTimePattern;

  /// strings_core.xml · settings_sync_running · 只用于显示的日期格式（DateTimeFormatter 模式）
  ///
  /// In zh, this message translates to:
  /// **'正在同步…'**
  String get settingsSyncRunning;

  /// strings_core.xml · settings_sync_action · 只用于显示的日期格式（DateTimeFormatter 模式）
  ///
  /// In zh, this message translates to:
  /// **'同步'**
  String get settingsSyncAction;

  /// strings_core.xml · feature_entry_notices · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'站内通知'**
  String get featureEntryNotices;

  /// strings_core.xml · feature_entry_grades · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'成绩查询'**
  String get featureEntryGrades;

  /// strings_core.xml · feature_entry_plan · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'执行计划'**
  String get featureEntryPlan;

  /// strings_core.xml · feature_entry_classrooms · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'空闲教室'**
  String get featureEntryClassrooms;

  /// strings_core.xml · feature_entry_library_personal · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'个人图书馆'**
  String get featureEntryLibraryPersonal;

  /// strings_core.xml · feature_entry_library_seats · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'座位预约'**
  String get featureEntryLibrarySeats;

  /// strings_core.xml · feature_entry_library_about · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'关于图书馆'**
  String get featureEntryLibraryAbout;

  /// strings_core.xml · feature_entry_library_database · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'图书馆数据库'**
  String get featureEntryLibraryDatabase;

  /// strings_core.xml · feature_entry_borrow_application · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'借用申请'**
  String get featureEntryBorrowApplication;

  /// strings_core.xml · feature_open_in_dingtalk_template · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'{arg1}，在钉钉中打开'**
  String featureOpenInDingtalkTemplate(String arg1);

  /// strings_core.xml · feature_library_autofill · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'填充图书馆账密'**
  String get featureLibraryAutofill;

  /// strings_core.xml · feature_sync_grades · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'同步成绩'**
  String get featureSyncGrades;

  /// strings_core.xml · feature_sync_plan · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'同步执行计划'**
  String get featureSyncPlan;

  /// strings_core.xml · feature_sync_notices · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'同步通知'**
  String get featureSyncNotices;

  /// strings_core.xml · feature_sync_classrooms · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'同步教室'**
  String get featureSyncClassrooms;

  /// strings_core.xml · feature_tab_my_borrowings · feature：底栏「功能」页
  ///
  /// In zh, this message translates to:
  /// **'我的借用'**
  String get featureTabMyBorrowings;

  /// No description provided for @loginHintReadyToImport.
  ///
  /// In zh, this message translates to:
  /// **'网页登录完成，可导入教务数据'**
  String get loginHintReadyToImport;

  /// No description provided for @loginUaAndroidChrome.
  ///
  /// In zh, this message translates to:
  /// **'Android Chrome'**
  String get loginUaAndroidChrome;

  /// No description provided for @loginUaIphoneSafari.
  ///
  /// In zh, this message translates to:
  /// **'iPhone Safari'**
  String get loginUaIphoneSafari;

  /// No description provided for @loginErrorLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'页面没加载出来。先看看网络。'**
  String get loginErrorLoadFailed;

  /// No description provided for @loginErrorUaPreference.
  ///
  /// In zh, this message translates to:
  /// **'登录页还没准备好，再试一次。'**
  String get loginErrorUaPreference;

  /// No description provided for @loginErrorSessionSave.
  ///
  /// In zh, this message translates to:
  /// **'登录成功，但无法保存会话，下次打开可能需要重新登录。'**
  String get loginErrorSessionSave;

  /// strings_core.xml · login_title · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'登录教务'**
  String get loginTitle;

  /// strings_core.xml · login_reload · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'刷新页面'**
  String get loginReload;

  /// No description provided for @webViewOpenInBrowser.
  ///
  /// In zh, this message translates to:
  /// **'用浏览器打开'**
  String get webViewOpenInBrowser;

  /// No description provided for @webViewOpenInBrowserFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开浏览器，请重试'**
  String get webViewOpenInBrowserFailed;

  /// strings_core.xml · login_address · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'网址'**
  String get loginAddress;

  /// No description provided for @loginAddressGo.
  ///
  /// In zh, this message translates to:
  /// **'前往'**
  String get loginAddressGo;

  /// strings_core.xml · login_hint_pending · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'先登录一下。'**
  String get loginHintPending;

  /// strings_core.xml · login_error_https_only · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'只支持 https 地址'**
  String get loginErrorHttpsOnly;

  /// strings_core.xml · login_error_blocked_redirect · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'已阻止非 https 跳转'**
  String get loginErrorBlockedRedirect;

  /// strings_core.xml · login_error_certificate · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'证书校验失败，已停止加载'**
  String get loginErrorCertificate;

  /// strings_core.xml · login_error_not_logged_in · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'先登录一下。'**
  String get loginErrorNotLoggedIn;

  /// strings_core.xml · login_error_missing_credentials · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'请先在上方网页输入账号和密码'**
  String get loginErrorMissingCredentials;

  /// strings_core.xml · login_ua_title · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'浏览器标识'**
  String get loginUaTitle;

  /// strings_core.xml · login_ua_description_template · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'浏览器标识：{arg1}'**
  String loginUaDescriptionTemplate(String arg1);

  /// strings_core.xml · login_ua_done · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get loginUaDone;

  /// strings_core.xml · login_ua_system_default · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'系统默认'**
  String get loginUaSystemDefault;

  /// strings_core.xml · login_ua_dingtalk · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'钉钉'**
  String get loginUaDingtalk;

  /// strings_core.xml · login_ua_custom · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get loginUaCustom;

  /// strings_core.xml · login_ua_custom_field · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'自定义 UA'**
  String get loginUaCustomField;

  /// strings_core.xml · login_import_title · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'导入课程信息？'**
  String get loginImportTitle;

  /// strings_core.xml · login_import_action · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get loginImportAction;

  /// strings_core.xml · login_import_body · login：网页登录教务
  ///
  /// In zh, this message translates to:
  /// **'将从教务读取课表与个人资料，仅保存在本机。'**
  String get loginImportBody;

  /// strings_core.xml · dingtalk_open_failed · dingtalk：钉钉入口
  ///
  /// In zh, this message translates to:
  /// **'未能打开钉钉，请确认已安装并可正常使用'**
  String get dingtalkOpenFailed;

  /// strings_core.xml · dingtalk_open_requested · dingtalk：钉钉入口
  ///
  /// In zh, this message translates to:
  /// **'已发起钉钉打开请求'**
  String get dingtalkOpenRequested;

  /// strings_core.xml · dingtalk_url_copied · dingtalk：钉钉入口
  ///
  /// In zh, this message translates to:
  /// **'已复制目标网址'**
  String get dingtalkUrlCopied;

  /// strings_core.xml · dingtalk_copy_url · dingtalk：钉钉入口
  ///
  /// In zh, this message translates to:
  /// **'复制网址'**
  String get dingtalkCopyUrl;

  /// 教室筛选没有可用节次
  ///
  /// In zh, this message translates to:
  /// **'学校没返回有效节次，等会儿再试一次。'**
  String get classroomNoValidNodes;

  /// 教室查询日期超出学校给出的结束日期
  ///
  /// In zh, this message translates to:
  /// **'所选日期超过学校可查询日期，请调整使用时间'**
  String get classroomDateOutOfRange;

  /// 空闲教室查询失败且没有可展示的原文
  ///
  /// In zh, this message translates to:
  /// **'教室没同步上'**
  String get classroomSyncFailed;

  /// 教室筛选条件加载失败且没有可展示的原文
  ///
  /// In zh, this message translates to:
  /// **'筛选条件没加载出来'**
  String get classroomFiltersFailed;

  /// 教学楼加载失败且没有可展示的原文
  ///
  /// In zh, this message translates to:
  /// **'教学楼加载失败'**
  String get classroomBuildingsFailed;

  /// 借用记录只能显示上次缓存
  ///
  /// In zh, this message translates to:
  /// **'借用记录没同步上'**
  String get classroomRecordsStale;

  /// 借用记录读取失败且没有可展示的原文
  ///
  /// In zh, this message translates to:
  /// **'借用记录同步失败'**
  String get classroomRecordsFailed;

  /// 教室或借用记录载荷不是对象数组
  ///
  /// In zh, this message translates to:
  /// **'教务返回的内容看不懂，等会儿再试一次。'**
  String get classroomMalformed;

  /// 教室查询还没有时间戳
  ///
  /// In zh, this message translates to:
  /// **'未读取'**
  String get classroomUnread;

  /// 节次接口未允许学生借用
  ///
  /// In zh, this message translates to:
  /// **'学校当前未开放学生借用申请'**
  String get borrowPermissionDenied;

  /// 提交前复核发现节次已不在学校列表里
  ///
  /// In zh, this message translates to:
  /// **'学校可用节次已变化，请重新选择'**
  String get borrowNodesChanged;

  /// 提交前复核发现教室已不空闲
  ///
  /// In zh, this message translates to:
  /// **'所选教室已不在空闲列表，请重新查询'**
  String get borrowRoomUnavailable;

  /// 提交前复核发现审批人已变化
  ///
  /// In zh, this message translates to:
  /// **'学校审批人已变化，请重新读取'**
  String get borrowReviewersChanged;

  /// 借用未确认锁还在，拒绝再提交
  ///
  /// In zh, this message translates to:
  /// **'上次提交结果尚未确认。请先核对「我的借用」，避免重复申请。'**
  String get borrowPending;

  /// 学校明确拒绝借用申请
  ///
  /// In zh, this message translates to:
  /// **'学校未接受申请，请检查申请信息或权限'**
  String get borrowRejected;

  /// 借用提交没有得到 code 0 或 code 1
  ///
  /// In zh, this message translates to:
  /// **'提交结果尚未确认，请先查看「我的借用」，避免重复申请'**
  String get borrowSubmissionUnknown;

  /// 借用被拒绝时的结构化错误文案
  ///
  /// In zh, this message translates to:
  /// **'学校未接受申请，请检查申请信息或权限'**
  String get coreBorrowErrorRejected;

  /// 借用提交未确认时的结构化错误文案
  ///
  /// In zh, this message translates to:
  /// **'提交结果尚未确认，请先查看「我的借用」，避免重复申请'**
  String get coreBorrowErrorSubmissionUnknown;

  /// 借用草稿没有教室编号
  ///
  /// In zh, this message translates to:
  /// **'学校未提供教室编号，无法申请'**
  String get borrowMissingRoom;

  /// 借用日期早于上海时区的今天
  ///
  /// In zh, this message translates to:
  /// **'不能申请过去的日期'**
  String get borrowPastDate;

  /// 借用节次不在 1 到 99 的合法区间
  ///
  /// In zh, this message translates to:
  /// **'请选择正确的起止节次'**
  String get borrowInvalidPeriods;

  /// 借用联系电话格式不正确
  ///
  /// In zh, this message translates to:
  /// **'请输入有效手机号或带区号的座机号'**
  String get borrowInvalidPhone;

  /// 借用用途为空
  ///
  /// In zh, this message translates to:
  /// **'请填写借用用途'**
  String get borrowMissingReason;

  /// 借用活动人数不是正整数
  ///
  /// In zh, this message translates to:
  /// **'活动人数应为正整数'**
  String get borrowInvalidAttendance;

  /// 借用审批人为空或已失效
  ///
  /// In zh, this message translates to:
  /// **'学校未提供可用审批人，请联系学校'**
  String get borrowInvalidReviewers;

  /// 借用报文不是约定的 11 个字段
  ///
  /// In zh, this message translates to:
  /// **'申请字段不完整'**
  String get borrowInvalidFields;

  /// 借用提交还在进行
  ///
  /// In zh, this message translates to:
  /// **'正在提交，请稍候'**
  String get borrowBusy;

  /// 借用未确认锁没有写进去
  ///
  /// In zh, this message translates to:
  /// **'借用结果还没存到本机。先回借用记录确认，别急着重复提交。'**
  String get borrowStorage;

  /// No description provided for @libraryHbnAgricultureName.
  ///
  /// In zh, this message translates to:
  /// **'HBN 环球农业大数据平台'**
  String get libraryHbnAgricultureName;

  /// No description provided for @libraryHbnAgricultureDescription.
  ///
  /// In zh, this message translates to:
  /// **'农业统计、价格监测与海外文献'**
  String get libraryHbnAgricultureDescription;

  /// No description provided for @libraryHbnFinanceName.
  ///
  /// In zh, this message translates to:
  /// **'环球财经数据平台'**
  String get libraryHbnFinanceName;

  /// No description provided for @libraryHbnFinanceDescription.
  ///
  /// In zh, this message translates to:
  /// **'全球财经、商品贸易与进出口数据'**
  String get libraryHbnFinanceDescription;

  /// No description provided for @libraryCnkiName.
  ///
  /// In zh, this message translates to:
  /// **'中国知网'**
  String get libraryCnkiName;

  /// No description provided for @libraryCnkiDescription.
  ///
  /// In zh, this message translates to:
  /// **'期刊、学位论文、会议与报纸全文'**
  String get libraryCnkiDescription;

  /// No description provided for @libraryRdfybkName.
  ///
  /// In zh, this message translates to:
  /// **'人大复印报刊资料'**
  String get libraryRdfybkName;

  /// No description provided for @libraryRdfybkDescription.
  ///
  /// In zh, this message translates to:
  /// **'人文社科学术精华与全文数据库'**
  String get libraryRdfybkDescription;

  /// No description provided for @libraryYjsexamName.
  ///
  /// In zh, this message translates to:
  /// **'起点考研网'**
  String get libraryYjsexamName;

  /// No description provided for @libraryYjsexamDescription.
  ///
  /// In zh, this message translates to:
  /// **'考研公共课与专业课备考资源'**
  String get libraryYjsexamDescription;

  /// No description provided for @libraryQdexamName.
  ///
  /// In zh, this message translates to:
  /// **'起点考试网'**
  String get libraryQdexamName;

  /// No description provided for @libraryQdexamDescription.
  ///
  /// In zh, this message translates to:
  /// **'英语四六级、计算机与资格考试'**
  String get libraryQdexamDescription;

  /// No description provided for @librarySslibraryName.
  ///
  /// In zh, this message translates to:
  /// **'汇雅电子书'**
  String get librarySslibraryName;

  /// No description provided for @librarySslibraryDescription.
  ///
  /// In zh, this message translates to:
  /// **'超星中文电子图书，可用个人账号登录'**
  String get librarySslibraryDescription;

  /// No description provided for @libraryKechengsizhengName.
  ///
  /// In zh, this message translates to:
  /// **'新时代高校课程思政数据库'**
  String get libraryKechengsizhengName;

  /// No description provided for @libraryKechengsizhengDescription.
  ///
  /// In zh, this message translates to:
  /// **'课程思政专题课程与教学案例'**
  String get libraryKechengsizhengDescription;

  /// No description provided for @libraryNewacademicName.
  ///
  /// In zh, this message translates to:
  /// **'新学术新知学术发现系统'**
  String get libraryNewacademicName;

  /// No description provided for @libraryNewacademicDescription.
  ///
  /// In zh, this message translates to:
  /// **'外文期刊发现与文献传递'**
  String get libraryNewacademicDescription;

  /// No description provided for @libraryHnadlName.
  ///
  /// In zh, this message translates to:
  /// **'湖南省高校数字图书馆'**
  String get libraryHnadlName;

  /// No description provided for @libraryHnadlDescription.
  ///
  /// In zh, this message translates to:
  /// **'全省高校共享数字资源平台'**
  String get libraryHnadlDescription;

  /// No description provided for @libraryCnkiExpressName.
  ///
  /// In zh, this message translates to:
  /// **'全球学术快报'**
  String get libraryCnkiExpressName;

  /// No description provided for @libraryCnkiExpressDescription.
  ///
  /// In zh, this message translates to:
  /// **'知网手机客户端：安装后注册，再用位置关联绑定学校'**
  String get libraryCnkiExpressDescription;

  /// No description provided for @timetableSchoolFallback.
  ///
  /// In zh, this message translates to:
  /// **'湖南应用技术学院'**
  String get timetableSchoolFallback;

  /// No description provided for @timetableViewSwitchCurrent.
  ///
  /// In zh, this message translates to:
  /// **'视图切换，当前为{view}'**
  String timetableViewSwitchCurrent(String view);

  /// No description provided for @timetableViewWeekGrid.
  ///
  /// In zh, this message translates to:
  /// **'表格式'**
  String get timetableViewWeekGrid;

  /// No description provided for @timetableViewWeekTimeline.
  ///
  /// In zh, this message translates to:
  /// **'时间线按周'**
  String get timetableViewWeekTimeline;

  /// No description provided for @timetableViewDayTimeline.
  ///
  /// In zh, this message translates to:
  /// **'时间线按天'**
  String get timetableViewDayTimeline;

  /// No description provided for @timetableTodayShort.
  ///
  /// In zh, this message translates to:
  /// **'今'**
  String get timetableTodayShort;

  /// No description provided for @timetableToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get timetableToday;

  /// No description provided for @timetableWeekTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String timetableWeekTemplate(int week);

  /// No description provided for @timetableWeekCurrentTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周 · 本周'**
  String timetableWeekCurrentTemplate(int week);

  /// No description provided for @timetablePrevWeek.
  ///
  /// In zh, this message translates to:
  /// **'上一周'**
  String get timetablePrevWeek;

  /// No description provided for @timetableNextWeek.
  ///
  /// In zh, this message translates to:
  /// **'下一周'**
  String get timetableNextWeek;

  /// No description provided for @timetableSelectWeekSemantics.
  ///
  /// In zh, this message translates to:
  /// **'选择教学周，第 {week} 周'**
  String timetableSelectWeekSemantics(int week);

  /// No description provided for @timetableSyncAction.
  ///
  /// In zh, this message translates to:
  /// **'同步课表'**
  String get timetableSyncAction;

  /// No description provided for @timetableSyncRunning.
  ///
  /// In zh, this message translates to:
  /// **'课表同步中'**
  String get timetableSyncRunning;

  /// No description provided for @timetableSyncFailedKeepCache.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，当前仍显示已缓存课表'**
  String get timetableSyncFailedKeepCache;

  /// No description provided for @timetableSyncStatusNormal.
  ///
  /// In zh, this message translates to:
  /// **'课表已就绪，可手动同步最新课表。'**
  String get timetableSyncStatusNormal;

  /// No description provided for @timetableViewSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'视图切换没保存上，再试一次。'**
  String get timetableViewSaveFailed;

  /// No description provided for @timetableEmptyGuest.
  ///
  /// In zh, this message translates to:
  /// **'登录后同步课表'**
  String get timetableEmptyGuest;

  /// No description provided for @timetableEmptyNoData.
  ///
  /// In zh, this message translates to:
  /// **'这一周还没有课表'**
  String get timetableEmptyNoData;

  /// No description provided for @timetableEmptyNoCourses.
  ///
  /// In zh, this message translates to:
  /// **'本周暂无课程'**
  String get timetableEmptyNoCourses;

  /// No description provided for @timetableDayEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当天无课'**
  String get timetableDayEmpty;

  /// No description provided for @timetablePeriodHeader.
  ///
  /// In zh, this message translates to:
  /// **'节次'**
  String get timetablePeriodHeader;

  /// No description provided for @timetableMonthTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{month}月'**
  String timetableMonthTemplate(int month);

  /// No description provided for @timetableWeekdayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'周{day}'**
  String timetableWeekdayTemplate(String day);

  /// No description provided for @timetableDateMissing.
  ///
  /// In zh, this message translates to:
  /// **'日期未提供'**
  String get timetableDateMissing;

  /// No description provided for @timetablePeriodSeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get timetablePeriodSeparator;

  /// No description provided for @timetablePeriodsTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第{periods}节'**
  String timetablePeriodsTemplate(String periods);

  /// No description provided for @timetableTimeUnknown.
  ///
  /// In zh, this message translates to:
  /// **'时间未提供'**
  String get timetableTimeUnknown;

  /// No description provided for @timetableLocationMissing.
  ///
  /// In zh, this message translates to:
  /// **'地点未提供'**
  String get timetableLocationMissing;

  /// No description provided for @timetableFieldMissing.
  ///
  /// In zh, this message translates to:
  /// **'教务系统未提供'**
  String get timetableFieldMissing;

  /// No description provided for @timetableConflictBadge.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门'**
  String timetableConflictBadge(int count);

  /// No description provided for @timetableConflictTitle.
  ///
  /// In zh, this message translates to:
  /// **'此时段有多门课程'**
  String get timetableConflictTitle;

  /// No description provided for @timetableConflictSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{periods} · {location}'**
  String timetableConflictSubtitle(String periods, String location);

  /// No description provided for @timetableReminderHighlighted.
  ///
  /// In zh, this message translates to:
  /// **'提醒定位课程'**
  String get timetableReminderHighlighted;

  /// No description provided for @timetableCourseInProgress.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get timetableCourseInProgress;

  /// No description provided for @timetableDetailDate.
  ///
  /// In zh, this message translates to:
  /// **'上课日期'**
  String get timetableDetailDate;

  /// No description provided for @timetableDetailTime.
  ///
  /// In zh, this message translates to:
  /// **'上课时间'**
  String get timetableDetailTime;

  /// No description provided for @timetableDetailLocation.
  ///
  /// In zh, this message translates to:
  /// **'上课地点'**
  String get timetableDetailLocation;

  /// No description provided for @timetableDetailTeacher.
  ///
  /// In zh, this message translates to:
  /// **'教学老师'**
  String get timetableDetailTeacher;

  /// No description provided for @timetableDetailWeeks.
  ///
  /// In zh, this message translates to:
  /// **'教学周'**
  String get timetableDetailWeeks;

  /// No description provided for @timetableDetailDatePattern.
  ///
  /// In zh, this message translates to:
  /// **'yyyy年M月d日'**
  String get timetableDetailDatePattern;

  /// No description provided for @timetableUnscheduledTitle.
  ///
  /// In zh, this message translates to:
  /// **'未安排上课的课程'**
  String get timetableUnscheduledTitle;

  /// No description provided for @timetableUnscheduledDescription.
  ///
  /// In zh, this message translates to:
  /// **'这些课程在教务中没有排定节次'**
  String get timetableUnscheduledDescription;

  /// No description provided for @timetableUnscheduledPeriods.
  ///
  /// In zh, this message translates to:
  /// **'未排节次'**
  String get timetableUnscheduledPeriods;

  /// No description provided for @timetableWeekDateHeader.
  ///
  /// In zh, this message translates to:
  /// **'周{day} · {date}'**
  String timetableWeekDateHeader(String day, String date);

  /// No description provided for @timetableWeekDateTodayHeader.
  ///
  /// In zh, this message translates to:
  /// **'周{day} · {date} · 今天'**
  String timetableWeekDateTodayHeader(String day, String date);

  /// No description provided for @timetableDayStripSelectSemantics.
  ///
  /// In zh, this message translates to:
  /// **'选择周{day}，{date}'**
  String timetableDayStripSelectSemantics(String day, String date);

  /// No description provided for @timetableGridHeaderSemantics.
  ///
  /// In zh, this message translates to:
  /// **'周{day}，{date}'**
  String timetableGridHeaderSemantics(String day, String date);

  /// No description provided for @timetableCourseCellSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{name}，周{day}，{periods}，{location}'**
  String timetableCourseCellSemantics(
    String name,
    String day,
    String periods,
    String location,
  );

  /// No description provided for @timetableConflictCellSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{summary}，共 {count} 门课程，点击选择'**
  String timetableConflictCellSemantics(String summary, int count);

  /// No description provided for @timetableCourseDetailSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{summary}，点击查看详情'**
  String timetableCourseDetailSemantics(String summary);

  /// No description provided for @featureSourceTimeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{source} · {time}'**
  String featureSourceTimeTemplate(String source, String time);

  /// No description provided for @featureRetrySync.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get featureRetrySync;

  /// No description provided for @featureFailedKeepPrevious.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，以下为上次结果'**
  String get featureFailedKeepPrevious;

  /// No description provided for @featureSearchCourseHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索课程名称或编号'**
  String get featureSearchCourseHint;

  /// No description provided for @featureCourseUnnamed.
  ///
  /// In zh, this message translates to:
  /// **'未命名课程'**
  String get featureCourseUnnamed;

  /// No description provided for @featureFieldNotProvided.
  ///
  /// In zh, this message translates to:
  /// **'学校暂未提供'**
  String get featureFieldNotProvided;

  /// No description provided for @featureFieldDash.
  ///
  /// In zh, this message translates to:
  /// **'—'**
  String get featureFieldDash;

  /// No description provided for @featureSemesterLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'学期列表没同步上，刷新试试。'**
  String get featureSemesterLoadFailed;

  /// No description provided for @featureFieldCourseCode.
  ///
  /// In zh, this message translates to:
  /// **'课程编号'**
  String get featureFieldCourseCode;

  /// No description provided for @featureFieldCredit.
  ///
  /// In zh, this message translates to:
  /// **'学分'**
  String get featureFieldCredit;

  /// No description provided for @featureFieldAttribute.
  ///
  /// In zh, this message translates to:
  /// **'课程属性'**
  String get featureFieldAttribute;

  /// No description provided for @gradesAverageGpa.
  ///
  /// In zh, this message translates to:
  /// **'学校平均成绩绩点'**
  String get gradesAverageGpa;

  /// No description provided for @gradesGpaMissing.
  ///
  /// In zh, this message translates to:
  /// **'暂未提供'**
  String get gradesGpaMissing;

  /// No description provided for @gradesFilterSemester.
  ///
  /// In zh, this message translates to:
  /// **'学期'**
  String get gradesFilterSemester;

  /// No description provided for @gradesFilterMode.
  ///
  /// In zh, this message translates to:
  /// **'成绩口径'**
  String get gradesFilterMode;

  /// No description provided for @gradesAllSemesters.
  ///
  /// In zh, this message translates to:
  /// **'全部学期'**
  String get gradesAllSemesters;

  /// No description provided for @gradesModeBest.
  ///
  /// In zh, this message translates to:
  /// **'最好'**
  String get gradesModeBest;

  /// No description provided for @gradesModeAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get gradesModeAll;

  /// No description provided for @gradesModeFirst.
  ///
  /// In zh, this message translates to:
  /// **'首次'**
  String get gradesModeFirst;

  /// No description provided for @gradesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'该查询范围暂无成绩'**
  String get gradesEmpty;

  /// No description provided for @gradesSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配课程'**
  String get gradesSearchEmpty;

  /// No description provided for @gradesCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{shown} / {total} 条成绩'**
  String gradesCountTemplate(int shown, int total);

  /// No description provided for @gradesCourseCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程'**
  String gradesCourseCountTemplate(int count);

  /// No description provided for @gradesSemesterUnknown.
  ///
  /// In zh, this message translates to:
  /// **'学期未提供'**
  String get gradesSemesterUnknown;

  /// No description provided for @gradesSemesterMissingInRange.
  ///
  /// In zh, this message translates to:
  /// **'查询范围：{range}；学校未提供记录所属学期'**
  String gradesSemesterMissingInRange(String range);

  /// No description provided for @gradesCreditTemplate.
  ///
  /// In zh, this message translates to:
  /// **'学分：{credit}'**
  String gradesCreditTemplate(String credit);

  /// No description provided for @gradesDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'课程成绩详情'**
  String get gradesDetailTitle;

  /// No description provided for @gradesFieldCourseName.
  ///
  /// In zh, this message translates to:
  /// **'课程名称'**
  String get gradesFieldCourseName;

  /// No description provided for @gradesFieldScore.
  ///
  /// In zh, this message translates to:
  /// **'成绩'**
  String get gradesFieldScore;

  /// No description provided for @gradesFieldSemester.
  ///
  /// In zh, this message translates to:
  /// **'学期'**
  String get gradesFieldSemester;

  /// No description provided for @gradesFieldNature.
  ///
  /// In zh, this message translates to:
  /// **'课程性质'**
  String get gradesFieldNature;

  /// No description provided for @gradesFieldExamination.
  ///
  /// In zh, this message translates to:
  /// **'考试性质'**
  String get gradesFieldExamination;

  /// No description provided for @gradesRowSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{name}，成绩{score}，学分{credit}，查看课程成绩详情'**
  String gradesRowSemantics(String name, String score, String credit);

  /// No description provided for @noticeTabUnread.
  ///
  /// In zh, this message translates to:
  /// **'未读通知'**
  String get noticeTabUnread;

  /// No description provided for @noticeTabRead.
  ///
  /// In zh, this message translates to:
  /// **'已读通知'**
  String get noticeTabRead;

  /// No description provided for @noticeEmptyUnread.
  ///
  /// In zh, this message translates to:
  /// **'暂无未读通知'**
  String get noticeEmptyUnread;

  /// No description provided for @noticeEmptyRead.
  ///
  /// In zh, this message translates to:
  /// **'暂无已读通知'**
  String get noticeEmptyRead;

  /// No description provided for @noticeFailedKeepPrevious.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，以下为上次读取的通知'**
  String get noticeFailedKeepPrevious;

  /// No description provided for @noticeEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'该通知没有正文'**
  String get noticeEmptyBody;

  /// No description provided for @noticeSyncedLatest.
  ///
  /// In zh, this message translates to:
  /// **'已同步最新'**
  String get noticeSyncedLatest;

  /// No description provided for @noticeExpandedSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{title}，已展开正文'**
  String noticeExpandedSemantics(String title);

  /// No description provided for @noticeCollapsedSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{title}，点击展开正文'**
  String noticeCollapsedSemantics(String title);

  /// No description provided for @executionPlanSelector.
  ///
  /// In zh, this message translates to:
  /// **'培养方案'**
  String get executionPlanSelector;

  /// No description provided for @executionDefaultPlan.
  ///
  /// In zh, this message translates to:
  /// **'默认执行计划'**
  String get executionDefaultPlan;

  /// No description provided for @executionPlanListFailed.
  ///
  /// In zh, this message translates to:
  /// **'培养方案列表没加载出来；当前方案内容不受影响，刷新试试。'**
  String get executionPlanListFailed;

  /// No description provided for @executionContentLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载当前方案内容…'**
  String get executionContentLoading;

  /// No description provided for @executionEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无执行计划'**
  String get executionEmpty;

  /// No description provided for @executionSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的课程'**
  String get executionSearchEmpty;

  /// No description provided for @executionCourseCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{shown} / {total} 门课程'**
  String executionCourseCountTemplate(int shown, int total);

  /// No description provided for @executionFieldHours.
  ///
  /// In zh, this message translates to:
  /// **'学时'**
  String get executionFieldHours;

  /// No description provided for @executionFieldEvaluation.
  ///
  /// In zh, this message translates to:
  /// **'考核方式'**
  String get executionFieldEvaluation;

  /// No description provided for @executionFieldExamination.
  ///
  /// In zh, this message translates to:
  /// **'是否考试'**
  String get executionFieldExamination;

  /// No description provided for @executionFieldDepartment.
  ///
  /// In zh, this message translates to:
  /// **'开课单位'**
  String get executionFieldDepartment;

  /// No description provided for @executionFieldPairTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{label}：{value}'**
  String executionFieldPairTemplate(String label, String value);

  /// No description provided for @featureBorrowPendingTitle.
  ///
  /// In zh, this message translates to:
  /// **'有未确认的教室借用申请'**
  String get featureBorrowPendingTitle;

  /// No description provided for @featureBorrowPendingBadge.
  ///
  /// In zh, this message translates to:
  /// **'待核对'**
  String get featureBorrowPendingBadge;

  /// No description provided for @classroomAllChoice.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get classroomAllChoice;

  /// No description provided for @classroomQuickMorning.
  ///
  /// In zh, this message translates to:
  /// **'上午'**
  String get classroomQuickMorning;

  /// No description provided for @classroomQuickAfternoon.
  ///
  /// In zh, this message translates to:
  /// **'下午'**
  String get classroomQuickAfternoon;

  /// No description provided for @classroomQuickEvening.
  ///
  /// In zh, this message translates to:
  /// **'晚上'**
  String get classroomQuickEvening;

  /// No description provided for @classroomQuickAllday.
  ///
  /// In zh, this message translates to:
  /// **'全天'**
  String get classroomQuickAllday;

  /// No description provided for @classroomDateLabel.
  ///
  /// In zh, this message translates to:
  /// **'使用日期'**
  String get classroomDateLabel;

  /// No description provided for @classroomDateSelectTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择使用日期'**
  String get classroomDateSelectTitle;

  /// No description provided for @classroomDateToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get classroomDateToday;

  /// No description provided for @classroomDateTomorrow.
  ///
  /// In zh, this message translates to:
  /// **'明天'**
  String get classroomDateTomorrow;

  /// No description provided for @classroomDateAfterTomorrow.
  ///
  /// In zh, this message translates to:
  /// **'后天'**
  String get classroomDateAfterTomorrow;

  /// No description provided for @classroomDateMonthYearTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{year}年{month}月'**
  String classroomDateMonthYearTemplate(int year, int month);

  /// No description provided for @classroomDatePrevMonth.
  ///
  /// In zh, this message translates to:
  /// **'上个月'**
  String get classroomDatePrevMonth;

  /// No description provided for @classroomDateNextMonth.
  ///
  /// In zh, this message translates to:
  /// **'下个月'**
  String get classroomDateNextMonth;

  /// No description provided for @classroomDateRangeHintTemplate.
  ///
  /// In zh, this message translates to:
  /// **'学校可查至 {endDate}'**
  String classroomDateRangeHintTemplate(String endDate);

  /// No description provided for @classroomDateConfirm.
  ///
  /// In zh, this message translates to:
  /// **'使用此日期'**
  String get classroomDateConfirm;

  /// No description provided for @classroomStartPeriod.
  ///
  /// In zh, this message translates to:
  /// **'起始节次'**
  String get classroomStartPeriod;

  /// No description provided for @classroomEndPeriod.
  ///
  /// In zh, this message translates to:
  /// **'截止节次'**
  String get classroomEndPeriod;

  /// No description provided for @classroomPeriodRangeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {start}–{end} 节'**
  String classroomPeriodRangeTemplate(int start, int end);

  /// No description provided for @classroomPeriodSpanCaptionTemplate.
  ///
  /// In zh, this message translates to:
  /// **'起：{start} 小节 · 止：{end} 小节'**
  String classroomPeriodSpanCaptionTemplate(String start, String end);

  /// No description provided for @classroomMoreFilters.
  ///
  /// In zh, this message translates to:
  /// **'更多筛选'**
  String get classroomMoreFilters;

  /// No description provided for @classroomCampusLabel.
  ///
  /// In zh, this message translates to:
  /// **'校区'**
  String get classroomCampusLabel;

  /// No description provided for @classroomBuildingLabel.
  ///
  /// In zh, this message translates to:
  /// **'教学楼'**
  String get classroomBuildingLabel;

  /// No description provided for @classroomBuildingLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取教学楼…'**
  String get classroomBuildingLoading;

  /// No description provided for @classroomRoomTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'教室类型'**
  String get classroomRoomTypeLabel;

  /// No description provided for @classroomRoomTypeLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'教室类型加载失败，其他筛选仍可使用。'**
  String get classroomRoomTypeLoadFailed;

  /// No description provided for @classroomRoomTypeRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get classroomRoomTypeRetry;

  /// No description provided for @classroomQueryAction.
  ///
  /// In zh, this message translates to:
  /// **'查询'**
  String get classroomQueryAction;

  /// No description provided for @classroomQueryRunning.
  ///
  /// In zh, this message translates to:
  /// **'正在同步…'**
  String get classroomQueryRunning;

  /// No description provided for @classroomQuerySemantics.
  ///
  /// In zh, this message translates to:
  /// **'查询空闲教室'**
  String get classroomQuerySemantics;

  /// No description provided for @classroomQueryRunningSemantics.
  ///
  /// In zh, this message translates to:
  /// **'正在同步教室'**
  String get classroomQueryRunningSemantics;

  /// No description provided for @classroomReloadFilters.
  ///
  /// In zh, this message translates to:
  /// **'重新加载筛选条件'**
  String get classroomReloadFilters;

  /// No description provided for @classroomReloadBuildings.
  ///
  /// In zh, this message translates to:
  /// **'重新加载教学楼'**
  String get classroomReloadBuildings;

  /// No description provided for @classroomDraftSection.
  ///
  /// In zh, this message translates to:
  /// **'查询条件'**
  String get classroomDraftSection;

  /// No description provided for @classroomDraftModifiedHint.
  ///
  /// In zh, this message translates to:
  /// **'筛选条件已修改，点「查询」更新结果'**
  String get classroomDraftModifiedHint;

  /// No description provided for @classroomAppliedCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'显示 {shown} / {total} 间教室'**
  String classroomAppliedCountTemplate(int shown, int total);

  /// No description provided for @classroomAppliedTotalTemplate.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 间空闲教室'**
  String classroomAppliedTotalTemplate(int total);

  /// No description provided for @classroomPromptBeforeQuery.
  ///
  /// In zh, this message translates to:
  /// **'选好日期和节次后，点「查询」看空闲教室。'**
  String get classroomPromptBeforeQuery;

  /// No description provided for @classroomAvailabilityNotice.
  ///
  /// In zh, this message translates to:
  /// **'空闲不代表已预约或保证可借用。'**
  String get classroomAvailabilityNotice;

  /// No description provided for @classroomSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索教室名称、编号、教学楼或校区'**
  String get classroomSearchHint;

  /// No description provided for @classroomEmptyForScopeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{scope}没有空闲教室。换个日期或节次再查'**
  String classroomEmptyForScopeTemplate(String scope);

  /// No description provided for @classroomEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有空闲教室。换个日期或节次再查'**
  String get classroomEmpty;

  /// No description provided for @classroomSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的教室'**
  String get classroomSearchEmpty;

  /// No description provided for @classroomLocationMissing.
  ///
  /// In zh, this message translates to:
  /// **'学校未提供位置'**
  String get classroomLocationMissing;

  /// No description provided for @classroomNumberTemplate.
  ///
  /// In zh, this message translates to:
  /// **'编号：{number}'**
  String classroomNumberTemplate(String number);

  /// No description provided for @classroomSeatSummaryTemplate.
  ///
  /// In zh, this message translates to:
  /// **'座位：{seats}'**
  String classroomSeatSummaryTemplate(String seats);

  /// No description provided for @classroomActionBorrow.
  ///
  /// In zh, this message translates to:
  /// **'借用'**
  String get classroomActionBorrow;

  /// No description provided for @classroomMissingRoomIdHint.
  ///
  /// In zh, this message translates to:
  /// **'学校未提供有效教室标识，暂不可借用'**
  String get classroomMissingRoomIdHint;

  /// No description provided for @classroomDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'教室详情'**
  String get classroomDetailTitle;

  /// No description provided for @classroomFieldCampus.
  ///
  /// In zh, this message translates to:
  /// **'校区'**
  String get classroomFieldCampus;

  /// No description provided for @classroomFieldBuilding.
  ///
  /// In zh, this message translates to:
  /// **'教学楼'**
  String get classroomFieldBuilding;

  /// No description provided for @classroomFieldName.
  ///
  /// In zh, this message translates to:
  /// **'教室名称'**
  String get classroomFieldName;

  /// No description provided for @classroomFieldNumber.
  ///
  /// In zh, this message translates to:
  /// **'教室编号'**
  String get classroomFieldNumber;

  /// No description provided for @classroomFieldSeats.
  ///
  /// In zh, this message translates to:
  /// **'座位数'**
  String get classroomFieldSeats;

  /// No description provided for @classroomFieldExamSeats.
  ///
  /// In zh, this message translates to:
  /// **'考试座位数'**
  String get classroomFieldExamSeats;

  /// No description provided for @classroomFieldAppliedScope.
  ///
  /// In zh, this message translates to:
  /// **'实际查询范围'**
  String get classroomFieldAppliedScope;

  /// No description provided for @classroomFieldSource.
  ///
  /// In zh, this message translates to:
  /// **'数据来源'**
  String get classroomFieldSource;

  /// No description provided for @classroomFieldDataTime.
  ///
  /// In zh, this message translates to:
  /// **'数据时间'**
  String get classroomFieldDataTime;

  /// No description provided for @classroomSourceRealtime.
  ///
  /// In zh, this message translates to:
  /// **'学校实时查询'**
  String get classroomSourceRealtime;

  /// No description provided for @classroomConfirmPeriodsTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认借用节次'**
  String get classroomConfirmPeriodsTitle;

  /// No description provided for @classroomConfirmPeriodsNotice.
  ///
  /// In zh, this message translates to:
  /// **'快速查询按学校时段返回空闲结果，请确认申请使用的具体节次。提交前还会重新核对可用状态。'**
  String get classroomConfirmPeriodsNotice;

  /// No description provided for @classroomConfirmPeriodsAction.
  ///
  /// In zh, this message translates to:
  /// **'确认节次'**
  String get classroomConfirmPeriodsAction;

  /// No description provided for @classroomQuickScopeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{mode}（第 {start}–{end} 节）'**
  String classroomQuickScopeTemplate(String mode, int start, int end);

  /// No description provided for @borrowSummaryDatePeriodsTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{date} · 第 {start}–{end} 节'**
  String borrowSummaryDatePeriodsTemplate(String date, int start, int end);

  /// No description provided for @borrowSystemNotice.
  ///
  /// In zh, this message translates to:
  /// **'申请将发送至学校教务系统，审核通过前不代表借用成功。'**
  String get borrowSystemNotice;

  /// No description provided for @borrowViewMyRecords.
  ///
  /// In zh, this message translates to:
  /// **'查看我的借用'**
  String get borrowViewMyRecords;

  /// No description provided for @borrowAllowResubmit.
  ///
  /// In zh, this message translates to:
  /// **'允许重新提交'**
  String get borrowAllowResubmit;

  /// No description provided for @borrowConfirmUnlock.
  ///
  /// In zh, this message translates to:
  /// **'确认无重复后重新提交'**
  String get borrowConfirmUnlock;

  /// No description provided for @borrowConfirmUnlockHint.
  ///
  /// In zh, this message translates to:
  /// **'请先在「我的借用」确认无重复记录，再点击确认解除锁定。'**
  String get borrowConfirmUnlockHint;

  /// No description provided for @borrowUnlocking.
  ///
  /// In zh, this message translates to:
  /// **'正在允许重新提交…'**
  String get borrowUnlocking;

  /// No description provided for @borrowUnlockSucceeded.
  ///
  /// In zh, this message translates to:
  /// **'已允许重新提交，请确认与已有申请不重复'**
  String get borrowUnlockSucceeded;

  /// No description provided for @borrowUnlockFailed.
  ///
  /// In zh, this message translates to:
  /// **'允许重新提交失败'**
  String get borrowUnlockFailed;

  /// No description provided for @borrowPeriodsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'所选节次已不可用，请重新查询空闲教室'**
  String get borrowPeriodsUnavailable;

  /// No description provided for @borrowReviewersLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'审批人加载失败'**
  String get borrowReviewersLoadFailed;

  /// No description provided for @borrowFieldPhone.
  ///
  /// In zh, this message translates to:
  /// **'联系电话'**
  String get borrowFieldPhone;

  /// No description provided for @borrowPhoneHint.
  ///
  /// In zh, this message translates to:
  /// **'手机号或带区号座机号'**
  String get borrowPhoneHint;

  /// No description provided for @borrowFieldReason.
  ///
  /// In zh, this message translates to:
  /// **'借用用途'**
  String get borrowFieldReason;

  /// No description provided for @borrowReasonHint.
  ///
  /// In zh, this message translates to:
  /// **'填写本次借用教室的具体用途'**
  String get borrowReasonHint;

  /// No description provided for @borrowFieldAttendanceOptional.
  ///
  /// In zh, this message translates to:
  /// **'活动人数（选填）'**
  String get borrowFieldAttendanceOptional;

  /// No description provided for @borrowAttendanceHint.
  ///
  /// In zh, this message translates to:
  /// **'正整数，可留空'**
  String get borrowAttendanceHint;

  /// No description provided for @borrowReviewersHeader.
  ///
  /// In zh, this message translates to:
  /// **'审批人（默认全部）'**
  String get borrowReviewersHeader;

  /// No description provided for @borrowReviewersLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在同步审批人…'**
  String get borrowReviewersLoading;

  /// No description provided for @borrowReviewersReload.
  ///
  /// In zh, this message translates to:
  /// **'重新同步审批人'**
  String get borrowReviewersReload;

  /// No description provided for @borrowReviewersSelectedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已选 {count} 人'**
  String borrowReviewersSelectedTemplate(int count);

  /// No description provided for @borrowReviewersEmpty.
  ///
  /// In zh, this message translates to:
  /// **'学校未返回审批人，请重新同步。'**
  String get borrowReviewersEmpty;

  /// No description provided for @borrowActionReview.
  ///
  /// In zh, this message translates to:
  /// **'核对申请'**
  String get borrowActionReview;

  /// No description provided for @borrowConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认借用申请'**
  String get borrowConfirmTitle;

  /// No description provided for @borrowConfirmFieldRoom.
  ///
  /// In zh, this message translates to:
  /// **'教室'**
  String get borrowConfirmFieldRoom;

  /// No description provided for @borrowConfirmFieldCapacity.
  ///
  /// In zh, this message translates to:
  /// **'容量'**
  String get borrowConfirmFieldCapacity;

  /// No description provided for @borrowConfirmFieldDate.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get borrowConfirmFieldDate;

  /// No description provided for @borrowConfirmFieldPeriods.
  ///
  /// In zh, this message translates to:
  /// **'节次'**
  String get borrowConfirmFieldPeriods;

  /// No description provided for @borrowConfirmFieldAttendance.
  ///
  /// In zh, this message translates to:
  /// **'活动人数'**
  String get borrowConfirmFieldAttendance;

  /// No description provided for @borrowConfirmAttendanceEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未填写（选填）'**
  String get borrowConfirmAttendanceEmpty;

  /// No description provided for @borrowConfirmFieldType.
  ///
  /// In zh, this message translates to:
  /// **'借用类型'**
  String get borrowConfirmFieldType;

  /// No description provided for @borrowConfirmTypeNonTeaching.
  ///
  /// In zh, this message translates to:
  /// **'非教学活动'**
  String get borrowConfirmTypeNonTeaching;

  /// No description provided for @borrowConfirmFieldMultimedia.
  ///
  /// In zh, this message translates to:
  /// **'多媒体'**
  String get borrowConfirmFieldMultimedia;

  /// No description provided for @borrowConfirmMultimediaNo.
  ///
  /// In zh, this message translates to:
  /// **'否'**
  String get borrowConfirmMultimediaNo;

  /// No description provided for @borrowConfirmFieldReviewers.
  ///
  /// In zh, this message translates to:
  /// **'审批人'**
  String get borrowConfirmFieldReviewers;

  /// No description provided for @borrowConfirmSubmit.
  ///
  /// In zh, this message translates to:
  /// **'确认并提交申请'**
  String get borrowConfirmSubmit;

  /// No description provided for @borrowSubmitting.
  ///
  /// In zh, this message translates to:
  /// **'正在提交…'**
  String get borrowSubmitting;

  /// No description provided for @borrowBackToEdit.
  ///
  /// In zh, this message translates to:
  /// **'返回修改'**
  String get borrowBackToEdit;

  /// No description provided for @borrowOutcomeAccepted.
  ///
  /// In zh, this message translates to:
  /// **'申请已提交，请在「我的借用」查看审核结果'**
  String get borrowOutcomeAccepted;

  /// No description provided for @borrowRejectedTitle.
  ///
  /// In zh, this message translates to:
  /// **'学校未接受申请'**
  String get borrowRejectedTitle;

  /// No description provided for @borrowPrecheckNetworkFailed.
  ///
  /// In zh, this message translates to:
  /// **'申请尚未发出，教务连接失败，请重新核对'**
  String get borrowPrecheckNetworkFailed;

  /// No description provided for @borrowPrecheckRateLimited.
  ///
  /// In zh, this message translates to:
  /// **'申请尚未发出，教务服务繁忙，请稍后重新核对'**
  String get borrowPrecheckRateLimited;

  /// No description provided for @borrowPrecheckVerifyFailed.
  ///
  /// In zh, this message translates to:
  /// **'申请尚未发出，权限或审批流程校验失败，请重新读取'**
  String get borrowPrecheckVerifyFailed;

  /// No description provided for @borrowRecordsStatusFilter.
  ///
  /// In zh, this message translates to:
  /// **'审核状态'**
  String get borrowRecordsStatusFilter;

  /// No description provided for @borrowRecordsStatusAll.
  ///
  /// In zh, this message translates to:
  /// **'全部状态'**
  String get borrowRecordsStatusAll;

  /// No description provided for @borrowRecordsStatusMissing.
  ///
  /// In zh, this message translates to:
  /// **'学校未提供审核状态'**
  String get borrowRecordsStatusMissing;

  /// No description provided for @borrowRecordsSyncAction.
  ///
  /// In zh, this message translates to:
  /// **'同步借用记录'**
  String get borrowRecordsSyncAction;

  /// No description provided for @borrowRecordsSyncing.
  ///
  /// In zh, this message translates to:
  /// **'正在同步借用记录'**
  String get borrowRecordsSyncing;

  /// No description provided for @borrowRecordsSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索用途、教室或备注'**
  String get borrowRecordsSearchHint;

  /// No description provided for @borrowRecordsCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'显示 {shown} / {total} 条记录'**
  String borrowRecordsCountTemplate(int shown, int total);

  /// No description provided for @borrowRecordsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有借用记录'**
  String get borrowRecordsEmpty;

  /// No description provided for @borrowRecordsSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的借用记录'**
  String get borrowRecordsSearchEmpty;

  /// No description provided for @borrowRecordsClearFilters.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get borrowRecordsClearFilters;

  /// No description provided for @borrowRecordsUntitled.
  ///
  /// In zh, this message translates to:
  /// **'教室借用'**
  String get borrowRecordsUntitled;

  /// No description provided for @borrowRecordsScheduleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周 · 星期 {day} · {node} 节'**
  String borrowRecordsScheduleTemplate(String week, String day, String node);

  /// No description provided for @borrowRecordsLocationCapacityTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{location} · 容量 {capacity}'**
  String borrowRecordsLocationCapacityTemplate(
    String location,
    String capacity,
  );

  /// No description provided for @borrowRecordsDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'借用详情'**
  String get borrowRecordsDetailTitle;

  /// No description provided for @borrowRecordsFieldWeek.
  ///
  /// In zh, this message translates to:
  /// **'借用周次'**
  String get borrowRecordsFieldWeek;

  /// No description provided for @borrowRecordsFieldDay.
  ///
  /// In zh, this message translates to:
  /// **'星期'**
  String get borrowRecordsFieldDay;

  /// No description provided for @borrowRecordsFieldNode.
  ///
  /// In zh, this message translates to:
  /// **'节次'**
  String get borrowRecordsFieldNode;

  /// No description provided for @borrowRecordsFieldRoom.
  ///
  /// In zh, this message translates to:
  /// **'教室'**
  String get borrowRecordsFieldRoom;

  /// No description provided for @borrowRecordsFieldCapacity.
  ///
  /// In zh, this message translates to:
  /// **'教室容量'**
  String get borrowRecordsFieldCapacity;

  /// No description provided for @borrowRecordsFieldRemarks.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get borrowRecordsFieldRemarks;

  /// No description provided for @dingtalkOriginalUrlLabel.
  ///
  /// In zh, this message translates to:
  /// **'原网址'**
  String get dingtalkOriginalUrlLabel;

  /// No description provided for @dingtalkOpenFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'无法打开钉钉'**
  String get dingtalkOpenFailedTitle;

  /// No description provided for @dingtalkOpenFailedHint.
  ///
  /// In zh, this message translates to:
  /// **'可复制原网址，稍后重新尝试。'**
  String get dingtalkOpenFailedHint;

  /// No description provided for @libraryLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载图书馆'**
  String get libraryLoading;

  /// No description provided for @libraryReload.
  ///
  /// In zh, this message translates to:
  /// **'重新加载图书馆'**
  String get libraryReload;

  /// No description provided for @libraryWebClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭页面'**
  String get libraryWebClose;

  /// No description provided for @libraryWebUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'这会儿打不开内置网页，等会儿再试。'**
  String get libraryWebUnavailable;

  /// No description provided for @libraryErrorExternalBrowser.
  ///
  /// In zh, this message translates to:
  /// **'无法打开外部浏览器。'**
  String get libraryErrorExternalBrowser;

  /// No description provided for @libraryErrorBlockedNavigation.
  ///
  /// In zh, this message translates to:
  /// **'已阻止非 HTTPS 或不受信任的页面跳转。'**
  String get libraryErrorBlockedNavigation;

  /// No description provided for @libraryErrorCertificate.
  ///
  /// In zh, this message translates to:
  /// **'图书馆连接证书验证失败，已停止加载。'**
  String get libraryErrorCertificate;

  /// No description provided for @libraryErrorLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'图书馆页面没加载出来。先看看网络，再试一次。'**
  String get libraryErrorLoadFailed;

  /// No description provided for @libraryErrorHttpFailed.
  ///
  /// In zh, this message translates to:
  /// **'图书馆这会儿给不了页面，等会儿再试。'**
  String get libraryErrorHttpFailed;

  /// No description provided for @libraryAutofillRequireLoginPage.
  ///
  /// In zh, this message translates to:
  /// **'请先进入本馆网页登录页，再使用自动填充。'**
  String get libraryAutofillRequireLoginPage;

  /// No description provided for @libraryAutofillDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'填充图书馆登录'**
  String get libraryAutofillDialogTitle;

  /// No description provided for @libraryAutofillAccountLabel.
  ///
  /// In zh, this message translates to:
  /// **'图书馆账号'**
  String get libraryAutofillAccountLabel;

  /// No description provided for @libraryAutofillPasswordLabel.
  ///
  /// In zh, this message translates to:
  /// **'图书馆密码'**
  String get libraryAutofillPasswordLabel;

  /// No description provided for @libraryAutofillRememberTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机加密保存图书馆密码'**
  String get libraryAutofillRememberTitle;

  /// No description provided for @libraryAutofillProtectionChecking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查本机密钥保护…'**
  String get libraryAutofillProtectionChecking;

  /// No description provided for @libraryAutofillProtectionUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'硬件密钥暂不可用，本次不保存密码'**
  String get libraryAutofillProtectionUnavailable;

  /// No description provided for @libraryAutofillProtectionGuest.
  ///
  /// In zh, this message translates to:
  /// **'未登录教务账号，本次不保存密码'**
  String get libraryAutofillProtectionGuest;

  /// No description provided for @libraryAutofillSubmit.
  ///
  /// In zh, this message translates to:
  /// **'仅填充，不登录'**
  String get libraryAutofillSubmit;

  /// No description provided for @libraryAutofillClearSaved.
  ///
  /// In zh, this message translates to:
  /// **'删除已保存的图书馆账密'**
  String get libraryAutofillClearSaved;

  /// No description provided for @libraryAutofillClearSavedFailed.
  ///
  /// In zh, this message translates to:
  /// **'已保存的图书馆账密还没删掉。等会儿再试一次。'**
  String get libraryAutofillClearSavedFailed;

  /// No description provided for @libraryAutofillClearSavedDone.
  ///
  /// In zh, this message translates to:
  /// **'已删除本机保存的图书馆账密。'**
  String get libraryAutofillClearSavedDone;

  /// No description provided for @libraryAutofillFilled.
  ///
  /// In zh, this message translates to:
  /// **'账密已填入；验证码和登录请在官方页面中自行完成。'**
  String get libraryAutofillFilled;

  /// No description provided for @libraryAutofillMissingFields.
  ///
  /// In zh, this message translates to:
  /// **'未找到唯一登录输入框，请直接在官方页面输入。'**
  String get libraryAutofillMissingFields;

  /// No description provided for @libraryAutofillPageLeftReenter.
  ///
  /// In zh, this message translates to:
  /// **'页面已离开本馆登录页，请重新进入后填充。'**
  String get libraryAutofillPageLeftReenter;

  /// No description provided for @libraryAutofillPageLeftNotFilled.
  ///
  /// In zh, this message translates to:
  /// **'页面已离开本馆登录页，未执行填充。'**
  String get libraryAutofillPageLeftNotFilled;

  /// No description provided for @libraryAutofillSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'图书馆账密没存进本机密钥保护。可以取消保存，或等会儿再试。'**
  String get libraryAutofillSaveFailed;

  /// No description provided for @libraryAutofillFailed.
  ///
  /// In zh, this message translates to:
  /// **'自动填充没完成。可以在官方页面手动输入。'**
  String get libraryAutofillFailed;

  /// No description provided for @libraryDefaultLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'默认登录说明'**
  String get libraryDefaultLoginTitle;

  /// No description provided for @libraryDefaultLoginBack.
  ///
  /// In zh, this message translates to:
  /// **'返回填充'**
  String get libraryDefaultLoginBack;

  /// No description provided for @libraryDefaultLoginCredentials.
  ///
  /// In zh, this message translates to:
  /// **'默认账号：学号\n默认密码：@Hatu+学号'**
  String get libraryDefaultLoginCredentials;

  /// No description provided for @libraryDefaultLoginNote.
  ///
  /// In zh, this message translates to:
  /// **'如果已修改密码，请使用修改后的密码。填写后仍需在图书馆官方页面自行完成登录。'**
  String get libraryDefaultLoginNote;

  /// No description provided for @libraryPasswordProtectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'图书馆密码保护'**
  String get libraryPasswordProtectionTitle;

  /// No description provided for @libraryPasswordProtectionBody.
  ///
  /// In zh, this message translates to:
  /// **'图书馆账密与教务账密独立。仅使用系统验证过的硬件密钥加密保存（StrongBox、TEE，或旧版系统无法进一步区分的硬件保护）；密文位于本机私有空间，不上传自建服务器，不随系统备份迁移。软件密钥设备不保存密码。只有你点击填充后，账密才会写入本馆官方登录页，不会自动提交。'**
  String get libraryPasswordProtectionBody;

  /// No description provided for @libraryPasswordProtectionDebugBody.
  ///
  /// In zh, this message translates to:
  /// **'图书馆账密与教务账密独立。优先使用本机硬件密钥加密保存，设备不支持时，debug 版改用软件加密；密文位于本机私有空间，不上传自建服务器，不随系统备份迁移。只有你点击填充后，账密才会写入本馆官方登录页，不会自动提交。'**
  String get libraryPasswordProtectionDebugBody;

  /// No description provided for @libraryPasswordProtectionDontSave.
  ///
  /// In zh, this message translates to:
  /// **'本次不保存'**
  String get libraryPasswordProtectionDontSave;

  /// No description provided for @libraryPasswordProtectionConfirm.
  ///
  /// In zh, this message translates to:
  /// **'了解并启用保存'**
  String get libraryPasswordProtectionConfirm;

  /// No description provided for @librarySeatQrTitle.
  ///
  /// In zh, this message translates to:
  /// **'图书馆官方二维码'**
  String get librarySeatQrTitle;

  /// No description provided for @librarySeatQrSemantics.
  ///
  /// In zh, this message translates to:
  /// **'图书馆公众号官方二维码'**
  String get librarySeatQrSemantics;

  /// No description provided for @librarySeatQrTapHint.
  ///
  /// In zh, this message translates to:
  /// **'点击二维码可放大查看或截图'**
  String get librarySeatQrTapHint;

  /// No description provided for @librarySeatQrViewerTitle.
  ///
  /// In zh, this message translates to:
  /// **'公众号二维码'**
  String get librarySeatQrViewerTitle;

  /// No description provided for @librarySeatSaveQr.
  ///
  /// In zh, this message translates to:
  /// **'保存二维码'**
  String get librarySeatSaveQr;

  /// No description provided for @librarySeatSavingQr.
  ///
  /// In zh, this message translates to:
  /// **'正在保存…'**
  String get librarySeatSavingQr;

  /// No description provided for @librarySeatSaveSuccess.
  ///
  /// In zh, this message translates to:
  /// **'二维码已保存到相册'**
  String get librarySeatSaveSuccess;

  /// No description provided for @librarySeatSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'二维码没保存上，再试一次；也可以点开二维码放大后截图。'**
  String get librarySeatSaveFailed;

  /// No description provided for @librarySeatSavePermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'未获得保存权限，可以点击二维码放大后截图；复制昵称和打开微信仍可使用。'**
  String get librarySeatSavePermissionDenied;

  /// No description provided for @librarySeatCopyNickname.
  ///
  /// In zh, this message translates to:
  /// **'复制公众号昵称'**
  String get librarySeatCopyNickname;

  /// No description provided for @librarySeatNicknameCopiedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已复制公众号昵称：{name}'**
  String librarySeatNicknameCopiedTemplate(String name);

  /// No description provided for @librarySeatOpenWeChat.
  ///
  /// In zh, this message translates to:
  /// **'打开微信'**
  String get librarySeatOpenWeChat;

  /// No description provided for @librarySeatOpenWeChatFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能打开微信，请确认已安装微信。你仍可保存二维码或复制公众号昵称。'**
  String get librarySeatOpenWeChatFailed;

  /// No description provided for @librarySeatHowToTitle.
  ///
  /// In zh, this message translates to:
  /// **'如何预约座位'**
  String get librarySeatHowToTitle;

  /// No description provided for @librarySeatExpandGuideSemantics.
  ///
  /// In zh, this message translates to:
  /// **'展开预约步骤'**
  String get librarySeatExpandGuideSemantics;

  /// No description provided for @librarySeatCollapseGuideSemantics.
  ///
  /// In zh, this message translates to:
  /// **'收起预约步骤'**
  String get librarySeatCollapseGuideSemantics;

  /// No description provided for @librarySeatHowToBody.
  ///
  /// In zh, this message translates to:
  /// **'打开微信后，可在扫一扫中从相册识别二维码，或搜索公众号昵称；进入公众号后选择『我的图书馆 → 座位预约』。'**
  String get librarySeatHowToBody;

  /// No description provided for @libraryAboutIntroduction.
  ///
  /// In zh, this message translates to:
  /// **'本馆介绍'**
  String get libraryAboutIntroduction;

  /// No description provided for @libraryAboutLayout.
  ///
  /// In zh, this message translates to:
  /// **'功能布局'**
  String get libraryAboutLayout;

  /// No description provided for @libraryAboutOpeningHours.
  ///
  /// In zh, this message translates to:
  /// **'开放时间'**
  String get libraryAboutOpeningHours;

  /// No description provided for @libraryAboutLoadingFallback.
  ///
  /// In zh, this message translates to:
  /// **'资料还在读取；如果一直出不来，等会儿再试。'**
  String get libraryAboutLoadingFallback;

  /// No description provided for @libraryImageFullscreenSemantics.
  ///
  /// In zh, this message translates to:
  /// **'全屏{title}'**
  String libraryImageFullscreenSemantics(String title);

  /// No description provided for @libraryImageScalePercent.
  ///
  /// In zh, this message translates to:
  /// **'缩放 {percent}%'**
  String libraryImageScalePercent(int percent);

  /// No description provided for @libraryImageClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭全屏图片'**
  String get libraryImageClose;

  /// No description provided for @libraryImageHint.
  ///
  /// In zh, this message translates to:
  /// **'双指缩放 · 轻点关闭'**
  String get libraryImageHint;

  /// No description provided for @libraryDatabasesGuideTitle.
  ///
  /// In zh, this message translates to:
  /// **'数据库使用说明'**
  String get libraryDatabasesGuideTitle;

  /// No description provided for @libraryDatabasesGuideStep1Title.
  ///
  /// In zh, this message translates to:
  /// **'1. 安装应用'**
  String get libraryDatabasesGuideStep1Title;

  /// No description provided for @libraryDatabasesGuideStep1Body.
  ///
  /// In zh, this message translates to:
  /// **'在手机应用商店搜索“全球学术快报”并安装。'**
  String get libraryDatabasesGuideStep1Body;

  /// No description provided for @libraryDatabasesGuideStep2Title.
  ///
  /// In zh, this message translates to:
  /// **'2. 注册登录'**
  String get libraryDatabasesGuideStep2Title;

  /// No description provided for @libraryDatabasesGuideStep2Body.
  ///
  /// In zh, this message translates to:
  /// **'打开应用后用手机号注册，也可选择微信、QQ 或微博登录。'**
  String get libraryDatabasesGuideStep2Body;

  /// No description provided for @libraryDatabasesGuideStep3Title.
  ///
  /// In zh, this message translates to:
  /// **'3. 立即关联'**
  String get libraryDatabasesGuideStep3Title;

  /// No description provided for @libraryDatabasesGuideStep3Body.
  ///
  /// In zh, this message translates to:
  /// **'进入“我的”，点击“立即关联”。'**
  String get libraryDatabasesGuideStep3Body;

  /// No description provided for @libraryDatabasesGuideStep4Title.
  ///
  /// In zh, this message translates to:
  /// **'4. 使用机构账户下载'**
  String get libraryDatabasesGuideStep4Title;

  /// No description provided for @libraryDatabasesGuideStep4Body.
  ///
  /// In zh, this message translates to:
  /// **'在关联页面打开“使用机构账户下载”开关。'**
  String get libraryDatabasesGuideStep4Body;

  /// No description provided for @libraryDatabasesGuideStep5Title.
  ///
  /// In zh, this message translates to:
  /// **'5. 位置关联'**
  String get libraryDatabasesGuideStep5Title;

  /// No description provided for @libraryDatabasesGuideStep5Body.
  ///
  /// In zh, this message translates to:
  /// **'选择“位置关联”，在校内（办公区域附近）完成机构绑定；关联后可在校外下载知网文献。'**
  String get libraryDatabasesGuideStep5Body;

  /// No description provided for @libraryDatabasesGuideFallback.
  ///
  /// In zh, this message translates to:
  /// **'关联失败时，可返回数据库列表改用“中国知网”网页版。'**
  String get libraryDatabasesGuideFallback;

  /// No description provided for @libraryDatabaseLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在加载数据库'**
  String get libraryDatabaseLoading;

  /// No description provided for @libraryDatabaseReload.
  ///
  /// In zh, this message translates to:
  /// **'重新加载'**
  String get libraryDatabaseReload;

  /// No description provided for @libraryDatabaseOpenLinkFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开该链接。'**
  String get libraryDatabaseOpenLinkFailed;

  /// No description provided for @libraryDatabaseErrorBlockedNavigation.
  ///
  /// In zh, this message translates to:
  /// **'已阻止不受信任的链接跳转。'**
  String get libraryDatabaseErrorBlockedNavigation;

  /// No description provided for @libraryDatabaseErrorCertificate.
  ///
  /// In zh, this message translates to:
  /// **'数据库连接证书验证失败，已停止加载。'**
  String get libraryDatabaseErrorCertificate;

  /// No description provided for @libraryDatabaseErrorLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'页面没加载出来。先看看网络，再试一次。'**
  String get libraryDatabaseErrorLoadFailed;

  /// No description provided for @libraryDatabaseErrorHttpFailed.
  ///
  /// In zh, this message translates to:
  /// **'数据库这会儿给不了页面，等会儿再试。'**
  String get libraryDatabaseErrorHttpFailed;

  /// No description provided for @homeworkItyxbLogin.
  ///
  /// In zh, this message translates to:
  /// **'登录传智'**
  String get homeworkItyxbLogin;

  /// No description provided for @homeworkCxLoginHint.
  ///
  /// In zh, this message translates to:
  /// **'扫码或输入账号密码，登录后自动返回。'**
  String get homeworkCxLoginHint;

  /// No description provided for @homeworkItyxbLoginHint.
  ///
  /// In zh, this message translates to:
  /// **'扫码或输入账号密码，登录后自动返回。'**
  String get homeworkItyxbLoginHint;

  /// No description provided for @homeworkLoginComplete.
  ///
  /// In zh, this message translates to:
  /// **'登录完成'**
  String get homeworkLoginComplete;

  /// No description provided for @homeworkCourseTasks.
  ///
  /// In zh, this message translates to:
  /// **'课程任务'**
  String get homeworkCourseTasks;

  /// No description provided for @homeworkTaskDetails.
  ///
  /// In zh, this message translates to:
  /// **'作业详情'**
  String get homeworkTaskDetails;

  /// No description provided for @homeworkNoCourses.
  ///
  /// In zh, this message translates to:
  /// **'暂无课程'**
  String get homeworkNoCourses;

  /// No description provided for @homeworkNoTasks.
  ///
  /// In zh, this message translates to:
  /// **'该课程暂无任务'**
  String get homeworkNoTasks;

  /// No description provided for @homeworkTaskUnnamed.
  ///
  /// In zh, this message translates to:
  /// **'未命名任务'**
  String get homeworkTaskUnnamed;

  /// No description provided for @homeworkTaskUrlUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'此任务暂无可用的网页地址。'**
  String get homeworkTaskUrlUnavailable;

  /// No description provided for @homeworkCxPartialFailure.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程未能同步，列表可能不全'**
  String homeworkCxPartialFailure(int count);

  /// No description provided for @homeworkSyncFailedWithData.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，以下为上次结果'**
  String get homeworkSyncFailedWithData;

  /// No description provided for @homeworkItyxbCanRelogin.
  ///
  /// In zh, this message translates to:
  /// **'已保存账号密码，会话过期后可自动登录。'**
  String get homeworkItyxbCanRelogin;

  /// No description provided for @homeworkItyxbInvalidCredentials.
  ///
  /// In zh, this message translates to:
  /// **'传智账号或密码不对，没有保存自动登录凭据。'**
  String get homeworkItyxbInvalidCredentials;

  /// No description provided for @homeworkExam.
  ///
  /// In zh, this message translates to:
  /// **'考试 · {title}'**
  String homeworkExam(String title);

  /// No description provided for @homeworkDeadlinePattern.
  ///
  /// In zh, this message translates to:
  /// **'MM-dd HH:mm'**
  String get homeworkDeadlinePattern;

  /// No description provided for @homeworkDueWithinHours.
  ///
  /// In zh, this message translates to:
  /// **'{date} 截止 · 剩 {hours} 小时'**
  String homeworkDueWithinHours(String date, int hours);

  /// No description provided for @homeworkDueAt.
  ///
  /// In zh, this message translates to:
  /// **'{date} 截止'**
  String homeworkDueAt(String date);

  /// No description provided for @homeworkExpiredAt.
  ///
  /// In zh, this message translates to:
  /// **'{date} 已截止'**
  String homeworkExpiredAt(String date);

  /// No description provided for @homeworkDeadlineWithStatus.
  ///
  /// In zh, this message translates to:
  /// **'{deadline} · {status}'**
  String homeworkDeadlineWithStatus(String deadline, String status);

  /// No description provided for @homeworkNotStarted.
  ///
  /// In zh, this message translates to:
  /// **'未开始'**
  String get homeworkNotStarted;

  /// No description provided for @homeworkInProgress.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get homeworkInProgress;

  /// No description provided for @homeworkEnded.
  ///
  /// In zh, this message translates to:
  /// **'已结束'**
  String get homeworkEnded;

  /// No description provided for @homeworkExpiredUnsubmitted.
  ///
  /// In zh, this message translates to:
  /// **'已截止 · 未交'**
  String get homeworkExpiredUnsubmitted;

  /// No description provided for @homeworkSubmitted.
  ///
  /// In zh, this message translates to:
  /// **'已交卷'**
  String get homeworkSubmitted;

  /// No description provided for @homeworkScored.
  ///
  /// In zh, this message translates to:
  /// **'已交卷 · {score} 分'**
  String homeworkScored(String score);

  /// No description provided for @homeworkDueSoon.
  ///
  /// In zh, this message translates to:
  /// **'有作业将在 48 小时内截止'**
  String get homeworkDueSoon;

  /// No description provided for @coreHomeworkSourceAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get coreHomeworkSourceAll;

  /// No description provided for @homeworkPlatformCourseTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{platform} · {course}'**
  String homeworkPlatformCourseTemplate(String platform, String course);

  /// No description provided for @homeworkAllNeedLogin.
  ///
  /// In zh, this message translates to:
  /// **'暂未登录平台，登录后自动汇总作业'**
  String get homeworkAllNeedLogin;

  /// No description provided for @homeworkAllPlatformMissing.
  ///
  /// In zh, this message translates to:
  /// **'{platform}未登录，登录后一并汇总未完成作业'**
  String homeworkAllPlatformMissing(String platform);

  /// No description provided for @homeworkAllLoginNow.
  ///
  /// In zh, this message translates to:
  /// **'去登录'**
  String get homeworkAllLoginNow;

  /// No description provided for @homeworkPlatformSyncFailed.
  ///
  /// In zh, this message translates to:
  /// **'{platform} 没同步上'**
  String homeworkPlatformSyncFailed(String platform);

  /// No description provided for @homeworkPlatformSyncFailedWithData.
  ///
  /// In zh, this message translates to:
  /// **'{platform}同步失败，以下为上次结果'**
  String homeworkPlatformSyncFailedWithData(String platform);

  /// No description provided for @profileEditIdentityHint.
  ///
  /// In zh, this message translates to:
  /// **'换个昵称或头像'**
  String get profileEditIdentityHint;

  /// No description provided for @featureLayoutCardAction.
  ///
  /// In zh, this message translates to:
  /// **'切换为宫格视图'**
  String get featureLayoutCardAction;

  /// No description provided for @featureLayoutListAction.
  ///
  /// In zh, this message translates to:
  /// **'切换为列表视图'**
  String get featureLayoutListAction;

  /// No description provided for @scheduleViewCalendar.
  ///
  /// In zh, this message translates to:
  /// **'日历'**
  String get scheduleViewCalendar;

  /// No description provided for @scheduleViewQuadrant.
  ///
  /// In zh, this message translates to:
  /// **'四象限'**
  String get scheduleViewQuadrant;

  /// No description provided for @scheduleAddAction.
  ///
  /// In zh, this message translates to:
  /// **'新建日程'**
  String get scheduleAddAction;

  /// No description provided for @scheduleEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑日程'**
  String get scheduleEditTitle;

  /// No description provided for @scheduleBackToToday.
  ///
  /// In zh, this message translates to:
  /// **'回到今天'**
  String get scheduleBackToToday;

  /// No description provided for @scheduleDateMonthDayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日'**
  String scheduleDateMonthDayTemplate(int month, int day);

  /// No description provided for @scheduleDateYearMonthDayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{year}年{month}月{day}日'**
  String scheduleDateYearMonthDayTemplate(int year, int month, int day);

  /// No description provided for @scheduleDateWithWeekdayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{date} · {weekday}'**
  String scheduleDateWithWeekdayTemplate(String date, String weekday);

  /// No description provided for @scheduleRepeatNone.
  ///
  /// In zh, this message translates to:
  /// **'不重复'**
  String get scheduleRepeatNone;

  /// No description provided for @scheduleRepeatDaily.
  ///
  /// In zh, this message translates to:
  /// **'每天'**
  String get scheduleRepeatDaily;

  /// No description provided for @scheduleRepeatWeekly.
  ///
  /// In zh, this message translates to:
  /// **'每周'**
  String get scheduleRepeatWeekly;

  /// No description provided for @scheduleRepeatWeeklyDaysTemplate.
  ///
  /// In zh, this message translates to:
  /// **'每周{days}'**
  String scheduleRepeatWeeklyDaysTemplate(String days);

  /// No description provided for @scheduleRepeatBiweekly.
  ///
  /// In zh, this message translates to:
  /// **'每两周'**
  String get scheduleRepeatBiweekly;

  /// No description provided for @scheduleRepeatMonthly.
  ///
  /// In zh, this message translates to:
  /// **'每月'**
  String get scheduleRepeatMonthly;

  /// No description provided for @scheduleRepeatYearly.
  ///
  /// In zh, this message translates to:
  /// **'每年'**
  String get scheduleRepeatYearly;

  /// No description provided for @scheduleQuadrantImportantUrgent.
  ///
  /// In zh, this message translates to:
  /// **'重要且紧急'**
  String get scheduleQuadrantImportantUrgent;

  /// No description provided for @scheduleQuadrantImportant.
  ///
  /// In zh, this message translates to:
  /// **'重要不紧急'**
  String get scheduleQuadrantImportant;

  /// No description provided for @scheduleQuadrantUrgent.
  ///
  /// In zh, this message translates to:
  /// **'紧急不重要'**
  String get scheduleQuadrantUrgent;

  /// No description provided for @scheduleQuadrantNeither.
  ///
  /// In zh, this message translates to:
  /// **'不重要不紧急'**
  String get scheduleQuadrantNeither;

  /// No description provided for @scheduleQuadrantEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无'**
  String get scheduleQuadrantEmpty;

  /// No description provided for @scheduleCategoryHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get scheduleCategoryHomework;

  /// No description provided for @scheduleCategoryExam.
  ///
  /// In zh, this message translates to:
  /// **'考试'**
  String get scheduleCategoryExam;

  /// No description provided for @scheduleCategoryLife.
  ///
  /// In zh, this message translates to:
  /// **'生活'**
  String get scheduleCategoryLife;

  /// No description provided for @scheduleCategoryOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get scheduleCategoryOther;

  /// No description provided for @scheduleCategoryAdd.
  ///
  /// In zh, this message translates to:
  /// **'新建分类'**
  String get scheduleCategoryAdd;

  /// No description provided for @scheduleCategoryInputHint.
  ///
  /// In zh, this message translates to:
  /// **'输入新分类名称'**
  String get scheduleCategoryInputHint;

  /// No description provided for @scheduleCategoryAddConfirm.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get scheduleCategoryAddConfirm;

  /// No description provided for @scheduleReminderNone.
  ///
  /// In zh, this message translates to:
  /// **'不提醒'**
  String get scheduleReminderNone;

  /// No description provided for @scheduleReminderOnTime.
  ///
  /// In zh, this message translates to:
  /// **'准时'**
  String get scheduleReminderOnTime;

  /// No description provided for @scheduleReminderBeforeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'提前 {minutes} 分钟'**
  String scheduleReminderBeforeTemplate(int minutes);

  /// No description provided for @scheduleUntitled.
  ///
  /// In zh, this message translates to:
  /// **'未命名日程'**
  String get scheduleUntitled;

  /// No description provided for @scheduleDayEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这一天还没有日程'**
  String get scheduleDayEmpty;

  /// No description provided for @scheduleMarkDoneSemantics.
  ///
  /// In zh, this message translates to:
  /// **'标记完成，{title}'**
  String scheduleMarkDoneSemantics(String title);

  /// No description provided for @scheduleDeleteTaskSemantics.
  ///
  /// In zh, this message translates to:
  /// **'删除 {title}'**
  String scheduleDeleteTaskSemantics(String title);

  /// No description provided for @scheduleDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get scheduleDeleteAction;

  /// No description provided for @scheduleDeletedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已删除「{title}」'**
  String scheduleDeletedTemplate(String title);

  /// No description provided for @scheduleUndoAction.
  ///
  /// In zh, this message translates to:
  /// **'撤销'**
  String get scheduleUndoAction;

  /// No description provided for @scheduleGuestNotice.
  ///
  /// In zh, this message translates to:
  /// **'当前未登录，日程仅在本次会话中保留，登录后按账号独立保存。'**
  String get scheduleGuestNotice;

  /// No description provided for @scheduleSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'日程没保存上，再试一次。'**
  String get scheduleSaveFailed;

  /// No description provided for @scheduleReloadAction.
  ///
  /// In zh, this message translates to:
  /// **'重新加载'**
  String get scheduleReloadAction;

  /// No description provided for @scheduleFieldTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get scheduleFieldTitle;

  /// No description provided for @scheduleTitleHint.
  ///
  /// In zh, this message translates to:
  /// **'输入日程标题'**
  String get scheduleTitleHint;

  /// No description provided for @scheduleFieldDate.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get scheduleFieldDate;

  /// No description provided for @scheduleFieldTime.
  ///
  /// In zh, this message translates to:
  /// **'时间'**
  String get scheduleFieldTime;

  /// No description provided for @scheduleTimeHour.
  ///
  /// In zh, this message translates to:
  /// **'小时'**
  String get scheduleTimeHour;

  /// No description provided for @scheduleTimeMinute.
  ///
  /// In zh, this message translates to:
  /// **'分钟'**
  String get scheduleTimeMinute;

  /// No description provided for @scheduleTimeApply.
  ///
  /// In zh, this message translates to:
  /// **'使用此时间'**
  String get scheduleTimeApply;

  /// No description provided for @scheduleTimeInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入 0–23 小时和 0–59 分钟'**
  String get scheduleTimeInvalid;

  /// No description provided for @scheduleFieldQuadrant.
  ///
  /// In zh, this message translates to:
  /// **'象限'**
  String get scheduleFieldQuadrant;

  /// No description provided for @scheduleFieldReminder.
  ///
  /// In zh, this message translates to:
  /// **'提前提醒'**
  String get scheduleFieldReminder;

  /// No description provided for @scheduleFieldCategory.
  ///
  /// In zh, this message translates to:
  /// **'分类'**
  String get scheduleFieldCategory;

  /// No description provided for @scheduleFieldRepeat.
  ///
  /// In zh, this message translates to:
  /// **'重复'**
  String get scheduleFieldRepeat;

  /// No description provided for @scheduleFieldCourse.
  ///
  /// In zh, this message translates to:
  /// **'关联课程'**
  String get scheduleFieldCourse;

  /// No description provided for @scheduleFieldNote.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get scheduleFieldNote;

  /// No description provided for @scheduleNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'补充地点、材料或说明'**
  String get scheduleNoteHint;

  /// No description provided for @scheduleFieldSubtasks.
  ///
  /// In zh, this message translates to:
  /// **'子项'**
  String get scheduleFieldSubtasks;

  /// No description provided for @scheduleSubtaskHint.
  ///
  /// In zh, this message translates to:
  /// **'输入子项内容'**
  String get scheduleSubtaskHint;

  /// No description provided for @scheduleSubtaskDeleteSemantics.
  ///
  /// In zh, this message translates to:
  /// **'删除子项 {title}'**
  String scheduleSubtaskDeleteSemantics(String title);

  /// No description provided for @scheduleSubtaskToggleSemantics.
  ///
  /// In zh, this message translates to:
  /// **'切换子项完成状态，{title}'**
  String scheduleSubtaskToggleSemantics(String title);

  /// No description provided for @scheduleDeleteTaskButton.
  ///
  /// In zh, this message translates to:
  /// **'删除日程'**
  String get scheduleDeleteTaskButton;

  /// No description provided for @scheduleDeleteConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'删除后无法恢复，需要重新创建。'**
  String get scheduleDeleteConfirmBody;

  /// No description provided for @scheduleDeleteConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'确认删除'**
  String get scheduleDeleteConfirmAction;

  /// No description provided for @scheduleImportInputHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：明天下午三点交实验报告，周五上午十点高数小测'**
  String get scheduleImportInputHint;

  /// No description provided for @scheduleImportingHint.
  ///
  /// In zh, this message translates to:
  /// **'正在整理成日程…'**
  String get scheduleImportingHint;

  /// No description provided for @scheduleImportPreviewHint.
  ///
  /// In zh, this message translates to:
  /// **'勾选要加入的日程。点开可修改，点击「加入日程」后保存。'**
  String get scheduleImportPreviewHint;

  /// No description provided for @scheduleImportConfirm.
  ///
  /// In zh, this message translates to:
  /// **'加入日程'**
  String get scheduleImportConfirm;

  /// No description provided for @scheduleImportErrorMissingKey.
  ///
  /// In zh, this message translates to:
  /// **'请先在 AI 设置中配置供应商、模型和 API Key。'**
  String get scheduleImportErrorMissingKey;

  /// No description provided for @scheduleImportErrorInvalidEndpoint.
  ///
  /// In zh, this message translates to:
  /// **'接口地址必须是 https。'**
  String get scheduleImportErrorInvalidEndpoint;

  /// No description provided for @scheduleImportErrorInvalidModel.
  ///
  /// In zh, this message translates to:
  /// **'请先在设置中填写服务端模型名。'**
  String get scheduleImportErrorInvalidModel;

  /// No description provided for @scheduleImportErrorMissingContent.
  ///
  /// In zh, this message translates to:
  /// **'接口返回里没有可用的内容。'**
  String get scheduleImportErrorMissingContent;

  /// No description provided for @scheduleImportErrorNoTasks.
  ///
  /// In zh, this message translates to:
  /// **'没认出日程，换个说法再试。'**
  String get scheduleImportErrorNoTasks;

  /// No description provided for @scheduleImportErrorRejectedKey.
  ///
  /// In zh, this message translates to:
  /// **'API Key 被拒绝。'**
  String get scheduleImportErrorRejectedKey;

  /// No description provided for @scheduleImportErrorRejectedKeyCode.
  ///
  /// In zh, this message translates to:
  /// **'API Key 被拒绝（{code}）。'**
  String scheduleImportErrorRejectedKeyCode(int code);

  /// No description provided for @scheduleImportErrorQuota.
  ///
  /// In zh, this message translates to:
  /// **'用得太勤了，或者额度见底了。等会儿再试。'**
  String get scheduleImportErrorQuota;

  /// No description provided for @scheduleImportErrorServer.
  ///
  /// In zh, this message translates to:
  /// **'AI 这会儿罢工了，等会儿再试。'**
  String get scheduleImportErrorServer;

  /// No description provided for @scheduleImportErrorServerCode.
  ///
  /// In zh, this message translates to:
  /// **'服务端暂时不可用（{code}）。'**
  String scheduleImportErrorServerCode(int code);

  /// No description provided for @scheduleImportErrorHttpCode.
  ///
  /// In zh, this message translates to:
  /// **'请求失败（{code}）。'**
  String scheduleImportErrorHttpCode(int code);

  /// No description provided for @scheduleImportErrorHttpDetail.
  ///
  /// In zh, this message translates to:
  /// **'请求失败（{code}）：{detail}'**
  String scheduleImportErrorHttpDetail(int code, String detail);

  /// No description provided for @scheduleImportErrorDns.
  ///
  /// In zh, this message translates to:
  /// **'连不上 AI。检查网络，或者看看地址有没有填错。'**
  String get scheduleImportErrorDns;

  /// No description provided for @scheduleImportErrorTimeout.
  ///
  /// In zh, this message translates to:
  /// **'AI 半天没动静，等会儿再试。'**
  String get scheduleImportErrorTimeout;

  /// No description provided for @scheduleImportErrorNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络不太对。先看看网络，再试一次。'**
  String get scheduleImportErrorNetwork;

  /// No description provided for @scheduleImportErrorGeneric.
  ///
  /// In zh, this message translates to:
  /// **'这次没整理成日程，等会儿再试。'**
  String get scheduleImportErrorGeneric;

  /// No description provided for @reminderMasterSwitch.
  ///
  /// In zh, this message translates to:
  /// **'课程提醒总开关'**
  String get reminderMasterSwitch;

  /// No description provided for @reminderMasterSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'为当前账号的未来课程安排本地提醒'**
  String get reminderMasterSubtitle;

  /// No description provided for @reminderMasterEnabledHint.
  ///
  /// In zh, this message translates to:
  /// **'按下方节点安排；是否送达取决于通知权限'**
  String get reminderMasterEnabledHint;

  /// No description provided for @reminderMasterDisabledHint.
  ///
  /// In zh, this message translates to:
  /// **'已停止未来计划及现有课程提醒'**
  String get reminderMasterDisabledHint;

  /// No description provided for @reminderNodesTitle.
  ///
  /// In zh, this message translates to:
  /// **'提前提醒节点'**
  String get reminderNodesTitle;

  /// No description provided for @reminderNodesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'对所有课程生效'**
  String get reminderNodesSubtitle;

  /// No description provided for @reminderNodesSelectedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已选：{nodes}'**
  String reminderNodesSelectedTemplate(String nodes);

  /// No description provided for @reminderNodesSeparator.
  ///
  /// In zh, this message translates to:
  /// **'、'**
  String get reminderNodesSeparator;

  /// No description provided for @reminderNodeCustomLabel.
  ///
  /// In zh, this message translates to:
  /// **'自定义提前分钟（1–120）'**
  String get reminderNodeCustomLabel;

  /// No description provided for @reminderNodeAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义节点'**
  String get reminderNodeAdd;

  /// No description provided for @reminderNodeMinuteRange.
  ///
  /// In zh, this message translates to:
  /// **'请输入 1–120 的整数分钟'**
  String get reminderNodeMinuteRange;

  /// No description provided for @reminderNodeLimit.
  ///
  /// In zh, this message translates to:
  /// **'最多设置 4 个不同提醒节点'**
  String get reminderNodeLimit;

  /// No description provided for @reminderNodeDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'该提醒节点已存在'**
  String get reminderNodeDuplicate;

  /// No description provided for @reminderNodeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'至少保留一个提醒节点'**
  String get reminderNodeEmpty;

  /// No description provided for @reminderLiveUpdates.
  ///
  /// In zh, this message translates to:
  /// **'实时活动'**
  String get reminderLiveUpdates;

  /// No description provided for @reminderLiveUpdatesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在课前最多 30 分钟尝试系统胶囊；关闭不影响普通提醒'**
  String get reminderLiveUpdatesSubtitle;

  /// No description provided for @reminderHideDetails.
  ///
  /// In zh, this message translates to:
  /// **'锁屏隐藏详情'**
  String get reminderHideDetails;

  /// No description provided for @reminderHideDetailsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'使用通用提示，隐藏课程名和地点；最终显示受系统限制'**
  String get reminderHideDetailsSubtitle;

  /// No description provided for @reminderPermissionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'通知与权限'**
  String get reminderPermissionsTitle;

  /// No description provided for @reminderNotificationsLabel.
  ///
  /// In zh, this message translates to:
  /// **'通知权限'**
  String get reminderNotificationsLabel;

  /// No description provided for @reminderNotificationsAllowed.
  ///
  /// In zh, this message translates to:
  /// **'已允许'**
  String get reminderNotificationsAllowed;

  /// No description provided for @reminderNotificationsDenied.
  ///
  /// In zh, this message translates to:
  /// **'未允许，课程提醒无法展示'**
  String get reminderNotificationsDenied;

  /// No description provided for @reminderNotificationsAllow.
  ///
  /// In zh, this message translates to:
  /// **'允许通知'**
  String get reminderNotificationsAllow;

  /// No description provided for @reminderNotificationsSettings.
  ///
  /// In zh, this message translates to:
  /// **'系统通知设置'**
  String get reminderNotificationsSettings;

  /// No description provided for @reminderChannelLabel.
  ///
  /// In zh, this message translates to:
  /// **'课程提醒渠道'**
  String get reminderChannelLabel;

  /// No description provided for @reminderChannelEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get reminderChannelEnabled;

  /// No description provided for @reminderChannelDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭，课程提醒无法展示'**
  String get reminderChannelDisabled;

  /// No description provided for @reminderExactAlarmLabel.
  ///
  /// In zh, this message translates to:
  /// **'精确提醒'**
  String get reminderExactAlarmLabel;

  /// No description provided for @reminderExactAlarmAllowed.
  ///
  /// In zh, this message translates to:
  /// **'已获准；深度休眠仍可能延迟密集节点'**
  String get reminderExactAlarmAllowed;

  /// No description provided for @reminderExactAlarmDenied.
  ///
  /// In zh, this message translates to:
  /// **'未获准，提醒可能延迟'**
  String get reminderExactAlarmDenied;

  /// No description provided for @reminderExactAlarmSettings.
  ///
  /// In zh, this message translates to:
  /// **'闹钟与提醒权限'**
  String get reminderExactAlarmSettings;

  /// No description provided for @reminderLiveLabel.
  ///
  /// In zh, this message translates to:
  /// **'实时活动状态'**
  String get reminderLiveLabel;

  /// No description provided for @reminderLiveMasterOff.
  ///
  /// In zh, this message translates to:
  /// **'总开关已关闭'**
  String get reminderLiveMasterOff;

  /// No description provided for @reminderLiveDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭；普通提醒独立运行'**
  String get reminderLiveDisabled;

  /// No description provided for @reminderLiveUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'系统不支持标准提升，使用普通通知'**
  String get reminderLiveUnsupported;

  /// No description provided for @reminderLiveNotAllowed.
  ///
  /// In zh, this message translates to:
  /// **'系统未允许提升，使用普通通知'**
  String get reminderLiveNotAllowed;

  /// No description provided for @reminderLiveAllowed.
  ///
  /// In zh, this message translates to:
  /// **'已允许请求提升，是否展示胶囊由系统决定'**
  String get reminderLiveAllowed;

  /// No description provided for @reminderLiveSettings.
  ///
  /// In zh, this message translates to:
  /// **'实时活动系统设置'**
  String get reminderLiveSettings;

  /// No description provided for @reminderPromotableLabel.
  ///
  /// In zh, this message translates to:
  /// **'通知提升特征'**
  String get reminderPromotableLabel;

  /// No description provided for @reminderPromotableYes.
  ///
  /// In zh, this message translates to:
  /// **'已具备，不代表已展示胶囊'**
  String get reminderPromotableYes;

  /// No description provided for @reminderPromotableNo.
  ///
  /// In zh, this message translates to:
  /// **'不具备，当前使用普通通知'**
  String get reminderPromotableNo;

  /// No description provided for @reminderPromotableUnknown.
  ///
  /// In zh, this message translates to:
  /// **'尚无活动通知可检查'**
  String get reminderPromotableUnknown;

  /// No description provided for @reminderPromotedLabel.
  ///
  /// In zh, this message translates to:
  /// **'系统提升标记'**
  String get reminderPromotedLabel;

  /// No description provided for @reminderPromotedYes.
  ///
  /// In zh, this message translates to:
  /// **'系统已返回提升标记；最终可见效果以设备为准'**
  String get reminderPromotedYes;

  /// No description provided for @reminderPromotedNo.
  ///
  /// In zh, this message translates to:
  /// **'未观察到提升标记'**
  String get reminderPromotedNo;

  /// No description provided for @reminderDataLabel.
  ///
  /// In zh, this message translates to:
  /// **'课表数据'**
  String get reminderDataLabel;

  /// No description provided for @reminderDataNoAccount.
  ///
  /// In zh, this message translates to:
  /// **'未登录，课程提醒暂停'**
  String get reminderDataNoAccount;

  /// No description provided for @reminderDataNoSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'还没有同步成功的课表'**
  String get reminderDataNoSnapshot;

  /// No description provided for @reminderDataNoSemester.
  ///
  /// In zh, this message translates to:
  /// **'课表缺少学期信息'**
  String get reminderDataNoSemester;

  /// No description provided for @reminderDataTodayNotCovered.
  ///
  /// In zh, this message translates to:
  /// **'当前学期数据未覆盖今天'**
  String get reminderDataTodayNotCovered;

  /// No description provided for @reminderMissingTimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'时间待确认'**
  String get reminderMissingTimeLabel;

  /// No description provided for @reminderMissingTimeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程无法确定开课时间，已跳过定时提醒'**
  String reminderMissingTimeTemplate(int count);

  /// No description provided for @reminderWhyTitle.
  ///
  /// In zh, this message translates to:
  /// **'为什么没收到提醒？'**
  String get reminderWhyTitle;

  /// No description provided for @reminderWhyBody.
  ///
  /// In zh, this message translates to:
  /// **'系统负责卡片、胶囊及动画。每个节点尝试提醒，上课即撤下；休眠、免打扰、强行停止和厂商限制可能影响投递。重新打开后只恢复未来节点，不补发过期提醒。'**
  String get reminderWhyBody;

  /// No description provided for @reminderSettingsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取课程提醒设置'**
  String get reminderSettingsLoadFailed;

  /// No description provided for @reminderSettingsSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'课程提醒设置没保存上，再试一次。'**
  String get reminderSettingsSaveFailed;

  /// No description provided for @reminderSystemSettingsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'系统没有提供此设置入口，请在系统设置中查看湖应通权限。'**
  String get reminderSystemSettingsUnavailable;

  /// No description provided for @reminderGuideTitle.
  ///
  /// In zh, this message translates to:
  /// **'课程提醒通知授权'**
  String get reminderGuideTitle;

  /// No description provided for @reminderGuideBody.
  ///
  /// In zh, this message translates to:
  /// **'课表已同步。允许通知后，可在上课前按设置节点提醒。系统实时活动是否展示仍由设备决定。'**
  String get reminderGuideBody;

  /// No description provided for @reminderGuideNote.
  ///
  /// In zh, this message translates to:
  /// **'默认提前 15 分钟；可在「设置 › 课程提醒」修改或关闭。'**
  String get reminderGuideNote;

  /// No description provided for @reminderGuideDecline.
  ///
  /// In zh, this message translates to:
  /// **'暂不授权'**
  String get reminderGuideDecline;

  /// No description provided for @reminderGuideAllow.
  ///
  /// In zh, this message translates to:
  /// **'允许课程通知'**
  String get reminderGuideAllow;

  /// No description provided for @pluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件'**
  String get pluginsTitle;

  /// No description provided for @pluginsImportAction.
  ///
  /// In zh, this message translates to:
  /// **'导入插件'**
  String get pluginsImportAction;

  /// No description provided for @pluginsGoManageAction.
  ///
  /// In zh, this message translates to:
  /// **'前往插件管理'**
  String get pluginsGoManageAction;

  /// No description provided for @pluginHookFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件「{name}」Hook 异常，建议停用或卸载该插件'**
  String pluginHookFailed(String name);

  /// No description provided for @pluginHookManualInput.
  ///
  /// In zh, this message translates to:
  /// **'此操作不支持预填参数，请手动填写'**
  String get pluginHookManualInput;

  /// No description provided for @pluginMountScheduleMenu.
  ///
  /// In zh, this message translates to:
  /// **'日程菜单'**
  String get pluginMountScheduleMenu;

  /// No description provided for @pluginsPlanTitle.
  ///
  /// In zh, this message translates to:
  /// **'确认插件变更'**
  String get pluginsPlanTitle;

  /// No description provided for @pluginsPlanEnable.
  ///
  /// In zh, this message translates to:
  /// **'启用「{name}」'**
  String pluginsPlanEnable(String name);

  /// No description provided for @pluginsPlanDisable.
  ///
  /// In zh, this message translates to:
  /// **'停用「{name}」'**
  String pluginsPlanDisable(String name);

  /// No description provided for @pluginsPlanAffected.
  ///
  /// In zh, this message translates to:
  /// **'以下插件将停用'**
  String get pluginsPlanAffected;

  /// No description provided for @pluginsPlanMissing.
  ///
  /// In zh, this message translates to:
  /// **'这个插件想接入的位置没找到'**
  String get pluginsPlanMissing;

  /// No description provided for @pluginsHookTarget.
  ///
  /// In zh, this message translates to:
  /// **'接入位置'**
  String get pluginsHookTarget;

  /// No description provided for @pluginsHookAppearance.
  ///
  /// In zh, this message translates to:
  /// **'改外观'**
  String get pluginsHookAppearance;

  /// No description provided for @pluginsHookClick.
  ///
  /// In zh, this message translates to:
  /// **'改点击动作'**
  String get pluginsHookClick;

  /// No description provided for @pluginsHookBlock.
  ///
  /// In zh, this message translates to:
  /// **'换掉整个入口'**
  String get pluginsHookBlock;

  /// No description provided for @pluginsHookInstallStopped.
  ///
  /// In zh, this message translates to:
  /// **'这个插件会改动入口，所以先不启用。确认接入位置没问题后再开。'**
  String get pluginsHookInstallStopped;

  /// No description provided for @pluginsUpdateStopped.
  ///
  /// In zh, this message translates to:
  /// **'此次更新将停用当前插件，更新后需手动启用。'**
  String get pluginsUpdateStopped;

  /// No description provided for @pluginsPlanFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件变更失败：{reason}'**
  String pluginsPlanFailed(String reason);

  /// No description provided for @pluginsTabAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get pluginsTabAll;

  /// No description provided for @pluginsTabTimetable.
  ///
  /// In zh, this message translates to:
  /// **'教务'**
  String get pluginsTabTimetable;

  /// No description provided for @pluginsTabFeatures.
  ///
  /// In zh, this message translates to:
  /// **'功能'**
  String get pluginsTabFeatures;

  /// No description provided for @pluginsTabHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get pluginsTabHomework;

  /// No description provided for @pluginsHeaderAll.
  ///
  /// In zh, this message translates to:
  /// **'已安装插件'**
  String get pluginsHeaderAll;

  /// No description provided for @pluginsHeaderTimetable.
  ///
  /// In zh, this message translates to:
  /// **'教务插件'**
  String get pluginsHeaderTimetable;

  /// No description provided for @pluginsHeaderFeatures.
  ///
  /// In zh, this message translates to:
  /// **'功能插件'**
  String get pluginsHeaderFeatures;

  /// No description provided for @pluginsHeaderHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业插件'**
  String get pluginsHeaderHomework;

  /// No description provided for @pluginsFooterHint.
  ///
  /// In zh, this message translates to:
  /// **'点开一个插件，里面的小开关都归你管。'**
  String get pluginsFooterHint;

  /// No description provided for @pluginsEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'这里还空空的'**
  String get pluginsEmptyTitle;

  /// No description provided for @pluginsTabEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'这个分类还空着'**
  String get pluginsTabEmptyTitle;

  /// No description provided for @pluginsTabEmptyDesc.
  ///
  /// In zh, this message translates to:
  /// **'可以先导一个进来，或者去「全部」里看看。'**
  String get pluginsTabEmptyDesc;

  /// No description provided for @pluginsStatusActiveTimetable.
  ///
  /// In zh, this message translates to:
  /// **'主教务'**
  String get pluginsStatusActiveTimetable;

  /// No description provided for @pluginsStatusEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get pluginsStatusEnabled;

  /// No description provided for @pluginsStatusDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get pluginsStatusDisabled;

  /// No description provided for @pluginsMetaTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{author} · v{version}'**
  String pluginsMetaTemplate(String author, String version);

  /// No description provided for @pluginsContribTimetableChip.
  ///
  /// In zh, this message translates to:
  /// **'课表 · {driver}'**
  String pluginsContribTimetableChip(String driver);

  /// No description provided for @pluginsContribNoticeBellChip.
  ///
  /// In zh, this message translates to:
  /// **'站内通知'**
  String get pluginsContribNoticeBellChip;

  /// No description provided for @pluginsContribFeaturesChip.
  ///
  /// In zh, this message translates to:
  /// **'功能 {count} 项'**
  String pluginsContribFeaturesChip(int count);

  /// No description provided for @pluginsContribHomeworkChip.
  ///
  /// In zh, this message translates to:
  /// **'作业源 {count} 个'**
  String pluginsContribHomeworkChip(int count);

  /// No description provided for @pluginsContribExtensionsChip.
  ///
  /// In zh, this message translates to:
  /// **'拓展 {count} 项'**
  String pluginsContribExtensionsChip(int count);

  /// No description provided for @pluginsActionSetActiveTimetable.
  ///
  /// In zh, this message translates to:
  /// **'设为默认教务'**
  String get pluginsActionSetActiveTimetable;

  /// No description provided for @pluginsActionAiScheduleExtract.
  ///
  /// In zh, this message translates to:
  /// **'从网页拿课表'**
  String get pluginsActionAiScheduleExtract;

  /// No description provided for @pluginsActionDetails.
  ///
  /// In zh, this message translates to:
  /// **'管理功能和设置'**
  String get pluginsActionDetails;

  /// No description provided for @pluginsActionSelfTest.
  ///
  /// In zh, this message translates to:
  /// **'给插件做个检查'**
  String get pluginsActionSelfTest;

  /// No description provided for @pluginsActionExportJson.
  ///
  /// In zh, this message translates to:
  /// **'导出插件'**
  String get pluginsActionExportJson;

  /// No description provided for @pluginsActionCopyJson.
  ///
  /// In zh, this message translates to:
  /// **'复制配置'**
  String get pluginsActionCopyJson;

  /// No description provided for @pluginsActionUninstall.
  ///
  /// In zh, this message translates to:
  /// **'卸载'**
  String get pluginsActionUninstall;

  /// No description provided for @pluginsParseFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件解析失败'**
  String get pluginsParseFailed;

  /// No description provided for @pluginsInstalledToast.
  ///
  /// In zh, this message translates to:
  /// **'已安装插件「{name}」'**
  String pluginsInstalledToast(String name);

  /// No description provided for @pluginsSuiteEnabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已启用插件「{name}」'**
  String pluginsSuiteEnabledToast(String name);

  /// No description provided for @pluginsSuiteDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'已停用插件「{name}」'**
  String pluginsSuiteDisabledToast(String name);

  /// No description provided for @pluginsTimetableSelectedToast.
  ///
  /// In zh, this message translates to:
  /// **'已切换主教务为「{name}」'**
  String pluginsTimetableSelectedToast(String name);

  /// No description provided for @pluginsExportSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已导出插件配置至 {fileName}'**
  String pluginsExportSavedToast(String fileName);

  /// No description provided for @pluginsExportCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已将插件 JSON 配置复制到剪贴板'**
  String get pluginsExportCopiedToast;

  /// No description provided for @pluginsImportSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入插件'**
  String get pluginsImportSheetTitle;

  /// No description provided for @pluginsImportFromFileTitle.
  ///
  /// In zh, this message translates to:
  /// **'从本地文件导入'**
  String get pluginsImportFromFileTitle;

  /// No description provided for @pluginsImportFromFileSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 .hatuplugin.json / .hatuplugin / .json 插件包文件'**
  String get pluginsImportFromFileSubtitle;

  /// No description provided for @pluginsImportFromUrlTitle.
  ///
  /// In zh, this message translates to:
  /// **'从 HTTPS 链接导入'**
  String get pluginsImportFromUrlTitle;

  /// No description provided for @pluginsImportFromUrlSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'用 https 链接下载；有校验码也可以填'**
  String get pluginsImportFromUrlSubtitle;

  /// No description provided for @pluginsImportPasteTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴插件 JSON 导入'**
  String get pluginsImportPasteTitle;

  /// No description provided for @pluginsImportPasteSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴符合 schemaVersion: 2 的插件配置文本'**
  String get pluginsImportPasteSubtitle;

  /// No description provided for @pluginsImportRepoTitle.
  ///
  /// In zh, this message translates to:
  /// **'淘点新插件'**
  String get pluginsImportRepoTitle;

  /// No description provided for @pluginsImportRepoSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'逛逛社区插件，查查有没有更新'**
  String get pluginsImportRepoSubtitle;

  /// No description provided for @pluginsUrlImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'从 HTTPS 链接导入'**
  String get pluginsUrlImportTitle;

  /// No description provided for @pluginsUrlImportHint.
  ///
  /// In zh, this message translates to:
  /// **'仅接受 https:// 直链（禁止 HTTP 明文与自动跨站重定向，上限 2 MB）。'**
  String get pluginsUrlImportHint;

  /// No description provided for @pluginsUrlFieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'插件 HTTPS 链接'**
  String get pluginsUrlFieldLabel;

  /// No description provided for @pluginsUrlFieldHint.
  ///
  /// In zh, this message translates to:
  /// **'https://example.com/suite.hatuplugin.json'**
  String get pluginsUrlFieldHint;

  /// No description provided for @pluginsSha256FieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'可选 SHA-256 校验值（64 位十六进制）'**
  String get pluginsSha256FieldLabel;

  /// No description provided for @pluginsSha256FieldHint.
  ///
  /// In zh, this message translates to:
  /// **'留空跳过指纹匹配，建议配合官方索引哈希校验'**
  String get pluginsSha256FieldHint;

  /// No description provided for @pluginsUrlDownloadContinue.
  ///
  /// In zh, this message translates to:
  /// **'下载并解析'**
  String get pluginsUrlDownloadContinue;

  /// No description provided for @pluginsUrlDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载并校验…'**
  String get pluginsUrlDownloading;

  /// No description provided for @pluginsUrlInvalid.
  ///
  /// In zh, this message translates to:
  /// **'这个链接不太对。要用 https:// 开头的插件链接。'**
  String get pluginsUrlInvalid;

  /// No description provided for @pluginsUrlDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件下载失败：{error}'**
  String pluginsUrlDownloadFailed(String error);

  /// No description provided for @pluginsPasteSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'粘贴插件配置'**
  String get pluginsPasteSheetTitle;

  /// No description provided for @pluginsPasteSheetGuide.
  ///
  /// In zh, this message translates to:
  /// **'把插件的 .hatuplugin.json 文本粘进来。'**
  String get pluginsPasteSheetGuide;

  /// No description provided for @pluginsPasteFromClipboard.
  ///
  /// In zh, this message translates to:
  /// **'从剪贴板粘贴'**
  String get pluginsPasteFromClipboard;

  /// No description provided for @pluginsClipboardEmpty.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板中没有可用文本'**
  String get pluginsClipboardEmpty;

  /// No description provided for @pluginsClipboardPasted.
  ///
  /// In zh, this message translates to:
  /// **'已从剪贴板粘贴插件配置'**
  String get pluginsClipboardPasted;

  /// No description provided for @pluginsPasteFieldHint.
  ///
  /// In zh, this message translates to:
  /// **'在此粘贴插件 JSON 文本…'**
  String get pluginsPasteFieldHint;

  /// No description provided for @pluginsParseContinue.
  ///
  /// In zh, this message translates to:
  /// **'解析并继续'**
  String get pluginsParseContinue;

  /// No description provided for @pluginsInstallAsPrimary.
  ///
  /// In zh, this message translates to:
  /// **'确认安装后，此插件将成为主教务，课表和校内功能将随之切换。'**
  String get pluginsInstallAsPrimary;

  /// No description provided for @pluginsReplacePrimary.
  ///
  /// In zh, this message translates to:
  /// **'确认安装后，主教务将从「{previous}」切换为「{next}」，课表与校内功能将随之切换。'**
  String pluginsReplacePrimary(String previous, String next);

  /// No description provided for @pluginsInstallConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'要安装这个插件吗？'**
  String get pluginsInstallConfirmTitle;

  /// No description provided for @pluginsInstallConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get pluginsInstallConfirmAction;

  /// No description provided for @pluginsInstallConfirmId.
  ///
  /// In zh, this message translates to:
  /// **'插件标识'**
  String get pluginsInstallConfirmId;

  /// No description provided for @pluginsInstallConfirmAuthor.
  ///
  /// In zh, this message translates to:
  /// **'作者'**
  String get pluginsInstallConfirmAuthor;

  /// No description provided for @pluginsInstallConfirmVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get pluginsInstallConfirmVersion;

  /// No description provided for @pluginsInstallConfirmUpgradeTemplate.
  ///
  /// In zh, this message translates to:
  /// **'v{nextVersion}（覆盖升级：v{prevVersion} → v{nextVersion}）'**
  String pluginsInstallConfirmUpgradeTemplate(
    String prevVersion,
    String nextVersion,
  );

  /// No description provided for @pluginsInstallConfirmHosts.
  ///
  /// In zh, this message translates to:
  /// **'允许访问域名'**
  String get pluginsInstallConfirmHosts;

  /// No description provided for @pluginsInstallConfirmPermissions.
  ///
  /// In zh, this message translates to:
  /// **'声明权限'**
  String get pluginsInstallConfirmPermissions;

  /// No description provided for @pluginPermissionNetworkTemplate.
  ///
  /// In zh, this message translates to:
  /// **'联网访问 {host}'**
  String pluginPermissionNetworkTemplate(String host);

  /// No description provided for @pluginPermissionWebviewLogin.
  ///
  /// In zh, this message translates to:
  /// **'在应用内网页里登录账号'**
  String get pluginPermissionWebviewLogin;

  /// No description provided for @pluginPermissionSandboxJs.
  ///
  /// In zh, this message translates to:
  /// **'运行插件自带的小脚本'**
  String get pluginPermissionSandboxJs;

  /// No description provided for @pluginPermissionTimetableReadWrite.
  ///
  /// In zh, this message translates to:
  /// **'查看和整理你的课表'**
  String get pluginPermissionTimetableReadWrite;

  /// No description provided for @pluginPermissionFeatureMount.
  ///
  /// In zh, this message translates to:
  /// **'在应用页面里加入口'**
  String get pluginPermissionFeatureMount;

  /// No description provided for @pluginPermissionHomeworkRead.
  ///
  /// In zh, this message translates to:
  /// **'查看作业'**
  String get pluginPermissionHomeworkRead;

  /// No description provided for @pluginPermissionHomeworkReadWrite.
  ///
  /// In zh, this message translates to:
  /// **'查看和同步作业'**
  String get pluginPermissionHomeworkReadWrite;

  /// No description provided for @pluginPermissionStorageExport.
  ///
  /// In zh, this message translates to:
  /// **'把文件保存到本机'**
  String get pluginPermissionStorageExport;

  /// No description provided for @pluginPermissionClipboardWrite.
  ///
  /// In zh, this message translates to:
  /// **'复制内容到剪贴板'**
  String get pluginPermissionClipboardWrite;

  /// No description provided for @pluginPermissionNavigationJump.
  ///
  /// In zh, this message translates to:
  /// **'在应用里跳转到其他页面'**
  String get pluginPermissionNavigationJump;

  /// No description provided for @pluginPermissionUnknownTemplate.
  ///
  /// In zh, this message translates to:
  /// **'未识别权限：{permission}'**
  String pluginPermissionUnknownTemplate(String permission);

  /// No description provided for @pluginsInstallConfirmContributes.
  ///
  /// In zh, this message translates to:
  /// **'装好后，它能做这些事'**
  String get pluginsInstallConfirmContributes;

  /// No description provided for @pluginsInstallConfirmTimetableLine.
  ///
  /// In zh, this message translates to:
  /// **'课表和教务：{school}'**
  String pluginsInstallConfirmTimetableLine(String school);

  /// No description provided for @pluginsInstallConfirmNoticeLine.
  ///
  /// In zh, this message translates to:
  /// **'课表顶栏通知铃铛：{title}'**
  String pluginsInstallConfirmNoticeLine(String title);

  /// No description provided for @pluginsInstallConfirmFeaturesLine.
  ///
  /// In zh, this message translates to:
  /// **'功能页节点：{count} 个（{names}）'**
  String pluginsInstallConfirmFeaturesLine(int count, String names);

  /// No description provided for @pluginsInstallConfirmHomeworkLine.
  ///
  /// In zh, this message translates to:
  /// **'作业数据源：{count} 个（{names}）'**
  String pluginsInstallConfirmHomeworkLine(int count, String names);

  /// No description provided for @pluginsInstallConfirmExtensionsLine.
  ///
  /// In zh, this message translates to:
  /// **'拓展入口：{count} 项（{names}）'**
  String pluginsInstallConfirmExtensionsLine(int count, String names);

  /// No description provided for @pluginsUninstallConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'卸载插件'**
  String get pluginsUninstallConfirmTitle;

  /// No description provided for @pluginsUninstallConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'确认卸载'**
  String get pluginsUninstallConfirmAction;

  /// No description provided for @pluginsUninstallConfirmActiveTimetable.
  ///
  /// In zh, this message translates to:
  /// **'确定要卸载「{name}」吗？卸载后主教务将留空，该插件的课表与校内功能将停用。'**
  String pluginsUninstallConfirmActiveTimetable(String name);

  /// No description provided for @pluginsUninstallConfirmNormal.
  ///
  /// In zh, this message translates to:
  /// **'确定要卸载「{name}」吗？卸载后该插件挂载的功能节点、作业数据源与拓展入口将一并移除。'**
  String pluginsUninstallConfirmNormal(String name);

  /// No description provided for @pluginsUninstalledToast.
  ///
  /// In zh, this message translates to:
  /// **'已卸载插件「{name}」'**
  String pluginsUninstalledToast(String name);

  /// No description provided for @pluginsDetailMasterTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用此插件'**
  String get pluginsDetailMasterTitle;

  /// No description provided for @pluginsDetailMasterSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'总开关关闭时，插件下全部课表、功能节点、作业源与拓展均会暂停挂载'**
  String get pluginsDetailMasterSubtitle;

  /// No description provided for @pluginsDetailTimetableSection.
  ///
  /// In zh, this message translates to:
  /// **'课表与校园通知'**
  String get pluginsDetailTimetableSection;

  /// No description provided for @pluginsDetailTimetableToggle.
  ///
  /// In zh, this message translates to:
  /// **'启用课表与教务接入'**
  String get pluginsDetailTimetableToggle;

  /// No description provided for @pluginsDetailNoticeBellToggle.
  ///
  /// In zh, this message translates to:
  /// **'课表顶栏显示站内通知铃铛'**
  String get pluginsDetailNoticeBellToggle;

  /// No description provided for @pluginsDetailFeaturesSection.
  ///
  /// In zh, this message translates to:
  /// **'功能区节点开关'**
  String get pluginsDetailFeaturesSection;

  /// No description provided for @pluginsDetailHomeworkSection.
  ///
  /// In zh, this message translates to:
  /// **'作业平台开关'**
  String get pluginsDetailHomeworkSection;

  /// No description provided for @pluginsDetailExtensionsSection.
  ///
  /// In zh, this message translates to:
  /// **'拓展动作与悬浮球开关'**
  String get pluginsDetailExtensionsSection;

  /// No description provided for @pluginsDetailExtensionRunNow.
  ///
  /// In zh, this message translates to:
  /// **'立即执行'**
  String get pluginsDetailExtensionRunNow;

  /// No description provided for @pluginsDetailPreferencesSection.
  ///
  /// In zh, this message translates to:
  /// **'插件参数偏好'**
  String get pluginsDetailPreferencesSection;

  /// No description provided for @pluginsDetailPreferenceSave.
  ///
  /// In zh, this message translates to:
  /// **'保存参数'**
  String get pluginsDetailPreferenceSave;

  /// No description provided for @pluginsDetailPreferenceSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已保存设置「{label}」'**
  String pluginsDetailPreferenceSavedToast(String label);

  /// No description provided for @pluginsDetailPreferenceNumberError.
  ///
  /// In zh, this message translates to:
  /// **'请输入合法的数字'**
  String get pluginsDetailPreferenceNumberError;

  /// No description provided for @pluginsDetailToggleUpdatedToast.
  ///
  /// In zh, this message translates to:
  /// **'已更新节点状态'**
  String get pluginsDetailToggleUpdatedToast;

  /// No description provided for @pluginsDetailHomeworkStatusTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{status} · {driver}'**
  String pluginsDetailHomeworkStatusTemplate(String status, String driver);

  /// No description provided for @pluginsHomeworkLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get pluginsHomeworkLoggedIn;

  /// No description provided for @pluginsHomeworkLoggedOut.
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get pluginsHomeworkLoggedOut;

  /// No description provided for @pluginsRepoSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件仓库订阅源'**
  String get pluginsRepoSheetTitle;

  /// No description provided for @pluginsRepoAddHint.
  ///
  /// In zh, this message translates to:
  /// **'添加第三方或自建静态仓库的 https://.../index.json 地址'**
  String get pluginsRepoAddHint;

  /// No description provided for @pluginsRepoUrlHint.
  ///
  /// In zh, this message translates to:
  /// **'https://raw.githubusercontent.com/.../index.json'**
  String get pluginsRepoUrlHint;

  /// No description provided for @pluginsRepoAddAction.
  ///
  /// In zh, this message translates to:
  /// **'订阅仓库'**
  String get pluginsRepoAddAction;

  /// No description provided for @pluginsRepoRefreshAction.
  ///
  /// In zh, this message translates to:
  /// **'刷新并检查更新'**
  String get pluginsRepoRefreshAction;

  /// No description provided for @pluginsRepoRemoveAction.
  ///
  /// In zh, this message translates to:
  /// **'取消订阅'**
  String get pluginsRepoRemoveAction;

  /// No description provided for @pluginsRepoEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'尚未订阅任何插件仓库'**
  String get pluginsRepoEmptyTitle;

  /// No description provided for @pluginsRepoEmptyDesc.
  ///
  /// In zh, this message translates to:
  /// **'可粘贴任意支持湖应通 Schema v2 静态索引（index.json）的 HTTPS 地址。'**
  String get pluginsRepoEmptyDesc;

  /// No description provided for @pluginsRepoFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取仓库索引失败：{error}'**
  String pluginsRepoFetchFailed(String error);

  /// No description provided for @pluginsRepoUpToDate.
  ///
  /// In zh, this message translates to:
  /// **'已是最新 v{version}'**
  String pluginsRepoUpToDate(String version);

  /// No description provided for @pluginsRepoUpdateAvailable.
  ///
  /// In zh, this message translates to:
  /// **'发现新版 v{version}'**
  String pluginsRepoUpdateAvailable(String version);

  /// No description provided for @pluginsRepoInstalledTag.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get pluginsRepoInstalledTag;

  /// No description provided for @pluginsRepoInstallAction.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get pluginsRepoInstallAction;

  /// No description provided for @pluginsRepoUpgradeAction.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get pluginsRepoUpgradeAction;

  /// No description provided for @pluginsRepoAddedToast.
  ///
  /// In zh, this message translates to:
  /// **'已订阅仓库「{name}」'**
  String pluginsRepoAddedToast(String name);

  /// No description provided for @pluginsRepoEmptyEntries.
  ///
  /// In zh, this message translates to:
  /// **'该仓库索引暂未包含可用插件'**
  String get pluginsRepoEmptyEntries;

  /// No description provided for @pluginsRepoCountSummary.
  ///
  /// In zh, this message translates to:
  /// **'共收录 {count} 个插件'**
  String pluginsRepoCountSummary(int count);

  /// No description provided for @pluginsSelfTestTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件自检诊断 · {name}'**
  String pluginsSelfTestTitle(String name);

  /// No description provided for @pluginsSelfTestRunning.
  ///
  /// In zh, this message translates to:
  /// **'正在运行静态规范与端点可达性检测…'**
  String get pluginsSelfTestRunning;

  /// No description provided for @pluginsSelfTestRerun.
  ///
  /// In zh, this message translates to:
  /// **'重新检测'**
  String get pluginsSelfTestRerun;

  /// No description provided for @pluginsSelfTestPassPill.
  ///
  /// In zh, this message translates to:
  /// **'通过'**
  String get pluginsSelfTestPassPill;

  /// No description provided for @pluginsSelfTestWarnPill.
  ///
  /// In zh, this message translates to:
  /// **'警告'**
  String get pluginsSelfTestWarnPill;

  /// No description provided for @pluginsSelfTestFailPill.
  ///
  /// In zh, this message translates to:
  /// **'失败'**
  String get pluginsSelfTestFailPill;

  /// No description provided for @pluginsSelfTestAllPassedToast.
  ///
  /// In zh, this message translates to:
  /// **'自检全部通过'**
  String get pluginsSelfTestAllPassedToast;

  /// No description provided for @aiScheduleTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入 {school} 课表'**
  String aiScheduleTitle(String school);

  /// No description provided for @aiScheduleExtractAction.
  ///
  /// In zh, this message translates to:
  /// **'导入课表'**
  String get aiScheduleExtractAction;

  /// No description provided for @aiScheduleExtracting.
  ///
  /// In zh, this message translates to:
  /// **'正在把课表拿进来…'**
  String get aiScheduleExtracting;

  /// No description provided for @aiScheduleHintReady.
  ///
  /// In zh, this message translates to:
  /// **'先登录，打开你的周课表，再点「导入课表」。'**
  String get aiScheduleHintReady;

  /// No description provided for @aiScheduleErrorBlockedHost.
  ///
  /// In zh, this message translates to:
  /// **'已拦截访问白名单外域名（仅允许当前插件声明域名）'**
  String get aiScheduleErrorBlockedHost;

  /// No description provided for @aiScheduleErrorNoParser.
  ///
  /// In zh, this message translates to:
  /// **'当前插件未配置 AISchedule 解析脚本 (jsParser)'**
  String get aiScheduleErrorNoParser;

  /// No description provided for @aiScheduleRejectedTitle.
  ///
  /// In zh, this message translates to:
  /// **'课表未通过宿主规范校验'**
  String get aiScheduleRejectedTitle;

  /// No description provided for @aiScheduleSavedFullLiveToast.
  ///
  /// In zh, this message translates to:
  /// **'课表抓取成功，已开启实时状态与课程提醒（第 {current}/{max} 周）'**
  String aiScheduleSavedFullLiveToast(int current, int max);

  /// No description provided for @aiScheduleSavedStaticOnlyToast.
  ///
  /// In zh, this message translates to:
  /// **'已保存静态课表，部分实时能力受限（{reasons}）'**
  String aiScheduleSavedStaticOnlyToast(String reasons);

  /// No description provided for @featuresEmptyNoPluginLabel.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用校园功能'**
  String get featuresEmptyNoPluginLabel;

  /// No description provided for @featuresEmptyNoPluginDesc.
  ///
  /// In zh, this message translates to:
  /// **'客户端默认不内置具体学校入口；安装并启用包含功能节点的插件后，此处会自动挂载对应服务。'**
  String get featuresEmptyNoPluginDesc;

  /// No description provided for @timetableEmptyNoPluginLabel.
  ///
  /// In zh, this message translates to:
  /// **'尚未配置课表插件'**
  String get timetableEmptyNoPluginLabel;

  /// No description provided for @timetableEmptyNoPluginDesc.
  ///
  /// In zh, this message translates to:
  /// **'请先前往「设置 → 插件」导入或启用学校课表插件，或使用 AISchedule 演示插件预览。'**
  String get timetableEmptyNoPluginDesc;

  /// No description provided for @timetableStaticComplianceWarning.
  ///
  /// In zh, this message translates to:
  /// **'当前课表仅以静态模式展示，已关闭今日高亮、进行中进度与课前提醒：{reasons}'**
  String timetableStaticComplianceWarning(String reasons);

  /// No description provided for @timetableStaticComplianceFallbackReason.
  ///
  /// In zh, this message translates to:
  /// **'缺少完整周历日期或作息时刻表'**
  String get timetableStaticComplianceFallbackReason;

  /// No description provided for @homeworkEmptyNoPluginLabel.
  ///
  /// In zh, this message translates to:
  /// **'未启用任何作业平台'**
  String get homeworkEmptyNoPluginLabel;

  /// No description provided for @homeworkEmptyNoPluginDesc.
  ///
  /// In zh, this message translates to:
  /// **'前往「设置 → 插件」安装或开启需要聚合的作业平台插件'**
  String get homeworkEmptyNoPluginDesc;

  /// No description provided for @pluginNodeSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索列表项…'**
  String get pluginNodeSearchHint;

  /// No description provided for @pluginNodeEmptyItems.
  ///
  /// In zh, this message translates to:
  /// **'当前节点暂无可展示的数据条目'**
  String get pluginNodeEmptyItems;

  /// No description provided for @pluginNodeCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制：{value}'**
  String pluginNodeCopiedToast(String value);

  /// No description provided for @pluginNodeRequiresAuthLabel.
  ///
  /// In zh, this message translates to:
  /// **'请先登录「{school}」教务后查看'**
  String pluginNodeRequiresAuthLabel(String school);

  /// No description provided for @pluginNodeFilterEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无匹配的筛选结果'**
  String get pluginNodeFilterEmpty;

  /// No description provided for @pluginNodeWebBlocked.
  ///
  /// In zh, this message translates to:
  /// **'已拦截跳转：目标网址不在插件允许域名白名单内'**
  String get pluginNodeWebBlocked;

  /// No description provided for @pluginNodeWebLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'网页没加载出来。先看看网络。'**
  String get pluginNodeWebLoadFailed;

  /// No description provided for @pluginNodeWebClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭网页'**
  String get pluginNodeWebClose;

  /// No description provided for @pluginNodeExternalOpenFailedTitle.
  ///
  /// In zh, this message translates to:
  /// **'未能直接拉起外部应用'**
  String get pluginNodeExternalOpenFailedTitle;

  /// No description provided for @pluginNodeExternalOpenFailedBody.
  ///
  /// In zh, this message translates to:
  /// **'未检测到对应外部应用或链接受系统限制，你可复制备用网页地址在浏览器打开。'**
  String get pluginNodeExternalOpenFailedBody;

  /// No description provided for @pluginNodeExternalCopyFallback.
  ///
  /// In zh, this message translates to:
  /// **'复制备用链接'**
  String get pluginNodeExternalCopyFallback;

  /// No description provided for @pluginNodeExternalOpenRequested.
  ///
  /// In zh, this message translates to:
  /// **'已发起外部应用跳转请求'**
  String get pluginNodeExternalOpenRequested;

  /// No description provided for @pluginFloatingBallMultiSemantics.
  ///
  /// In zh, this message translates to:
  /// **'快捷悬浮球菜单（{count} 项可用拓展）'**
  String pluginFloatingBallMultiSemantics(int count);

  /// No description provided for @accountSchoolSectionWithName.
  ///
  /// In zh, this message translates to:
  /// **'{schoolName}账号'**
  String accountSchoolSectionWithName(String schoolName);

  /// No description provided for @profileSchoolSectionWithName.
  ///
  /// In zh, this message translates to:
  /// **'{schoolName}用户信息'**
  String profileSchoolSectionWithName(String schoolName);

  /// No description provided for @scheduleTeachingWeekTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String scheduleTeachingWeekTemplate(int week);

  /// No description provided for @scheduleExpandMonthTooltip.
  ///
  /// In zh, this message translates to:
  /// **'展开月历'**
  String get scheduleExpandMonthTooltip;

  /// No description provided for @scheduleCollapseWeekTooltip.
  ///
  /// In zh, this message translates to:
  /// **'收起为周历'**
  String get scheduleCollapseWeekTooltip;

  /// No description provided for @scheduleCountdownTodayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'今天 · {title}'**
  String scheduleCountdownTodayTemplate(String title);

  /// No description provided for @scheduleCountdownDaysTemplate.
  ///
  /// In zh, this message translates to:
  /// **'距 {title} {days} 天'**
  String scheduleCountdownDaysTemplate(String title, int days);

  /// No description provided for @scheduleFieldCountdown.
  ///
  /// In zh, this message translates to:
  /// **'倒计时置顶'**
  String get scheduleFieldCountdown;

  /// No description provided for @scheduleFieldCountdownHint.
  ///
  /// In zh, this message translates to:
  /// **'在今天顶部展示剩余天数'**
  String get scheduleFieldCountdownHint;

  /// No description provided for @scheduleGroupOverdueTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已逾期 ({count})'**
  String scheduleGroupOverdueTemplate(int count);

  /// No description provided for @scheduleRolloverAllAction.
  ///
  /// In zh, this message translates to:
  /// **'顺延至今天'**
  String get scheduleRolloverAllAction;

  /// No description provided for @scheduleRolloverDoneToast.
  ///
  /// In zh, this message translates to:
  /// **'已将 {count} 项顺延至今天'**
  String scheduleRolloverDoneToast(int count);

  /// No description provided for @scheduleGroupUrgent.
  ///
  /// In zh, this message translates to:
  /// **'快截止与重要'**
  String get scheduleGroupUrgent;

  /// No description provided for @scheduleGroupTodayOther.
  ///
  /// In zh, this message translates to:
  /// **'今日其他'**
  String get scheduleGroupTodayOther;

  /// No description provided for @scheduleGroupUnscheduledTemplate.
  ///
  /// In zh, this message translates to:
  /// **'未安排 ({count})'**
  String scheduleGroupUnscheduledTemplate(int count);

  /// No description provided for @scheduleGroupCompletedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已完成 ({count})'**
  String scheduleGroupCompletedTemplate(int count);

  /// No description provided for @scheduleDateUnscheduled.
  ///
  /// In zh, this message translates to:
  /// **'未安排'**
  String get scheduleDateUnscheduled;

  /// No description provided for @scheduleSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索日程、作业或课程'**
  String get scheduleSearchHint;

  /// No description provided for @scheduleSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的日程或作业'**
  String get scheduleSearchEmpty;

  /// No description provided for @scheduleHomeworkGoSubmit.
  ///
  /// In zh, this message translates to:
  /// **'去交'**
  String get scheduleHomeworkGoSubmit;

  /// No description provided for @scheduleHomeworkPlanAction.
  ///
  /// In zh, this message translates to:
  /// **'设哪天做'**
  String get scheduleHomeworkPlanAction;

  /// No description provided for @scheduleHomeworkClearPlanAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复按截止日显示'**
  String get scheduleHomeworkClearPlanAction;

  /// No description provided for @scheduleHomeworkIgnoreAction.
  ///
  /// In zh, this message translates to:
  /// **'忽略此作业'**
  String get scheduleHomeworkIgnoreAction;

  /// No description provided for @scheduleHomeworkIgnoredToast.
  ///
  /// In zh, this message translates to:
  /// **'已忽略「{title}」'**
  String scheduleHomeworkIgnoredToast(String title);

  /// No description provided for @scheduleHomeworkPlannedTagTemplate.
  ///
  /// In zh, this message translates to:
  /// **'计划 {date}'**
  String scheduleHomeworkPlannedTagTemplate(String date);

  /// No description provided for @scheduleHomeworkDueTodayTemplate.
  ///
  /// In zh, this message translates to:
  /// **'今天 {time} 截止'**
  String scheduleHomeworkDueTodayTemplate(String time);

  /// No description provided for @scheduleHomeworkDueHoursTemplate.
  ///
  /// In zh, this message translates to:
  /// **'剩 {hours} 小时'**
  String scheduleHomeworkDueHoursTemplate(int hours);

  /// No description provided for @scheduleHomeworkDueSoonMinutesTemplate.
  ///
  /// In zh, this message translates to:
  /// **'剩 {minutes} 分钟'**
  String scheduleHomeworkDueSoonMinutesTemplate(int minutes);

  /// No description provided for @scheduleHomeworkPlanSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'安排作业时间'**
  String get scheduleHomeworkPlanSheetTitle;

  /// No description provided for @scheduleSwipeRescheduleAction.
  ///
  /// In zh, this message translates to:
  /// **'改期'**
  String get scheduleSwipeRescheduleAction;

  /// No description provided for @scheduleRescheduleSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改日期'**
  String get scheduleRescheduleSheetTitle;

  /// No description provided for @scheduleDateNextMonday.
  ///
  /// In zh, this message translates to:
  /// **'下周一'**
  String get scheduleDateNextMonday;

  /// No description provided for @scheduleRepeatUntilLabel.
  ///
  /// In zh, this message translates to:
  /// **'重复截止'**
  String get scheduleRepeatUntilLabel;

  /// No description provided for @scheduleRepeatNoEnd.
  ///
  /// In zh, this message translates to:
  /// **'长期有效'**
  String get scheduleRepeatNoEnd;

  /// No description provided for @scheduleQuickAddHint.
  ///
  /// In zh, this message translates to:
  /// **'输入事项，如：周五下午3点交高数报告'**
  String get scheduleQuickAddHint;

  /// No description provided for @scheduleQuickAddExpandForm.
  ///
  /// In zh, this message translates to:
  /// **'更多设置'**
  String get scheduleQuickAddExpandForm;

  /// No description provided for @scheduleAddedToast.
  ///
  /// In zh, this message translates to:
  /// **'已加入日程'**
  String get scheduleAddedToast;

  /// No description provided for @scheduleGuestMergeTitle.
  ///
  /// In zh, this message translates to:
  /// **'发现未登录时的日程'**
  String get scheduleGuestMergeTitle;

  /// No description provided for @scheduleGuestMergeBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'本机有 {count} 项未登录时记录的日程，是否并入当前教务账号？'**
  String scheduleGuestMergeBodyTemplate(int count);

  /// No description provided for @scheduleGuestMergeConfirm.
  ///
  /// In zh, this message translates to:
  /// **'并入当前账号'**
  String get scheduleGuestMergeConfirm;

  /// No description provided for @scheduleGuestMergeDiscard.
  ///
  /// In zh, this message translates to:
  /// **'丢弃'**
  String get scheduleGuestMergeDiscard;

  /// No description provided for @timetableCourseSchedulesTitle.
  ///
  /// In zh, this message translates to:
  /// **'课程相关日程'**
  String get timetableCourseSchedulesTitle;

  /// No description provided for @timetableAddCourseScheduleAction.
  ///
  /// In zh, this message translates to:
  /// **'添加本课日程'**
  String get timetableAddCourseScheduleAction;

  /// No description provided for @noticeAddToScheduleAction.
  ///
  /// In zh, this message translates to:
  /// **'加入日程'**
  String get noticeAddToScheduleAction;

  /// No description provided for @reminderScheduleChannelLabel.
  ///
  /// In zh, this message translates to:
  /// **'日程提醒渠道'**
  String get reminderScheduleChannelLabel;

  /// No description provided for @reminderScheduleChannelEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get reminderScheduleChannelEnabled;

  /// No description provided for @reminderScheduleChannelDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭，日程提醒无法展示'**
  String get reminderScheduleChannelDisabled;

  /// No description provided for @aiHubOrbLabel.
  ///
  /// In zh, this message translates to:
  /// **'AI'**
  String get aiHubOrbLabel;

  /// No description provided for @aiHubEntryLabel.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手'**
  String get aiHubEntryLabel;

  /// No description provided for @aiHubEntrySemantic.
  ///
  /// In zh, this message translates to:
  /// **'打开 AI 助手'**
  String get aiHubEntrySemantic;

  /// No description provided for @aiHubTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手'**
  String get aiHubTitle;

  /// No description provided for @aiHubChatViewLabel.
  ///
  /// In zh, this message translates to:
  /// **'对话'**
  String get aiHubChatViewLabel;

  /// No description provided for @aiHubDashboardViewLabel.
  ///
  /// In zh, this message translates to:
  /// **'看板'**
  String get aiHubDashboardViewLabel;

  /// No description provided for @aiHubExpandFullscreenTooltip.
  ///
  /// In zh, this message translates to:
  /// **'展开为全屏看板'**
  String get aiHubExpandFullscreenTooltip;

  /// No description provided for @aiHubCollapseHalfTooltip.
  ///
  /// In zh, this message translates to:
  /// **'收起为半屏助手'**
  String get aiHubCollapseHalfTooltip;

  /// No description provided for @aiHubCloseTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关闭助手'**
  String get aiHubCloseTooltip;

  /// No description provided for @aiHubSessionsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'历史对话'**
  String get aiHubSessionsTooltip;

  /// No description provided for @aiHubPersonaMemoryTooltip.
  ///
  /// In zh, this message translates to:
  /// **'人设与记忆'**
  String get aiHubPersonaMemoryTooltip;

  /// No description provided for @aiHubNewChatTooltip.
  ///
  /// In zh, this message translates to:
  /// **'新建对话'**
  String get aiHubNewChatTooltip;

  /// No description provided for @aiHubOpenAiSettings.
  ///
  /// In zh, this message translates to:
  /// **'AI 设置'**
  String get aiHubOpenAiSettings;

  /// No description provided for @aiHubNoModelChipLabel.
  ///
  /// In zh, this message translates to:
  /// **'未配置模型'**
  String get aiHubNoModelChipLabel;

  /// No description provided for @aiHubNoModelTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 还没上岗'**
  String get aiHubNoModelTitle;

  /// No description provided for @aiHubNoModelDescription.
  ///
  /// In zh, this message translates to:
  /// **'设置好 AI 后，学校里的事问它。图片或通知丢给它，它能整理成日程，也能帮你安排要做的事。'**
  String get aiHubNoModelDescription;

  /// No description provided for @aiHubNoModelActionHint.
  ///
  /// In zh, this message translates to:
  /// **'前往「设置 → AI 接口」完成配置'**
  String get aiHubNoModelActionHint;

  /// No description provided for @aiHubModelVisionBadge.
  ///
  /// In zh, this message translates to:
  /// **'识图'**
  String get aiHubModelVisionBadge;

  /// No description provided for @aiHubModelReasoningBadge.
  ///
  /// In zh, this message translates to:
  /// **'推理'**
  String get aiHubModelReasoningBadge;

  /// No description provided for @aiHubReasoningEffortTooltip.
  ///
  /// In zh, this message translates to:
  /// **'调整思考强度'**
  String get aiHubReasoningEffortTooltip;

  /// No description provided for @aiHubReasoningLow.
  ///
  /// In zh, this message translates to:
  /// **'低'**
  String get aiHubReasoningLow;

  /// No description provided for @aiHubReasoningMedium.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get aiHubReasoningMedium;

  /// No description provided for @aiHubReasoningHigh.
  ///
  /// In zh, this message translates to:
  /// **'高'**
  String get aiHubReasoningHigh;

  /// No description provided for @aiHubReasoningUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持'**
  String get aiHubReasoningUnsupported;

  /// No description provided for @aiHubModelSwitchSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已切换至 {model}'**
  String aiHubModelSwitchSuccess(String model);

  /// No description provided for @aiHubGreetingMorning.
  ///
  /// In zh, this message translates to:
  /// **'早上好，{name}'**
  String aiHubGreetingMorning(String name);

  /// No description provided for @aiHubGreetingAfternoon.
  ///
  /// In zh, this message translates to:
  /// **'下午好，{name}'**
  String aiHubGreetingAfternoon(String name);

  /// No description provided for @aiHubGreetingEvening.
  ///
  /// In zh, this message translates to:
  /// **'晚上好，{name}'**
  String aiHubGreetingEvening(String name);

  /// No description provided for @aiHubGreetingDefaultUser.
  ///
  /// In zh, this message translates to:
  /// **'同学'**
  String get aiHubGreetingDefaultUser;

  /// No description provided for @aiHubPulseTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日校园动态'**
  String get aiHubPulseTitle;

  /// No description provided for @aiHubBriefingNoEvents.
  ///
  /// In zh, this message translates to:
  /// **'今天没有需要特别留意的事项，可以按自己的节奏安排。'**
  String get aiHubBriefingNoEvents;

  /// No description provided for @aiHubBriefingPromptHint.
  ///
  /// In zh, this message translates to:
  /// **'结合课表、作业、日程和通知，帮你安排今天'**
  String get aiHubBriefingPromptHint;

  /// No description provided for @aiHubPulseZeroTokenBadge.
  ///
  /// In zh, this message translates to:
  /// **'本地实时聚合'**
  String get aiHubPulseZeroTokenBadge;

  /// No description provided for @aiHubPulseNextCourseLabel.
  ///
  /// In zh, this message translates to:
  /// **'下节课'**
  String get aiHubPulseNextCourseLabel;

  /// No description provided for @aiHubPulseCurrentCourseLabel.
  ///
  /// In zh, this message translates to:
  /// **'正在上课'**
  String get aiHubPulseCurrentCourseLabel;

  /// No description provided for @aiHubPulseNoTimetable.
  ///
  /// In zh, this message translates to:
  /// **'暂未同步课表'**
  String get aiHubPulseNoTimetable;

  /// No description provided for @aiHubPulseNoMoreCourseToday.
  ///
  /// In zh, this message translates to:
  /// **'今日课程已结束'**
  String get aiHubPulseNoMoreCourseToday;

  /// No description provided for @aiHarnessSetPreference.
  ///
  /// In zh, this message translates to:
  /// **'将「{setting}」设为「{value}」'**
  String aiHarnessSetPreference(String setting, String value);

  /// No description provided for @aiHarnessSettingOn.
  ///
  /// In zh, this message translates to:
  /// **'开启'**
  String get aiHarnessSettingOn;

  /// No description provided for @aiHarnessTimetableView.
  ///
  /// In zh, this message translates to:
  /// **'课表默认视图'**
  String get aiHarnessTimetableView;

  /// No description provided for @aiHarnessHistory.
  ///
  /// In zh, this message translates to:
  /// **'历史对话搜索'**
  String get aiHarnessHistory;

  /// No description provided for @aiHarnessSettings.
  ///
  /// In zh, this message translates to:
  /// **'应用设置'**
  String get aiHarnessSettings;

  /// No description provided for @aiHarnessSyncOnOpen.
  ///
  /// In zh, this message translates to:
  /// **'打开应用时自动同步'**
  String get aiHarnessSyncOnOpen;

  /// No description provided for @aiHarnessSyncManual.
  ///
  /// In zh, this message translates to:
  /// **'仅手动同步'**
  String get aiHarnessSyncManual;

  /// No description provided for @aiHarnessSyncIntervalMinutes.
  ///
  /// In zh, this message translates to:
  /// **'自动同步间隔：{minutes} 分钟'**
  String aiHarnessSyncIntervalMinutes(int minutes);

  /// No description provided for @aiHarnessTimetable.
  ///
  /// In zh, this message translates to:
  /// **'课表'**
  String get aiHarnessTimetable;

  /// No description provided for @aiHarnessHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get aiHarnessHomework;

  /// No description provided for @aiHarnessExecutionPlan.
  ///
  /// In zh, this message translates to:
  /// **'培养方案'**
  String get aiHarnessExecutionPlan;

  /// No description provided for @aiHarnessNotices.
  ///
  /// In zh, this message translates to:
  /// **'校园通知'**
  String get aiHarnessNotices;

  /// No description provided for @aiHarnessClassrooms.
  ///
  /// In zh, this message translates to:
  /// **'空闲教室'**
  String get aiHarnessClassrooms;

  /// No description provided for @aiHarnessBorrowRecords.
  ///
  /// In zh, this message translates to:
  /// **'教室借用记录'**
  String get aiHarnessBorrowRecords;

  /// No description provided for @aiHarnessLibraryDatabases.
  ///
  /// In zh, this message translates to:
  /// **'图书馆电子资源'**
  String get aiHarnessLibraryDatabases;

  /// No description provided for @aiHarnessApprovalTitle.
  ///
  /// In zh, this message translates to:
  /// **'操作审批'**
  String get aiHarnessApprovalTitle;

  /// No description provided for @aiHarnessContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续'**
  String get aiHarnessContinue;

  /// No description provided for @aiHarnessReject.
  ///
  /// In zh, this message translates to:
  /// **'拒绝'**
  String get aiHarnessReject;

  /// No description provided for @aiHarnessTimeQuestion.
  ///
  /// In zh, this message translates to:
  /// **'你想在几点收到提醒？'**
  String get aiHarnessTimeQuestion;

  /// No description provided for @aiHarnessAccountTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录账号'**
  String get aiHarnessAccountTitle;

  /// No description provided for @aiHarnessGradesTitle.
  ///
  /// In zh, this message translates to:
  /// **'成绩查询'**
  String get aiHarnessGradesTitle;

  /// No description provided for @aiHarnessFetchedAt.
  ///
  /// In zh, this message translates to:
  /// **'数据获取时间：{time}'**
  String aiHarnessFetchedAt(String time);

  /// No description provided for @aiHarnessStale.
  ///
  /// In zh, this message translates to:
  /// **'未能获取最新数据'**
  String get aiHarnessStale;

  /// No description provided for @aiHarnessPermissionTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手操作权限'**
  String get aiHarnessPermissionTitle;

  /// No description provided for @aiHarnessRequireApproval.
  ///
  /// In zh, this message translates to:
  /// **'请求批准'**
  String get aiHarnessRequireApproval;

  /// No description provided for @aiHarnessAutoReview.
  ///
  /// In zh, this message translates to:
  /// **'YOLO 模式'**
  String get aiHarnessAutoReview;

  /// No description provided for @aiHarnessFullAccess.
  ///
  /// In zh, this message translates to:
  /// **'完全权限'**
  String get aiHarnessFullAccess;

  /// No description provided for @aiHarnessReviewUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'审查暂不可用，是否继续执行这项操作？'**
  String get aiHarnessReviewUnavailable;

  /// No description provided for @aiHarnessNoAccountData.
  ///
  /// In zh, this message translates to:
  /// **'当前账号资料不可用'**
  String get aiHarnessNoAccountData;

  /// No description provided for @aiHarnessNoResultData.
  ///
  /// In zh, this message translates to:
  /// **'暂无可显示的数据'**
  String get aiHarnessNoResultData;

  /// No description provided for @aiHarnessNoGradesData.
  ///
  /// In zh, this message translates to:
  /// **'暂未获取到成绩数据'**
  String get aiHarnessNoGradesData;

  /// No description provided for @aiHarnessScheduleSaved.
  ///
  /// In zh, this message translates to:
  /// **'日程提醒'**
  String get aiHarnessScheduleSaved;

  /// No description provided for @aiHubPulseTodayScheduleLabel.
  ///
  /// In zh, this message translates to:
  /// **'今日日程'**
  String get aiHubPulseTodayScheduleLabel;

  /// No description provided for @aiHubPulseScheduleOverdue.
  ///
  /// In zh, this message translates to:
  /// **'{pending} 项待办 · {overdue} 项逾期'**
  String aiHubPulseScheduleOverdue(int pending, int overdue);

  /// No description provided for @aiHubPulseScheduleEmpty.
  ///
  /// In zh, this message translates to:
  /// **'今日暂无日程'**
  String get aiHubPulseScheduleEmpty;

  /// No description provided for @aiHubPulseNoticeCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条未读'**
  String aiHubPulseNoticeCount(int count);

  /// No description provided for @aiHubPulseNoticeClear.
  ///
  /// In zh, this message translates to:
  /// **'已全部查阅'**
  String get aiHubPulseNoticeClear;

  /// No description provided for @aiHubPulseNoticeLabel.
  ///
  /// In zh, this message translates to:
  /// **'未读通知'**
  String get aiHubPulseNoticeLabel;

  /// No description provided for @aiHubPulseUrgentHomeworkLabel.
  ///
  /// In zh, this message translates to:
  /// **'48 小时内截止'**
  String get aiHubPulseUrgentHomeworkLabel;

  /// No description provided for @aiHubPulseNoUrgentHomework.
  ///
  /// In zh, this message translates to:
  /// **'暂无临期作业'**
  String get aiHubPulseNoUrgentHomework;

  /// No description provided for @aiHubPulseHomeworkCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项待交'**
  String aiHubPulseHomeworkCount(int count);

  /// No description provided for @aiHubPulseScheduleSummary.
  ///
  /// In zh, this message translates to:
  /// **'{pending} 项未完成日程'**
  String aiHubPulseScheduleSummary(int pending);

  /// No description provided for @aiHubGenerateBriefingButton.
  ///
  /// In zh, this message translates to:
  /// **'AI 生成今日行动简报'**
  String get aiHubGenerateBriefingButton;

  /// No description provided for @aiHubSectionCourses.
  ///
  /// In zh, this message translates to:
  /// **'课程'**
  String get aiHubSectionCourses;

  /// No description provided for @aiHubSectionHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get aiHubSectionHomework;

  /// No description provided for @aiHubPulseOverdueDaysLabel.
  ///
  /// In zh, this message translates to:
  /// **'逾期 {days} 天'**
  String aiHubPulseOverdueDaysLabel(int days);

  /// No description provided for @aiHubPulseTimeUnset.
  ///
  /// In zh, this message translates to:
  /// **'未设置时间'**
  String get aiHubPulseTimeUnset;

  /// No description provided for @aiHubSectionCapabilities.
  ///
  /// In zh, this message translates to:
  /// **'AI 专项能力'**
  String get aiHubSectionCapabilities;

  /// No description provided for @aiHubCapScheduleImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'识图导日程'**
  String get aiHubCapScheduleImportTitle;

  /// No description provided for @aiHubCapScheduleImportDesc.
  ///
  /// In zh, this message translates to:
  /// **'拍照或粘贴通知文字，整理成个人日程'**
  String get aiHubCapScheduleImportDesc;

  /// No description provided for @aiHubCapHomeworkPlanTitle.
  ///
  /// In zh, this message translates to:
  /// **'赶 Due 规划'**
  String get aiHubCapHomeworkPlanTitle;

  /// No description provided for @aiHubCapHomeworkPlanPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请查看我近期的未完成作业和这周课表，帮我制定赶 Due 完成计划。'**
  String get aiHubCapHomeworkPlanPrompt;

  /// No description provided for @aiHubCapHomeworkPlanDesc.
  ///
  /// In zh, this message translates to:
  /// **'结合作业截止时间和课表空档，安排完成顺序'**
  String get aiHubCapHomeworkPlanDesc;

  /// No description provided for @aiHubCapAcademicAuditTitle.
  ///
  /// In zh, this message translates to:
  /// **'学业诊断'**
  String get aiHubCapAcademicAuditTitle;

  /// No description provided for @aiHubCapAcademicAuditPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请结合我的已修成绩与执行计划，分析目前学分进度和需要注意的课程。'**
  String get aiHubCapAcademicAuditPrompt;

  /// No description provided for @aiHubCapAcademicAuditDesc.
  ///
  /// In zh, this message translates to:
  /// **'盘点历年成绩、学分绩点与培养方案完成进度'**
  String get aiHubCapAcademicAuditDesc;

  /// No description provided for @aiHubCapClassroomFindTitle.
  ///
  /// In zh, this message translates to:
  /// **'空教室推荐'**
  String get aiHubCapClassroomFindTitle;

  /// No description provided for @aiHubCapClassroomFindPrompt.
  ///
  /// In zh, this message translates to:
  /// **'帮我查询今天现在及接下来两节课有哪些空闲教室适合自习。'**
  String get aiHubCapClassroomFindPrompt;

  /// No description provided for @aiHubCapClassroomFindDesc.
  ///
  /// In zh, this message translates to:
  /// **'按时段与教学楼快速筛选当前可用的自习空教室'**
  String get aiHubCapClassroomFindDesc;

  /// No description provided for @aiHubCapNoticeDigestTitle.
  ///
  /// In zh, this message translates to:
  /// **'通知提炼'**
  String get aiHubCapNoticeDigestTitle;

  /// No description provided for @aiHubCapNoticeDigestPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请帮我梳理最近未读的校内通知，提炼重点事项、截止时间和涉及人员。'**
  String get aiHubCapNoticeDigestPrompt;

  /// No description provided for @aiHubCapNoticeDigestDesc.
  ///
  /// In zh, this message translates to:
  /// **'总结未读站内通知要点，提取时间地点与关键要求'**
  String get aiHubCapNoticeDigestDesc;

  /// No description provided for @aiHubCapPersonaMemoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'人设与记忆'**
  String get aiHubCapPersonaMemoryTitle;

  /// No description provided for @aiHubCapPersonaMemoryDesc.
  ///
  /// In zh, this message translates to:
  /// **'定制 AI 助手性格与偏好，管理已记住的个人信息'**
  String get aiHubCapPersonaMemoryDesc;

  /// No description provided for @aiHubContextHomework2.
  ///
  /// In zh, this message translates to:
  /// **'根据这周课表帮我规划作业完成顺序'**
  String get aiHubContextHomework2;

  /// No description provided for @aiHubThinkingInProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在思考…'**
  String get aiHubThinkingInProgress;

  /// No description provided for @aiHubThinkingLabel.
  ///
  /// In zh, this message translates to:
  /// **'思考过程'**
  String get aiHubThinkingLabel;

  /// No description provided for @aiHubToolInProgress.
  ///
  /// In zh, this message translates to:
  /// **'正在调用校园能力…'**
  String get aiHubToolInProgress;

  /// No description provided for @aiHubCopyCode.
  ///
  /// In zh, this message translates to:
  /// **'复制代码'**
  String get aiHubCopyCode;

  /// No description provided for @aiRichTextLoadImage.
  ///
  /// In zh, this message translates to:
  /// **'加载图片'**
  String get aiRichTextLoadImage;

  /// No description provided for @aiRichTextDiagramFullScreen.
  ///
  /// In zh, this message translates to:
  /// **'全屏查看图示'**
  String get aiRichTextDiagramFullScreen;

  /// No description provided for @aiRichTextSaveImage.
  ///
  /// In zh, this message translates to:
  /// **'保存 PNG'**
  String get aiRichTextSaveImage;

  /// No description provided for @aiRichTextShareImage.
  ///
  /// In zh, this message translates to:
  /// **'分享图片'**
  String get aiRichTextShareImage;

  /// No description provided for @aiRichTextImageSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存图片'**
  String get aiRichTextImageSaved;

  /// No description provided for @aiRichTextImageExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'这张图暂时导不出去，等会儿再试。'**
  String get aiRichTextImageExportFailed;

  /// No description provided for @aiRichTextDiagram.
  ///
  /// In zh, this message translates to:
  /// **'图示'**
  String get aiRichTextDiagram;

  /// No description provided for @aiHubCopyMessage.
  ///
  /// In zh, this message translates to:
  /// **'复制内容'**
  String get aiHubCopyMessage;

  /// No description provided for @aiHubCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制到剪贴板'**
  String get aiHubCopied;

  /// No description provided for @aiHubRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get aiHubRetry;

  /// No description provided for @aiHubStopGenerating.
  ///
  /// In zh, this message translates to:
  /// **'停止生成'**
  String get aiHubStopGenerating;

  /// No description provided for @aiHubScrollToBottom.
  ///
  /// In zh, this message translates to:
  /// **'回到底部'**
  String get aiHubScrollToBottom;

  /// No description provided for @aiHubImageAttachedTag.
  ///
  /// In zh, this message translates to:
  /// **'附图'**
  String get aiHubImageAttachedTag;

  /// No description provided for @aiHubEmptyChatHint.
  ///
  /// In zh, this message translates to:
  /// **'问我任何关于课表、作业、成绩、空教室或日程安排的问题'**
  String get aiHubEmptyChatHint;

  /// No description provided for @aiHubRequestFailed.
  ///
  /// In zh, this message translates to:
  /// **'请求未完成：{error}'**
  String aiHubRequestFailed(String error);

  /// No description provided for @aiHubUserRoleLabel.
  ///
  /// In zh, this message translates to:
  /// **'我'**
  String get aiHubUserRoleLabel;

  /// No description provided for @aiHubCardScheduleCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'待确认写入的日程（{count} 项）'**
  String aiHubCardScheduleCreateTitle(int count);

  /// No description provided for @aiHubCardScheduleSelectedCount.
  ///
  /// In zh, this message translates to:
  /// **'已选 {selected}/{total} 项'**
  String aiHubCardScheduleSelectedCount(int selected, int total);

  /// No description provided for @aiHubCardScheduleConfirmWrite.
  ///
  /// In zh, this message translates to:
  /// **'确认写入日程'**
  String get aiHubCardScheduleConfirmWrite;

  /// No description provided for @aiHubCardScheduleWritten.
  ///
  /// In zh, this message translates to:
  /// **'已写入 {count} 项日程并更新提醒'**
  String aiHubCardScheduleWritten(int count);

  /// No description provided for @aiHubCardScheduleEditItem.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get aiHubCardScheduleEditItem;

  /// No description provided for @aiHubCardScheduleTimeUnknown.
  ///
  /// In zh, this message translates to:
  /// **'全天'**
  String get aiHubCardScheduleTimeUnknown;

  /// No description provided for @aiHubCardScheduleTitleLabel.
  ///
  /// In zh, this message translates to:
  /// **'日程标题'**
  String get aiHubCardScheduleTitleLabel;

  /// No description provided for @aiHubCardScheduleDateLabel.
  ///
  /// In zh, this message translates to:
  /// **'日期'**
  String get aiHubCardScheduleDateLabel;

  /// No description provided for @aiHubCardScheduleTimeLabel.
  ///
  /// In zh, this message translates to:
  /// **'时间'**
  String get aiHubCardScheduleTimeLabel;

  /// No description provided for @aiHubCardScheduleNoteLabel.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get aiHubCardScheduleNoteLabel;

  /// No description provided for @aiHubCardScheduleReminderLabel.
  ///
  /// In zh, this message translates to:
  /// **'提醒'**
  String get aiHubCardScheduleReminderLabel;

  /// No description provided for @aiHubCardScheduleNoSelection.
  ///
  /// In zh, this message translates to:
  /// **'请至少勾选一项日程'**
  String get aiHubCardScheduleNoSelection;

  /// No description provided for @aiHubCardScheduleSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get aiHubCardScheduleSelectAll;

  /// No description provided for @aiHubCardScheduleDeselectAll.
  ///
  /// In zh, this message translates to:
  /// **'取消全选'**
  String get aiHubCardScheduleDeselectAll;

  /// No description provided for @aiHubCardScheduleWriteFailed.
  ///
  /// In zh, this message translates to:
  /// **'日程没写进去，再试一次。'**
  String get aiHubCardScheduleWriteFailed;

  /// No description provided for @aiHubCardScheduleMutationTitle.
  ///
  /// In zh, this message translates to:
  /// **'日程变更确认'**
  String get aiHubCardScheduleMutationTitle;

  /// No description provided for @aiHubCardScheduleMutationApply.
  ///
  /// In zh, this message translates to:
  /// **'确认执行'**
  String get aiHubCardScheduleMutationApply;

  /// No description provided for @aiHubCardScheduleMutationApplied.
  ///
  /// In zh, this message translates to:
  /// **'已完成变更'**
  String get aiHubCardScheduleMutationApplied;

  /// No description provided for @aiHubCardScheduleMutationUpdate.
  ///
  /// In zh, this message translates to:
  /// **'修改日程'**
  String get aiHubCardScheduleMutationUpdate;

  /// No description provided for @aiHubCardScheduleMutationDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除日程'**
  String get aiHubCardScheduleMutationDelete;

  /// No description provided for @aiHubCardScheduleMutationComplete.
  ///
  /// In zh, this message translates to:
  /// **'标记完成'**
  String get aiHubCardScheduleMutationComplete;

  /// No description provided for @aiHubCardScheduleMutationFailed.
  ///
  /// In zh, this message translates to:
  /// **'日程变更没完成，再试一次。'**
  String get aiHubCardScheduleMutationFailed;

  /// No description provided for @aiHubCardMemorySavedTitle.
  ///
  /// In zh, this message translates to:
  /// **'已沉淀至个人记忆库'**
  String get aiHubCardMemorySavedTitle;

  /// No description provided for @aiHubCardMemoryUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销记住'**
  String get aiHubCardMemoryUndo;

  /// No description provided for @aiHubCardMemoryUndone.
  ///
  /// In zh, this message translates to:
  /// **'已从记忆库移除'**
  String get aiHubCardMemoryUndone;

  /// No description provided for @aiHubCardControlTitle.
  ///
  /// In zh, this message translates to:
  /// **'客户端操控执行结果'**
  String get aiHubCardControlTitle;

  /// No description provided for @aiHubCardDeepLinkAction.
  ///
  /// In zh, this message translates to:
  /// **'立即前往'**
  String get aiHubCardDeepLinkAction;

  /// No description provided for @aiComposerOptions.
  ///
  /// In zh, this message translates to:
  /// **'更多输入选项'**
  String get aiComposerOptions;

  /// No description provided for @aiComposerUploadFile.
  ///
  /// In zh, this message translates to:
  /// **'上传文件'**
  String get aiComposerUploadFile;

  /// No description provided for @aiComposerUploadImage.
  ///
  /// In zh, this message translates to:
  /// **'上传图片'**
  String get aiComposerUploadImage;

  /// No description provided for @aiComposerSubmenu.
  ///
  /// In zh, this message translates to:
  /// **'{label} ›'**
  String aiComposerSubmenu(String label);

  /// No description provided for @aiComposerModels.
  ///
  /// In zh, this message translates to:
  /// **'模型切换'**
  String get aiComposerModels;

  /// No description provided for @aiComposerPersonas.
  ///
  /// In zh, this message translates to:
  /// **'人格切换'**
  String get aiComposerPersonas;

  /// No description provided for @aiHubInputPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'问问{persona}…'**
  String aiHubInputPlaceholder(String persona);

  /// No description provided for @aiHubSwitchToVoiceTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换语音输入'**
  String get aiHubSwitchToVoiceTooltip;

  /// No description provided for @aiHubSwitchToKeyboardTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切换键盘输入'**
  String get aiHubSwitchToKeyboardTooltip;

  /// No description provided for @aiHubRemoveImageTooltip.
  ///
  /// In zh, this message translates to:
  /// **'移除图片'**
  String get aiHubRemoveImageTooltip;

  /// No description provided for @aiHubSendTooltip.
  ///
  /// In zh, this message translates to:
  /// **'发送'**
  String get aiHubSendTooltip;

  /// No description provided for @aiHubToolsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前模型无法调用工具，本轮将以文字回复。'**
  String get aiHubToolsUnavailable;

  /// No description provided for @aiHubVisionNotSupported.
  ///
  /// In zh, this message translates to:
  /// **'当前所选模型未开启识图能力，可在 AI 接口设置中切换支持识图的模型或开启「识图」开关'**
  String get aiHubVisionNotSupported;

  /// No description provided for @aiHubVoiceHoldToTalk.
  ///
  /// In zh, this message translates to:
  /// **'按住说话'**
  String get aiHubVoiceHoldToTalk;

  /// No description provided for @aiHubVoiceReleaseToSend.
  ///
  /// In zh, this message translates to:
  /// **'松手发送 · 上滑取消 · 右滑转文字'**
  String get aiHubVoiceReleaseToSend;

  /// No description provided for @aiHubVoiceSlideUpCancel.
  ///
  /// In zh, this message translates to:
  /// **'松开手指，取消发送'**
  String get aiHubVoiceSlideUpCancel;

  /// No description provided for @aiHubVoiceSlideRightEdit.
  ///
  /// In zh, this message translates to:
  /// **'松开手指，转文字微调'**
  String get aiHubVoiceSlideRightEdit;

  /// No description provided for @aiHubVoiceListeningPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'正在倾听，请说话…'**
  String get aiHubVoiceListeningPlaceholder;

  /// No description provided for @aiHubVoiceRecognizing.
  ///
  /// In zh, this message translates to:
  /// **'正在识别…'**
  String get aiHubVoiceRecognizing;

  /// No description provided for @aiHubVoiceCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消语音输入'**
  String get aiHubVoiceCancelled;

  /// No description provided for @aiHubVoiceMicDenied.
  ///
  /// In zh, this message translates to:
  /// **'未授予麦克风权限，无法使用语音输入'**
  String get aiHubVoiceMicDenied;

  /// No description provided for @aiHubVoicePermissionTip.
  ///
  /// In zh, this message translates to:
  /// **'请在系统弹窗或设置中允许麦克风权限'**
  String get aiHubVoicePermissionTip;

  /// No description provided for @aiHubVoiceNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'没听清，再说一次。'**
  String get aiHubVoiceNoMatch;

  /// No description provided for @aiHubVoiceUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前设备暂不可用系统语音识别'**
  String get aiHubVoiceUnavailable;

  /// No description provided for @aiHubImageLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'读取图片失败，请重新选择'**
  String get aiHubImageLoadFailed;

  /// No description provided for @aiHubImageTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'图片超过 8 MB，压缩后再发一次。'**
  String get aiHubImageTooLarge;

  /// No description provided for @aiHubSheetPersonaTab.
  ///
  /// In zh, this message translates to:
  /// **'角色人设'**
  String get aiHubSheetPersonaTab;

  /// No description provided for @aiHubSheetMemoryTab.
  ///
  /// In zh, this message translates to:
  /// **'个人记忆库'**
  String get aiHubSheetMemoryTab;

  /// No description provided for @aiHubPersonaActiveTag.
  ///
  /// In zh, this message translates to:
  /// **'当前使用'**
  String get aiHubPersonaActiveTag;

  /// No description provided for @aiHubPersonaCustomTag.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get aiHubPersonaCustomTag;

  /// No description provided for @aiHubPersonaAddButton.
  ///
  /// In zh, this message translates to:
  /// **'新建人设'**
  String get aiHubPersonaAddButton;

  /// No description provided for @aiHubPersonaCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建人设'**
  String get aiHubPersonaCreateTitle;

  /// No description provided for @aiHubPersonaEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑人设'**
  String get aiHubPersonaEditTitle;

  /// No description provided for @aiHubPersonaNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'人设名称'**
  String get aiHubPersonaNameLabel;

  /// No description provided for @aiHubPersonaNameHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：严谨学霸导师'**
  String get aiHubPersonaNameHint;

  /// No description provided for @aiHubPersonaTaglineLabel.
  ///
  /// In zh, this message translates to:
  /// **'一句话简介'**
  String get aiHubPersonaTaglineLabel;

  /// No description provided for @aiHubPersonaTaglineHint.
  ///
  /// In zh, this message translates to:
  /// **'一句话描述 TA 的风格与专长'**
  String get aiHubPersonaTaglineHint;

  /// No description provided for @aiHubPersonaGreetingLabel.
  ///
  /// In zh, this message translates to:
  /// **'问候语模板'**
  String get aiHubPersonaGreetingLabel;

  /// No description provided for @aiHubPersonaGreetingHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：你好，今天想先了解哪些校园动态？'**
  String get aiHubPersonaGreetingHint;

  /// No description provided for @aiHubPersonaPromptHint.
  ///
  /// In zh, this message translates to:
  /// **'描述助手的语气、回答风格与侧重点'**
  String get aiHubPersonaPromptHint;

  /// No description provided for @aiHubPersonaDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除自定义人设'**
  String get aiHubPersonaDeleteTitle;

  /// No description provided for @aiHubPersonaDeleteMessage.
  ///
  /// In zh, this message translates to:
  /// **'确认删除助手「{name}」吗？'**
  String aiHubPersonaDeleteMessage(String name);

  /// No description provided for @aiHubPersonaSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已保存人设「{name}」'**
  String aiHubPersonaSavedToast(String name);

  /// No description provided for @aiHubPersonaDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除人设「{name}」'**
  String aiHubPersonaDeletedToast(String name);

  /// No description provided for @aiHubPersonaSwitchedToast.
  ///
  /// In zh, this message translates to:
  /// **'已切换人设为「{name}」'**
  String aiHubPersonaSwitchedToast(String name);

  /// No description provided for @aiHubMemoryAddButton.
  ///
  /// In zh, this message translates to:
  /// **'新增记忆'**
  String get aiHubMemoryAddButton;

  /// No description provided for @aiHubMemoryCreateTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增记忆'**
  String get aiHubMemoryCreateTitle;

  /// No description provided for @aiHubMemoryEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑记忆'**
  String get aiHubMemoryEditTitle;

  /// No description provided for @aiHubMemoryClearAllButton.
  ///
  /// In zh, this message translates to:
  /// **'清空该助手的记忆'**
  String get aiHubMemoryClearAllButton;

  /// No description provided for @aiHubMemoryClearConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'清空该助手的记忆'**
  String get aiHubMemoryClearConfirmTitle;

  /// No description provided for @aiHubMemoryClearConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'确认删除该助手拥有的 {count} 条记忆吗？此操作不可撤销。'**
  String aiHubMemoryClearConfirmMessage(int count);

  /// No description provided for @aiHubMemoryContentLabel.
  ///
  /// In zh, this message translates to:
  /// **'记忆内容'**
  String get aiHubMemoryContentLabel;

  /// No description provided for @aiHubMemoryContentHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：我是软件工程专业，习惯晚上去图书馆三楼自习'**
  String get aiHubMemoryContentHint;

  /// No description provided for @aiHubMemoryCategoryLabel.
  ///
  /// In zh, this message translates to:
  /// **'分类'**
  String get aiHubMemoryCategoryLabel;

  /// No description provided for @aiHubMemoryCategoryHabit.
  ///
  /// In zh, this message translates to:
  /// **'作息习惯'**
  String get aiHubMemoryCategoryHabit;

  /// No description provided for @aiHubMemoryCategoryProfile.
  ///
  /// In zh, this message translates to:
  /// **'用户画像'**
  String get aiHubMemoryCategoryProfile;

  /// No description provided for @aiHubMemoryCategoryTask.
  ///
  /// In zh, this message translates to:
  /// **'任务约定'**
  String get aiHubMemoryCategoryTask;

  /// No description provided for @aiHubMemoryCategoryAcademic.
  ///
  /// In zh, this message translates to:
  /// **'学业背景'**
  String get aiHubMemoryCategoryAcademic;

  /// No description provided for @aiHubMemoryCategoryLife.
  ///
  /// In zh, this message translates to:
  /// **'校园生活'**
  String get aiHubMemoryCategoryLife;

  /// No description provided for @aiHubMemoryCategoryOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get aiHubMemoryCategoryOther;

  /// No description provided for @aiHubMemorySearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索记忆内容'**
  String get aiHubMemorySearchHint;

  /// No description provided for @aiHubMemoryFilterAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get aiHubMemoryFilterAll;

  /// No description provided for @aiHubMemoryStatusFilterActive.
  ///
  /// In zh, this message translates to:
  /// **'有效'**
  String get aiHubMemoryStatusFilterActive;

  /// No description provided for @aiHubMemoryStatusFilterArchived.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get aiHubMemoryStatusFilterArchived;

  /// No description provided for @aiHubMemorySharedBadge.
  ///
  /// In zh, this message translates to:
  /// **'跨人格共享'**
  String get aiHubMemorySharedBadge;

  /// No description provided for @aiHubMemoryArchivedBadge.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get aiHubMemoryArchivedBadge;

  /// No description provided for @aiHubMemoryForgottenBadge.
  ///
  /// In zh, this message translates to:
  /// **'已遗忘'**
  String get aiHubMemoryForgottenBadge;

  /// No description provided for @aiHubMemoryOwnerBadge.
  ///
  /// In zh, this message translates to:
  /// **'所属：{name}'**
  String aiHubMemoryOwnerBadge(String name);

  /// No description provided for @aiHubMemoryActionArchive.
  ///
  /// In zh, this message translates to:
  /// **'归档'**
  String get aiHubMemoryActionArchive;

  /// No description provided for @aiHubMemoryActionRestore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get aiHubMemoryActionRestore;

  /// No description provided for @aiHubMemoryActionSetCore.
  ///
  /// In zh, this message translates to:
  /// **'设为常驻'**
  String get aiHubMemoryActionSetCore;

  /// No description provided for @aiHubMemoryActionClearCore.
  ///
  /// In zh, this message translates to:
  /// **'取消常驻'**
  String get aiHubMemoryActionClearCore;

  /// No description provided for @aiHubMemoryActionHistory.
  ///
  /// In zh, this message translates to:
  /// **'历史版本'**
  String get aiHubMemoryActionHistory;

  /// No description provided for @aiHubMemoryArchiveToast.
  ///
  /// In zh, this message translates to:
  /// **'已归档，摘要仍可在相关对话中召回'**
  String get aiHubMemoryArchiveToast;

  /// No description provided for @aiHubMemoryArchivePlainToast.
  ///
  /// In zh, this message translates to:
  /// **'已归档该条记忆'**
  String get aiHubMemoryArchivePlainToast;

  /// No description provided for @aiHubMemoryRestoreToast.
  ///
  /// In zh, this message translates to:
  /// **'已恢复该条记忆'**
  String get aiHubMemoryRestoreToast;

  /// No description provided for @aiHubMemoryForgetTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这条长期记忆'**
  String get aiHubMemoryForgetTitle;

  /// No description provided for @aiHubMemoryForgetMessage.
  ///
  /// In zh, this message translates to:
  /// **'仅删除这条长期记忆，原始聊天仍保留。删除后不会参与常驻、自动召回和后台整理。'**
  String get aiHubMemoryForgetMessage;

  /// No description provided for @aiHubMemoryForgetToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除这条长期记忆，原始聊天仍保留'**
  String get aiHubMemoryForgetToast;

  /// No description provided for @aiHubMemoryCoreToast.
  ///
  /// In zh, this message translates to:
  /// **'已更新常驻设置'**
  String get aiHubMemoryCoreToast;

  /// No description provided for @aiHubMemoryBudgetTitle.
  ///
  /// In zh, this message translates to:
  /// **'常驻预算'**
  String get aiHubMemoryBudgetTitle;

  /// No description provided for @aiHubMemoryBudgetOver.
  ///
  /// In zh, this message translates to:
  /// **'超出预算，请合并或取消部分常驻'**
  String get aiHubMemoryBudgetOver;

  /// No description provided for @aiHubMemoryBudgetTotal.
  ///
  /// In zh, this message translates to:
  /// **'总计 {used}/{limit}'**
  String aiHubMemoryBudgetTotal(int used, int limit);

  /// No description provided for @aiHubMemorySemanticTitle.
  ///
  /// In zh, this message translates to:
  /// **'语义召回'**
  String get aiHubMemorySemanticTitle;

  /// No description provided for @aiHubMemorySemanticOn.
  ///
  /// In zh, this message translates to:
  /// **'已启用在线语义召回'**
  String get aiHubMemorySemanticOn;

  /// No description provided for @aiHubMemorySemanticOff.
  ///
  /// In zh, this message translates to:
  /// **'未配置 embedding 模型，仅使用本地关键词'**
  String get aiHubMemorySemanticOff;

  /// No description provided for @aiHubMemorySemanticLast.
  ///
  /// In zh, this message translates to:
  /// **'最近一轮命中 {count} 条'**
  String aiHubMemorySemanticLast(int count);

  /// No description provided for @aiHubMemorySemanticDegraded.
  ///
  /// In zh, this message translates to:
  /// **'上次召回已降级：{reason}'**
  String aiHubMemorySemanticDegraded(String reason);

  /// No description provided for @aiHubMemoryDegradationNoRoute.
  ///
  /// In zh, this message translates to:
  /// **'没有可用的 embedding 路由'**
  String get aiHubMemoryDegradationNoRoute;

  /// No description provided for @aiHubMemoryDegradationDisabled.
  ///
  /// In zh, this message translates to:
  /// **'语义召回未启用'**
  String get aiHubMemoryDegradationDisabled;

  /// No description provided for @aiHubMemoryDegradationTimeout.
  ///
  /// In zh, this message translates to:
  /// **'在线语义请求超时'**
  String get aiHubMemoryDegradationTimeout;

  /// No description provided for @aiHubMemoryDegradationFailed.
  ///
  /// In zh, this message translates to:
  /// **'在线语义请求失败'**
  String get aiHubMemoryDegradationFailed;

  /// No description provided for @aiHubMemoryDegradationRateLimited.
  ///
  /// In zh, this message translates to:
  /// **'在线语义服务限流'**
  String get aiHubMemoryDegradationRateLimited;

  /// No description provided for @aiHubMemoryDegradationSensitive.
  ///
  /// In zh, this message translates to:
  /// **'当前问题含敏感信息，已禁止外发'**
  String get aiHubMemoryDegradationSensitive;

  /// No description provided for @aiHubMemoryDegradationNoSignal.
  ///
  /// In zh, this message translates to:
  /// **'本轮无检索信号'**
  String get aiHubMemoryDegradationNoSignal;

  /// No description provided for @aiHubMemoryOperationsTitle.
  ///
  /// In zh, this message translates to:
  /// **'整理记录'**
  String get aiHubMemoryOperationsTitle;

  /// No description provided for @aiHubMemoryOperationsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无整理记录'**
  String get aiHubMemoryOperationsEmpty;

  /// No description provided for @aiHubMemoryOperationsEntry.
  ///
  /// In zh, this message translates to:
  /// **'查看整理记录'**
  String get aiHubMemoryOperationsEntry;

  /// No description provided for @aiHubMemoryOperationsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条记录'**
  String aiHubMemoryOperationsCount(int count);

  /// No description provided for @aiHubMemoryOperationAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增'**
  String get aiHubMemoryOperationAdd;

  /// No description provided for @aiHubMemoryOperationUpdate.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get aiHubMemoryOperationUpdate;

  /// No description provided for @aiHubMemoryOperationMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并'**
  String get aiHubMemoryOperationMerge;

  /// No description provided for @aiHubMemoryOperationArchive.
  ///
  /// In zh, this message translates to:
  /// **'归档'**
  String get aiHubMemoryOperationArchive;

  /// No description provided for @aiHubMemoryOperationRestore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get aiHubMemoryOperationRestore;

  /// No description provided for @aiHubMemoryOperationForget.
  ///
  /// In zh, this message translates to:
  /// **'遗忘'**
  String get aiHubMemoryOperationForget;

  /// No description provided for @aiHubMemoryOperationImport.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get aiHubMemoryOperationImport;

  /// No description provided for @aiHubMemoryOperationCuration.
  ///
  /// In zh, this message translates to:
  /// **'后台整理'**
  String get aiHubMemoryOperationCuration;

  /// No description provided for @aiHubMemoryActorUser.
  ///
  /// In zh, this message translates to:
  /// **'用户'**
  String get aiHubMemoryActorUser;

  /// No description provided for @aiHubMemoryActorDialogue.
  ///
  /// In zh, this message translates to:
  /// **'对话模型'**
  String get aiHubMemoryActorDialogue;

  /// No description provided for @aiHubMemoryActorBackground.
  ///
  /// In zh, this message translates to:
  /// **'后台任务'**
  String get aiHubMemoryActorBackground;

  /// No description provided for @aiHubMemoryActorImport.
  ///
  /// In zh, this message translates to:
  /// **'备份导入'**
  String get aiHubMemoryActorImport;

  /// No description provided for @aiHubMemoryOperationResult.
  ///
  /// In zh, this message translates to:
  /// **'{kind} · {actor}'**
  String aiHubMemoryOperationResult(String kind, String actor);

  /// No description provided for @aiHubMemoryOperationConflicts.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条冲突'**
  String aiHubMemoryOperationConflicts(int count);

  /// No description provided for @aiHubMemoryOperationPreviewEmpty.
  ///
  /// In zh, this message translates to:
  /// **'（无正文快照）'**
  String get aiHubMemoryOperationPreviewEmpty;

  /// No description provided for @aiHubMemoryHistoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'历史版本'**
  String get aiHubMemoryHistoryTitle;

  /// No description provided for @aiHubMemoryHistoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无历史版本'**
  String get aiHubMemoryHistoryEmpty;

  /// No description provided for @aiHubMemoryHistoryRevision.
  ///
  /// In zh, this message translates to:
  /// **'版本 {revision}'**
  String aiHubMemoryHistoryRevision(int revision);

  /// No description provided for @aiHubMemoryHistoryBefore.
  ///
  /// In zh, this message translates to:
  /// **'变更前'**
  String get aiHubMemoryHistoryBefore;

  /// No description provided for @aiHubMemoryHistoryAfter.
  ///
  /// In zh, this message translates to:
  /// **'变更后'**
  String get aiHubMemoryHistoryAfter;

  /// No description provided for @aiHubMemoryHistorySource.
  ///
  /// In zh, this message translates to:
  /// **'来源会话：{id}'**
  String aiHubMemoryHistorySource(String id);

  /// No description provided for @aiHubMemoryHistoryReason.
  ///
  /// In zh, this message translates to:
  /// **'原因：{reason}'**
  String aiHubMemoryHistoryReason(String reason);

  /// No description provided for @aiHubMemoryCurationRun.
  ///
  /// In zh, this message translates to:
  /// **'立即整理'**
  String get aiHubMemoryCurationRun;

  /// No description provided for @aiHubMemoryCurationRunning.
  ///
  /// In zh, this message translates to:
  /// **'正在整理…'**
  String get aiHubMemoryCurationRunning;

  /// No description provided for @aiHubMemoryCurationDone.
  ///
  /// In zh, this message translates to:
  /// **'已整理 {merged} 组合并、{archived} 条归档'**
  String aiHubMemoryCurationDone(int merged, int archived);

  /// No description provided for @aiHubMemoryCurationNoChange.
  ///
  /// In zh, this message translates to:
  /// **'没有需要整理的记忆'**
  String get aiHubMemoryCurationNoChange;

  /// No description provided for @aiHubMemoryCurationFailed.
  ///
  /// In zh, this message translates to:
  /// **'整理失败，请稍后重试'**
  String get aiHubMemoryCurationFailed;

  /// No description provided for @aiHubMemoryCurationLast.
  ///
  /// In zh, this message translates to:
  /// **'上次整理：{time}'**
  String aiHubMemoryCurationLast(String time);

  /// No description provided for @aiHubMemoryCurationNever.
  ///
  /// In zh, this message translates to:
  /// **'尚未整理'**
  String get aiHubMemoryCurationNever;

  /// No description provided for @aiHubMemorySearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的记忆'**
  String get aiHubMemorySearchEmpty;

  /// No description provided for @aiHubBackupExportTitle.
  ///
  /// In zh, this message translates to:
  /// **'加密导出'**
  String get aiHubBackupExportTitle;

  /// No description provided for @aiHubBackupExportSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'用口令加密人格与记忆，可在本机或新设备恢复'**
  String get aiHubBackupExportSubtitle;

  /// No description provided for @aiHubBackupExportPassword.
  ///
  /// In zh, this message translates to:
  /// **'设置导出密码'**
  String get aiHubBackupExportPassword;

  /// No description provided for @aiHubBackupExportPasswordConfirm.
  ///
  /// In zh, this message translates to:
  /// **'再次输入密码'**
  String get aiHubBackupExportPasswordConfirm;

  /// No description provided for @aiHubBackupExportPasswordHint.
  ///
  /// In zh, this message translates to:
  /// **'至少 8 位；密码无法找回，请自行妥善保管'**
  String get aiHubBackupExportPasswordHint;

  /// No description provided for @aiHubBackupExportPasswordTooShort.
  ///
  /// In zh, this message translates to:
  /// **'密码至少 8 位'**
  String get aiHubBackupExportPasswordTooShort;

  /// No description provided for @aiHubBackupExportPasswordMismatch.
  ///
  /// In zh, this message translates to:
  /// **'两次输入的密码不一致'**
  String get aiHubBackupExportPasswordMismatch;

  /// No description provided for @aiHubBackupExportAction.
  ///
  /// In zh, this message translates to:
  /// **'导出加密备份'**
  String get aiHubBackupExportAction;

  /// No description provided for @aiHubBackupExportSuccess.
  ///
  /// In zh, this message translates to:
  /// **'加密备份已导出'**
  String get aiHubBackupExportSuccess;

  /// No description provided for @aiHubBackupExportCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消导出'**
  String get aiHubBackupExportCancelled;

  /// No description provided for @aiHubBackupExportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出失败，请稍后重试'**
  String get aiHubBackupExportFailed;

  /// No description provided for @aiHubBackupExportWarning.
  ///
  /// In zh, this message translates to:
  /// **'密码无法找回；备份中不含 API Key、密码与 Cookie'**
  String get aiHubBackupExportWarning;

  /// No description provided for @aiHubBackupImportSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择 .hatubackup 文件，先预览再合入'**
  String get aiHubBackupImportSubtitle;

  /// No description provided for @aiHubBackupImportAction.
  ///
  /// In zh, this message translates to:
  /// **'选择备份文件'**
  String get aiHubBackupImportAction;

  /// No description provided for @aiHubBackupImportPickFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取所选文件'**
  String get aiHubBackupImportPickFailed;

  /// No description provided for @aiHubBackupImportPasswordTitle.
  ///
  /// In zh, this message translates to:
  /// **'输入备份密码'**
  String get aiHubBackupImportPasswordTitle;

  /// No description provided for @aiHubBackupImportWrongPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码错误或文件已被篡改'**
  String get aiHubBackupImportWrongPassword;

  /// No description provided for @aiHubBackupImportUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'备份格式版本不受支持'**
  String get aiHubBackupImportUnsupported;

  /// No description provided for @aiHubBackupImportCorrupt.
  ///
  /// In zh, this message translates to:
  /// **'备份文件损坏或格式不正确'**
  String get aiHubBackupImportCorrupt;

  /// No description provided for @aiHubBackupImportPreviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入预览'**
  String get aiHubBackupImportPreviewTitle;

  /// No description provided for @aiHubBackupImportPreviewSummary.
  ///
  /// In zh, this message translates to:
  /// **'人格 {personas} 个 · 记忆 {memories} 条 · 归档 {archived} 条 · 冲突 {conflicts} 条'**
  String aiHubBackupImportPreviewSummary(
    int personas,
    int memories,
    int archived,
    int conflicts,
  );

  /// No description provided for @aiHubBackupImportPreviewForgotten.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条已遗忘记忆默认保持遗忘'**
  String aiHubBackupImportPreviewForgotten(int count);

  /// No description provided for @aiHubBackupImportPreviewRestoreForgotten.
  ///
  /// In zh, this message translates to:
  /// **'同时恢复已遗忘条目'**
  String get aiHubBackupImportPreviewRestoreForgotten;

  /// No description provided for @aiHubBackupImportPreviewRestoring.
  ///
  /// In zh, this message translates to:
  /// **'将恢复 {count} 条已遗忘记忆'**
  String aiHubBackupImportPreviewRestoring(int count);

  /// No description provided for @aiHubBackupImportMergeAction.
  ///
  /// In zh, this message translates to:
  /// **'合入当前数据'**
  String get aiHubBackupImportMergeAction;

  /// No description provided for @aiHubBackupImportSuccess.
  ///
  /// In zh, this message translates to:
  /// **'已合入 {memories} 条记忆'**
  String aiHubBackupImportSuccess(int memories);

  /// No description provided for @aiHubBackupImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败，现有数据未改动'**
  String get aiHubBackupImportFailed;

  /// No description provided for @aiHubBackupImportEmpty.
  ///
  /// In zh, this message translates to:
  /// **'备份中没有可导入的内容'**
  String get aiHubBackupImportEmpty;

  /// No description provided for @aiSettingsEmbeddingTitle.
  ///
  /// In zh, this message translates to:
  /// **'语义记忆召回'**
  String get aiSettingsEmbeddingTitle;

  /// No description provided for @aiSettingsEmbeddingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'复用当前供应商与密钥调用 embedding；失败自动降级为本地关键词'**
  String get aiSettingsEmbeddingSubtitle;

  /// No description provided for @aiSettingsEmbeddingEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用在线语义召回'**
  String get aiSettingsEmbeddingEnabled;

  /// No description provided for @aiSettingsEmbeddingProvider.
  ///
  /// In zh, this message translates to:
  /// **'Embedding 供应商'**
  String get aiSettingsEmbeddingProvider;

  /// No description provided for @aiSettingsEmbeddingModel.
  ///
  /// In zh, this message translates to:
  /// **'Embedding 模型 ID'**
  String get aiSettingsEmbeddingModel;

  /// No description provided for @aiSettingsEmbeddingModelHint.
  ///
  /// In zh, this message translates to:
  /// **'例如 text-embedding-3-small'**
  String get aiSettingsEmbeddingModelHint;

  /// No description provided for @aiSettingsEmbeddingSaved.
  ///
  /// In zh, this message translates to:
  /// **'语义召回设置已保存'**
  String get aiSettingsEmbeddingSaved;

  /// No description provided for @aiSettingsCurationTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台自动整理'**
  String get aiSettingsCurationTitle;

  /// No description provided for @aiSettingsCurationSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'每日最多一次，本地合并重复与归档旧任务，可在整理记录查看'**
  String get aiSettingsCurationSubtitle;

  /// No description provided for @aiHubMemoryCountSummary.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 条记忆'**
  String aiHubMemoryCountSummary(int count);

  /// No description provided for @aiHubMemoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无记忆条目。在对话中对 AI 说「帮我记住…」，或点击右上角手动添加。'**
  String get aiHubMemoryEmpty;

  /// No description provided for @aiHubMemorySavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已保存至个人记忆库'**
  String get aiHubMemorySavedToast;

  /// No description provided for @aiHubMemoryClearedToast.
  ///
  /// In zh, this message translates to:
  /// **'已清空该助手拥有的记忆'**
  String get aiHubMemoryClearedToast;

  /// No description provided for @aiHubSessionsSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'对话历史'**
  String get aiHubSessionsSheetTitle;

  /// No description provided for @aiHubSessionsClearAll.
  ///
  /// In zh, this message translates to:
  /// **'清空当前助手的历史'**
  String get aiHubSessionsClearAll;

  /// No description provided for @aiHubSessionsClearConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'清空对话历史'**
  String get aiHubSessionsClearConfirmTitle;

  /// No description provided for @aiHubSessionsClearConfirmMessage.
  ///
  /// In zh, this message translates to:
  /// **'确认删除全部历史对话吗？'**
  String get aiHubSessionsClearConfirmMessage;

  /// No description provided for @aiHubSessionsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无历史对话记录'**
  String get aiHubSessionsEmpty;

  /// No description provided for @aiHubSessionUntitled.
  ///
  /// In zh, this message translates to:
  /// **'新对话'**
  String get aiHubSessionUntitled;

  /// No description provided for @aiHubSessionActiveTag.
  ///
  /// In zh, this message translates to:
  /// **'当前'**
  String get aiHubSessionActiveTag;

  /// No description provided for @aiHubSessionMessageCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条消息'**
  String aiHubSessionMessageCount(int count);

  /// No description provided for @aiHubForkSession.
  ///
  /// In zh, this message translates to:
  /// **'从此处分叉新对话'**
  String get aiHubForkSession;

  /// No description provided for @aiHubTurnDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这条提问和回复'**
  String get aiHubTurnDeleteTitle;

  /// No description provided for @aiHubSessionDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除对话'**
  String get aiHubSessionDeleteTitle;

  /// No description provided for @aiHubSessionDeleteMessage.
  ///
  /// In zh, this message translates to:
  /// **'确认删除「{title}」吗？'**
  String aiHubSessionDeleteMessage(String title);

  /// No description provided for @aiHubSessionDeletedToast.
  ///
  /// In zh, this message translates to:
  /// **'已删除对话'**
  String get aiHubSessionDeletedToast;

  /// No description provided for @aiHubSessionsClearedToast.
  ///
  /// In zh, this message translates to:
  /// **'已清空对话历史'**
  String get aiHubSessionsClearedToast;

  /// No description provided for @aiHubEditAction.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get aiHubEditAction;

  /// No description provided for @aiHubCollapseAction.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get aiHubCollapseAction;

  /// No description provided for @aiHubExpandAction.
  ///
  /// In zh, this message translates to:
  /// **'展开'**
  String get aiHubExpandAction;

  /// No description provided for @aiHubDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get aiHubDeleteAction;

  /// No description provided for @aiHubCancelAction.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get aiHubCancelAction;

  /// No description provided for @aiHubSaveAction.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get aiHubSaveAction;

  /// No description provided for @aiHubConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get aiHubConfirmAction;

  /// No description provided for @aiHubCardPluginFeatureTag.
  ///
  /// In zh, this message translates to:
  /// **'插件功能'**
  String get aiHubCardPluginFeatureTag;

  /// No description provided for @aiHubCardPluginExtensionTag.
  ///
  /// In zh, this message translates to:
  /// **'插件扩展'**
  String get aiHubCardPluginExtensionTag;

  /// No description provided for @aiHubCardPluginCenterTag.
  ///
  /// In zh, this message translates to:
  /// **'插件中心'**
  String get aiHubCardPluginCenterTag;

  /// No description provided for @aiHubCardPluginOpenNodeAction.
  ///
  /// In zh, this message translates to:
  /// **'打开功能'**
  String get aiHubCardPluginOpenNodeAction;

  /// No description provided for @aiHubCardPluginRunExtensionAction.
  ///
  /// In zh, this message translates to:
  /// **'执行扩展'**
  String get aiHubCardPluginRunExtensionAction;

  /// No description provided for @aiHubCardPluginOpenCenterAction.
  ///
  /// In zh, this message translates to:
  /// **'管理插件'**
  String get aiHubCardPluginOpenCenterAction;

  /// No description provided for @aiHubPluginUnavailableToast.
  ///
  /// In zh, this message translates to:
  /// **'该插件能力当前未启用或已卸载'**
  String get aiHubPluginUnavailableToast;

  /// No description provided for @aiHubAssistantLoadError.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取助手与记忆'**
  String get aiHubAssistantLoadError;

  /// No description provided for @aiHubAssistantWriteError.
  ///
  /// In zh, this message translates to:
  /// **'刚才那一步没完成，再试一次。'**
  String get aiHubAssistantWriteError;

  /// No description provided for @aiHubSheetRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get aiHubSheetRetry;

  /// No description provided for @aiHubSoulTitle.
  ///
  /// In zh, this message translates to:
  /// **'SOUL（Markdown 原文）'**
  String get aiHubSoulTitle;

  /// No description provided for @aiHubSoulImport.
  ///
  /// In zh, this message translates to:
  /// **'导入 SOUL（.md）'**
  String get aiHubSoulImport;

  /// No description provided for @aiHubSoulImportCreate.
  ///
  /// In zh, this message translates to:
  /// **'用文件新建助手'**
  String get aiHubSoulImportCreate;

  /// No description provided for @aiHubSoulImportReplace.
  ///
  /// In zh, this message translates to:
  /// **'替换「{name}」的 SOUL'**
  String aiHubSoulImportReplace(String name);

  /// No description provided for @aiHubSoulImportReplaceHint.
  ///
  /// In zh, this message translates to:
  /// **'仅替换 SOUL 原文，保留助手名称、头像、记忆和会话。'**
  String get aiHubSoulImportReplaceHint;

  /// No description provided for @aiHubSoulImportError.
  ///
  /// In zh, this message translates to:
  /// **'请选择包含文本且不超过 64 KiB 的 UTF-8 Markdown 文件。'**
  String get aiHubSoulImportError;

  /// No description provided for @aiHubSoulLengthError.
  ///
  /// In zh, this message translates to:
  /// **'SOUL 原文不能超过 64 KiB。'**
  String get aiHubSoulLengthError;

  /// No description provided for @aiHubSoulSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存 SOUL'**
  String get aiHubSoulSaved;

  /// No description provided for @aiHubSoulHistory.
  ///
  /// In zh, this message translates to:
  /// **'SOUL 历史版本'**
  String get aiHubSoulHistory;

  /// No description provided for @aiHubSoulHistoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无 SOUL 历史版本'**
  String get aiHubSoulHistoryEmpty;

  /// No description provided for @aiHubSoulVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本 {version}'**
  String aiHubSoulVersion(int version);

  /// No description provided for @aiHubSoulRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复此 SOUL 版本？'**
  String get aiHubSoulRestoreTitle;

  /// No description provided for @aiHubSoulRestoreHint.
  ///
  /// In zh, this message translates to:
  /// **'此版本将成为当前 SOUL，当前版本将进入历史记录。'**
  String get aiHubSoulRestoreHint;

  /// No description provided for @aiHubRestoreAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get aiHubRestoreAction;

  /// No description provided for @aiHubPersonaAvatarLabel.
  ///
  /// In zh, this message translates to:
  /// **'头像'**
  String get aiHubPersonaAvatarLabel;

  /// No description provided for @aiHubPersonaAvatarBot.
  ///
  /// In zh, this message translates to:
  /// **'通用助手'**
  String get aiHubPersonaAvatarBot;

  /// No description provided for @aiHubPersonaAvatarBook.
  ///
  /// In zh, this message translates to:
  /// **'学习'**
  String get aiHubPersonaAvatarBook;

  /// No description provided for @aiHubPersonaAvatarSparkle.
  ///
  /// In zh, this message translates to:
  /// **'灵感'**
  String get aiHubPersonaAvatarSparkle;

  /// No description provided for @aiHubPersonaAvatarHeart.
  ///
  /// In zh, this message translates to:
  /// **'陪伴'**
  String get aiHubPersonaAvatarHeart;

  /// No description provided for @aiHubPersonaAvatarSchedule.
  ///
  /// In zh, this message translates to:
  /// **'日程规划'**
  String get aiHubPersonaAvatarSchedule;

  /// No description provided for @aiHubPersonaAvatarDue.
  ///
  /// In zh, this message translates to:
  /// **'赶 Due'**
  String get aiHubPersonaAvatarDue;

  /// No description provided for @aiHubPersonaAvatarCampus.
  ///
  /// In zh, this message translates to:
  /// **'校园向导'**
  String get aiHubPersonaAvatarCampus;

  /// No description provided for @aiHubPersonaAvatarColorOriginalLightCoolBlue.
  ///
  /// In zh, this message translates to:
  /// **'原底色 · 浅冷蓝'**
  String get aiHubPersonaAvatarColorOriginalLightCoolBlue;

  /// No description provided for @aiHubPersonaAvatarColorLightCoral.
  ///
  /// In zh, this message translates to:
  /// **'浅珊瑚'**
  String get aiHubPersonaAvatarColorLightCoral;

  /// No description provided for @aiHubPersonaAvatarColorSageGreen.
  ///
  /// In zh, this message translates to:
  /// **'鼠尾草绿'**
  String get aiHubPersonaAvatarColorSageGreen;

  /// No description provided for @aiHubPersonaAvatarColorWheatYellow.
  ///
  /// In zh, this message translates to:
  /// **'麦黄'**
  String get aiHubPersonaAvatarColorWheatYellow;

  /// No description provided for @aiHubPersonaAvatarColorSkyAzure.
  ///
  /// In zh, this message translates to:
  /// **'天青'**
  String get aiHubPersonaAvatarColorSkyAzure;

  /// No description provided for @aiHubPersonaAvatarColorLotusPurple.
  ///
  /// In zh, this message translates to:
  /// **'藕紫'**
  String get aiHubPersonaAvatarColorLotusPurple;

  /// No description provided for @aiHubPersonaAvatarColorWarmTerracotta.
  ///
  /// In zh, this message translates to:
  /// **'暖陶土'**
  String get aiHubPersonaAvatarColorWarmTerracotta;

  /// No description provided for @aiHubPersonaAvatarColorGrayBlue.
  ///
  /// In zh, this message translates to:
  /// **'灰蓝'**
  String get aiHubPersonaAvatarColorGrayBlue;

  /// No description provided for @aiHubPersonaAvatarColorDeepTeal.
  ///
  /// In zh, this message translates to:
  /// **'深青'**
  String get aiHubPersonaAvatarColorDeepTeal;

  /// No description provided for @aiHubPersonaAvatarColorDeepIndigoPurple.
  ///
  /// In zh, this message translates to:
  /// **'深靛紫'**
  String get aiHubPersonaAvatarColorDeepIndigoPurple;

  /// No description provided for @aiHubPersonaAvatarColorOriginalLightSageGreen.
  ///
  /// In zh, this message translates to:
  /// **'原底色 · 浅鼠尾草绿'**
  String get aiHubPersonaAvatarColorOriginalLightSageGreen;

  /// No description provided for @aiHubPersonaAvatarColorMaltYellow.
  ///
  /// In zh, this message translates to:
  /// **'麦芽黄'**
  String get aiHubPersonaAvatarColorMaltYellow;

  /// No description provided for @aiHubPersonaAvatarColorShallowWaterCyan.
  ///
  /// In zh, this message translates to:
  /// **'浅水青'**
  String get aiHubPersonaAvatarColorShallowWaterCyan;

  /// No description provided for @aiHubPersonaAvatarColorRosePottery.
  ///
  /// In zh, this message translates to:
  /// **'玫瑰陶'**
  String get aiHubPersonaAvatarColorRosePottery;

  /// No description provided for @aiHubPersonaAvatarColorMossGreen.
  ///
  /// In zh, this message translates to:
  /// **'苔绿'**
  String get aiHubPersonaAvatarColorMossGreen;

  /// No description provided for @aiHubPersonaAvatarColorBluePurple.
  ///
  /// In zh, this message translates to:
  /// **'蓝紫'**
  String get aiHubPersonaAvatarColorBluePurple;

  /// No description provided for @aiHubPersonaAvatarColorMistyBlueGray.
  ///
  /// In zh, this message translates to:
  /// **'雾蓝灰'**
  String get aiHubPersonaAvatarColorMistyBlueGray;

  /// No description provided for @aiHubPersonaAvatarColorGrayRose.
  ///
  /// In zh, this message translates to:
  /// **'灰玫瑰'**
  String get aiHubPersonaAvatarColorGrayRose;

  /// No description provided for @aiHubPersonaAvatarColorPinkGrayRose.
  ///
  /// In zh, this message translates to:
  /// **'粉灰玫瑰'**
  String get aiHubPersonaAvatarColorPinkGrayRose;

  /// No description provided for @aiHubPersonaAvatarColorMediumBlue.
  ///
  /// In zh, this message translates to:
  /// **'中蓝'**
  String get aiHubPersonaAvatarColorMediumBlue;

  /// No description provided for @aiHubPersonaAvatarColorGrayPurpleBlue.
  ///
  /// In zh, this message translates to:
  /// **'灰紫蓝'**
  String get aiHubPersonaAvatarColorGrayPurpleBlue;

  /// No description provided for @aiHubPersonaAvatarColorWarmBrown.
  ///
  /// In zh, this message translates to:
  /// **'暖棕'**
  String get aiHubPersonaAvatarColorWarmBrown;

  /// No description provided for @aiHubPersonaAvatarColorCyanGray.
  ///
  /// In zh, this message translates to:
  /// **'青灰'**
  String get aiHubPersonaAvatarColorCyanGray;

  /// No description provided for @aiHubPersonaAvatarColorDeepPurpleGray.
  ///
  /// In zh, this message translates to:
  /// **'深紫灰'**
  String get aiHubPersonaAvatarColorDeepPurpleGray;

  /// No description provided for @aiHubPersonaAvatarColorDeepBlueGray.
  ///
  /// In zh, this message translates to:
  /// **'深蓝灰'**
  String get aiHubPersonaAvatarColorDeepBlueGray;

  /// No description provided for @aiHubPersonaAvatarColorOriginalMutedRose.
  ///
  /// In zh, this message translates to:
  /// **'原底色 · 灰调玫瑰'**
  String get aiHubPersonaAvatarColorOriginalMutedRose;

  /// No description provided for @aiHubPersonaAvatarColorLightLotusRoot.
  ///
  /// In zh, this message translates to:
  /// **'浅藕荷'**
  String get aiHubPersonaAvatarColorLightLotusRoot;

  /// No description provided for @aiHubPersonaAvatarColorMistySkyBlue.
  ///
  /// In zh, this message translates to:
  /// **'雾天青'**
  String get aiHubPersonaAvatarColorMistySkyBlue;

  /// No description provided for @aiHubPersonaAvatarColorLightWheat.
  ///
  /// In zh, this message translates to:
  /// **'浅麦'**
  String get aiHubPersonaAvatarColorLightWheat;

  /// No description provided for @aiHubPersonaAvatarColorLightSage.
  ///
  /// In zh, this message translates to:
  /// **'浅鼠尾草'**
  String get aiHubPersonaAvatarColorLightSage;

  /// No description provided for @aiHubPersonaAvatarColorWarmPotteryPink.
  ///
  /// In zh, this message translates to:
  /// **'暖陶粉'**
  String get aiHubPersonaAvatarColorWarmPotteryPink;

  /// No description provided for @aiHubPersonaAvatarColorGrayPurple.
  ///
  /// In zh, this message translates to:
  /// **'灰紫'**
  String get aiHubPersonaAvatarColorGrayPurple;

  /// No description provided for @aiHubPersonaAvatarColorDeepMistBlue.
  ///
  /// In zh, this message translates to:
  /// **'深雾蓝'**
  String get aiHubPersonaAvatarColorDeepMistBlue;

  /// No description provided for @aiHubPersonaAvatarColorDeepRoseGray.
  ///
  /// In zh, this message translates to:
  /// **'深玫瑰灰'**
  String get aiHubPersonaAvatarColorDeepRoseGray;

  /// No description provided for @aiHubPersonaAvatarColorOriginalMutedCoral.
  ///
  /// In zh, this message translates to:
  /// **'原底色 · 灰调珊瑚'**
  String get aiHubPersonaAvatarColorOriginalMutedCoral;

  /// No description provided for @aiHubPersonaAvatarColorLightPotteryPink.
  ///
  /// In zh, this message translates to:
  /// **'浅陶粉'**
  String get aiHubPersonaAvatarColorLightPotteryPink;

  /// No description provided for @aiHubPersonaAvatarColorLotusRootPurple.
  ///
  /// In zh, this message translates to:
  /// **'藕荷'**
  String get aiHubPersonaAvatarColorLotusRootPurple;

  /// No description provided for @aiHubPersonaAvatarColorOriginalLakeBlue.
  ///
  /// In zh, this message translates to:
  /// **'原底色 · 湖蓝'**
  String get aiHubPersonaAvatarColorOriginalLakeBlue;

  /// No description provided for @aiHubPersonaAvatarColorShallowWaterGreen.
  ///
  /// In zh, this message translates to:
  /// **'浅水绿'**
  String get aiHubPersonaAvatarColorShallowWaterGreen;

  /// No description provided for @aiHubPersonaAvatarColorLightPottery.
  ///
  /// In zh, this message translates to:
  /// **'浅陶'**
  String get aiHubPersonaAvatarColorLightPottery;

  /// No description provided for @aiHubPersonaAvatarColorMediumLakeBlue.
  ///
  /// In zh, this message translates to:
  /// **'中湖蓝'**
  String get aiHubPersonaAvatarColorMediumLakeBlue;

  /// No description provided for @aiHubPersonaAvatarColorDeepWaterCyan.
  ///
  /// In zh, this message translates to:
  /// **'深水青'**
  String get aiHubPersonaAvatarColorDeepWaterCyan;

  /// No description provided for @aiHubPersonaAvatarColorInkGreen.
  ///
  /// In zh, this message translates to:
  /// **'墨绿'**
  String get aiHubPersonaAvatarColorInkGreen;

  /// No description provided for @aiHubPersonaAvatarColorDeepTealGray.
  ///
  /// In zh, this message translates to:
  /// **'深青灰'**
  String get aiHubPersonaAvatarColorDeepTealGray;

  /// No description provided for @aiHubPersonaAvatarColorMistyBlue.
  ///
  /// In zh, this message translates to:
  /// **'雾蓝'**
  String get aiHubPersonaAvatarColorMistyBlue;

  /// No description provided for @aiHubPersonaAvatarColorWaterCyanGray.
  ///
  /// In zh, this message translates to:
  /// **'水青灰'**
  String get aiHubPersonaAvatarColorWaterCyanGray;

  /// No description provided for @aiHubPersonaAvatarColorMistyPurple.
  ///
  /// In zh, this message translates to:
  /// **'雾紫'**
  String get aiHubPersonaAvatarColorMistyPurple;

  /// No description provided for @aiHubPersonaAvatarColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'底色'**
  String get aiHubPersonaAvatarColorLabel;

  /// No description provided for @aiHubPersonaAvatarColorSwatch.
  ///
  /// In zh, this message translates to:
  /// **'底色 {name}'**
  String aiHubPersonaAvatarColorSwatch(String name);

  /// No description provided for @aiHubPersonaAvatarPhoto.
  ///
  /// In zh, this message translates to:
  /// **'自定义照片'**
  String get aiHubPersonaAvatarPhoto;

  /// No description provided for @aiHubPersonaAvatarEntry.
  ///
  /// In zh, this message translates to:
  /// **'上传或粘贴'**
  String get aiHubPersonaAvatarEntry;

  /// No description provided for @aiHubPersonaAvatarUploadPhoto.
  ///
  /// In zh, this message translates to:
  /// **'上传照片'**
  String get aiHubPersonaAvatarUploadPhoto;

  /// No description provided for @aiHubPersonaAvatarPastePhoto.
  ///
  /// In zh, this message translates to:
  /// **'粘贴照片'**
  String get aiHubPersonaAvatarPastePhoto;

  /// No description provided for @aiHubPersonaAvatarPasteEmpty.
  ///
  /// In zh, this message translates to:
  /// **'剪贴板里没有可用的照片'**
  String get aiHubPersonaAvatarPasteEmpty;

  /// No description provided for @aiHubPersonaAvatarPrevRole.
  ///
  /// In zh, this message translates to:
  /// **'上一个角色'**
  String get aiHubPersonaAvatarPrevRole;

  /// No description provided for @aiHubPersonaAvatarNextRole.
  ///
  /// In zh, this message translates to:
  /// **'下一个角色'**
  String get aiHubPersonaAvatarNextRole;

  /// No description provided for @aiHubPersonaAvatarError.
  ///
  /// In zh, this message translates to:
  /// **'无法使用所选图片，请换一张试试。'**
  String get aiHubPersonaAvatarError;

  /// No description provided for @aiHubPersonaUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知助手'**
  String get aiHubPersonaUnknown;

  /// No description provided for @aiHubMemoryCore.
  ///
  /// In zh, this message translates to:
  /// **'常驻'**
  String get aiHubMemoryCore;

  /// No description provided for @aiHubMemoryEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用记忆'**
  String get aiHubMemoryEnabled;

  /// No description provided for @aiHubMemoryDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get aiHubMemoryDisabled;

  /// No description provided for @aiHubMemoryPin.
  ///
  /// In zh, this message translates to:
  /// **'设为常驻'**
  String get aiHubMemoryPin;

  /// No description provided for @aiHubMemoryUnpin.
  ///
  /// In zh, this message translates to:
  /// **'取消常驻'**
  String get aiHubMemoryUnpin;

  /// No description provided for @aiHubMemoryResetCore.
  ///
  /// In zh, this message translates to:
  /// **'恢复自动判断'**
  String get aiHubMemoryResetCore;

  /// No description provided for @aiHubMemoryShareTitle.
  ///
  /// In zh, this message translates to:
  /// **'共享给其他助手'**
  String get aiHubMemoryShareTitle;

  /// No description provided for @aiHubMemoryShareCount.
  ///
  /// In zh, this message translates to:
  /// **'已共享给 {count} 位助手'**
  String aiHubMemoryShareCount(int count);

  /// No description provided for @aiHubMemoryShareEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无其他可共享的助手'**
  String get aiHubMemoryShareEmpty;

  /// No description provided for @aiHubBackupTitle.
  ///
  /// In zh, this message translates to:
  /// **'助手与记忆备份'**
  String get aiHubBackupTitle;

  /// No description provided for @aiHubBackupEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用自动备份'**
  String get aiHubBackupEnabled;

  /// No description provided for @aiHubBackupScope.
  ///
  /// In zh, this message translates to:
  /// **'备份助手资料、SOUL 和记忆。聊天记录不纳入备份。'**
  String get aiHubBackupScope;

  /// No description provided for @aiHubBackupInterval.
  ///
  /// In zh, this message translates to:
  /// **'备份间隔（天）'**
  String get aiHubBackupInterval;

  /// No description provided for @aiHubBackupIntervalHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入大于 0 的整数'**
  String get aiHubBackupIntervalHint;

  /// No description provided for @aiHubBackupLoadError.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取备份'**
  String get aiHubBackupLoadError;

  /// No description provided for @aiHubBackupSettingsSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存备份设置'**
  String get aiHubBackupSettingsSaved;

  /// No description provided for @aiHubBackupList.
  ///
  /// In zh, this message translates to:
  /// **'可用备份'**
  String get aiHubBackupList;

  /// No description provided for @aiHubBackupEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无备份'**
  String get aiHubBackupEmpty;

  /// No description provided for @aiHubBackupSummary.
  ///
  /// In zh, this message translates to:
  /// **'{personas} 位助手 · {memories} 条记忆'**
  String aiHubBackupSummary(int personas, int memories);

  /// No description provided for @aiHubBackupRestoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复备份'**
  String get aiHubBackupRestoreTitle;

  /// No description provided for @aiHubBackupRestoreEntire.
  ///
  /// In zh, this message translates to:
  /// **'恢复整份备份'**
  String get aiHubBackupRestoreEntire;

  /// No description provided for @aiHubBackupConfirmEntire.
  ///
  /// In zh, this message translates to:
  /// **'将助手和记忆恢复到备份时的状态。备份后新增的助手和记忆将从当前列表移除，聊天记录仍会保留。'**
  String get aiHubBackupConfirmEntire;

  /// No description provided for @aiHubBackupConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将恢复选中的 {personas} 位助手和 {memories} 条记忆，并覆盖对应条目的现有内容。'**
  String aiHubBackupConfirm(int personas, int memories);

  /// No description provided for @aiHubBackupRestored.
  ///
  /// In zh, this message translates to:
  /// **'已恢复选中的备份内容'**
  String get aiHubBackupRestored;

  /// No description provided for @aiHubBackupRestorePermissions.
  ///
  /// In zh, this message translates to:
  /// **'恢复时保留现行授权。若要重新授权备份中的助手，请在对应记忆下勾选。'**
  String get aiHubBackupRestorePermissions;

  /// No description provided for @aiHubBackupSelectAll.
  ///
  /// In zh, this message translates to:
  /// **'选中整份备份'**
  String get aiHubBackupSelectAll;

  /// No description provided for @aiHubBackupMemoryOwner.
  ///
  /// In zh, this message translates to:
  /// **'归属「{name}」'**
  String aiHubBackupMemoryOwner(String name);

  /// No description provided for @aiHubBackupMemoryMissingOwner.
  ///
  /// In zh, this message translates to:
  /// **'请先选中此记忆所属的助手'**
  String get aiHubBackupMemoryMissingOwner;

  /// No description provided for @aiHubBackupOldShare.
  ///
  /// In zh, this message translates to:
  /// **'授权「{name}」查看此记忆'**
  String aiHubBackupOldShare(String name);

  /// No description provided for @aiHubBackupCurrentShare.
  ///
  /// In zh, this message translates to:
  /// **'当前已授权，恢复时保留'**
  String get aiHubBackupCurrentShare;

  /// No description provided for @aiHubBackupOldShareHint.
  ///
  /// In zh, this message translates to:
  /// **'来自备份的旧授权'**
  String get aiHubBackupOldShareHint;

  /// No description provided for @aiHubBackupMissingRecipient.
  ///
  /// In zh, this message translates to:
  /// **'此助手不存在或未选中恢复'**
  String get aiHubBackupMissingRecipient;

  /// No description provided for @aiButlerNextCourseTitle.
  ///
  /// In zh, this message translates to:
  /// **'下一节课'**
  String get aiButlerNextCourseTitle;

  /// No description provided for @aiButlerTodayCoursesTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日课表'**
  String get aiButlerTodayCoursesTitle;

  /// No description provided for @aiButlerTimetableSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{date} · 第 {week} 周'**
  String aiButlerTimetableSubtitle(String date, int week);

  /// No description provided for @aiButlerNextBadge.
  ///
  /// In zh, this message translates to:
  /// **'下一节'**
  String get aiButlerNextBadge;

  /// No description provided for @aiButlerNoCourses.
  ///
  /// In zh, this message translates to:
  /// **'这一天没有课程安排'**
  String get aiButlerNoCourses;

  /// No description provided for @aiButlerNoNextCourse.
  ///
  /// In zh, this message translates to:
  /// **'接下来没有已排的课程'**
  String get aiButlerNoNextCourse;

  /// No description provided for @aiButlerCachedPill.
  ///
  /// In zh, this message translates to:
  /// **'缓存'**
  String get aiButlerCachedPill;

  /// No description provided for @aiButlerPeriods.
  ///
  /// In zh, this message translates to:
  /// **'第 {periods} 节'**
  String aiButlerPeriods(String periods);

  /// No description provided for @aiButlerCourseSemantics.
  ///
  /// In zh, this message translates to:
  /// **'{name}，{time}，{location}，查看课程详情'**
  String aiButlerCourseSemantics(String name, String time, String location);

  /// No description provided for @aiButlerHomeworkTitle.
  ///
  /// In zh, this message translates to:
  /// **'作业截止'**
  String get aiButlerHomeworkTitle;

  /// No description provided for @aiButlerHomeworkSummary.
  ///
  /// In zh, this message translates to:
  /// **'共 {total} 项'**
  String aiButlerHomeworkSummary(int total);

  /// No description provided for @aiButlerHomeworkSoonSummary.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项 48 小时内截止'**
  String aiButlerHomeworkSoonSummary(int count);

  /// No description provided for @aiButlerHomeworkDueSoon.
  ///
  /// In zh, this message translates to:
  /// **'48 小时内'**
  String get aiButlerHomeworkDueSoon;

  /// No description provided for @aiButlerHomeworkExpired.
  ///
  /// In zh, this message translates to:
  /// **'已截止'**
  String get aiButlerHomeworkExpired;

  /// No description provided for @aiButlerHomeworkSubmitted.
  ///
  /// In zh, this message translates to:
  /// **'已提交'**
  String get aiButlerHomeworkSubmitted;

  /// No description provided for @aiButlerHomeworkNoDeadline.
  ///
  /// In zh, this message translates to:
  /// **'截止时间未知'**
  String get aiButlerHomeworkNoDeadline;

  /// No description provided for @aiButlerHomeworkSubmit.
  ///
  /// In zh, this message translates to:
  /// **'去提交'**
  String get aiButlerHomeworkSubmit;

  /// No description provided for @aiButlerHomeworkEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有待完成的作业'**
  String get aiButlerHomeworkEmpty;

  /// No description provided for @aiButlerHomeworkUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'未找到这项作业的平台会话，已为你打开作业页'**
  String get aiButlerHomeworkUnavailable;

  /// No description provided for @aiButlerTruncated.
  ///
  /// In zh, this message translates to:
  /// **'仅显示前 {count} 项'**
  String aiButlerTruncated(int count);

  /// No description provided for @aiButlerGradesTitle.
  ///
  /// In zh, this message translates to:
  /// **'成绩与绩点'**
  String get aiButlerGradesTitle;

  /// No description provided for @aiButlerAllSemesters.
  ///
  /// In zh, this message translates to:
  /// **'全部学期'**
  String get aiButlerAllSemesters;

  /// No description provided for @aiButlerSemesterPicker.
  ///
  /// In zh, this message translates to:
  /// **'切换学期'**
  String get aiButlerSemesterPicker;

  /// No description provided for @aiButlerGpaLabel.
  ///
  /// In zh, this message translates to:
  /// **'平均绩点'**
  String get aiButlerGpaLabel;

  /// No description provided for @aiButlerGpaTrend.
  ///
  /// In zh, this message translates to:
  /// **'绩点趋势'**
  String get aiButlerGpaTrend;

  /// No description provided for @aiButlerGradeCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程'**
  String aiButlerGradeCount(int count);

  /// No description provided for @aiButlerShowAllGrades.
  ///
  /// In zh, this message translates to:
  /// **'展开全部 {count} 门'**
  String aiButlerShowAllGrades(int count);

  /// No description provided for @aiButlerToolsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前模型未启用工具调用，AI 助手会直接文字回答，课表、作业和成绩卡片暂不可用'**
  String get aiButlerToolsUnavailable;

  /// No description provided for @aiFileTooMany.
  ///
  /// In zh, this message translates to:
  /// **'每条消息最多添加 5 个文件'**
  String get aiFileTooMany;

  /// No description provided for @aiFileTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'单个文件不能超过 20 MB'**
  String get aiFileTooLarge;

  /// No description provided for @aiFileLegacy.
  ///
  /// In zh, this message translates to:
  /// **'请另存为新格式（DOCX、XLSX 或 PPTX）'**
  String get aiFileLegacy;

  /// No description provided for @aiFileUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'暂不支持这种文件格式'**
  String get aiFileUnsupported;

  /// No description provided for @aiFileEmpty.
  ///
  /// In zh, this message translates to:
  /// **'文件没有可读取的文字'**
  String get aiFileEmpty;

  /// No description provided for @aiFileScanRequiresVision.
  ///
  /// In zh, this message translates to:
  /// **'这个 PDF 没有可提取的文字，请切换到支持识图的模型'**
  String get aiFileScanRequiresVision;

  /// No description provided for @aiFileReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取文件'**
  String get aiFileReadFailed;

  /// No description provided for @aiFileError.
  ///
  /// In zh, this message translates to:
  /// **'{name}：{reason}'**
  String aiFileError(String name, String reason);

  /// No description provided for @aiFileSheets.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个工作表'**
  String aiFileSheets(int count);

  /// No description provided for @aiFilePages.
  ///
  /// In zh, this message translates to:
  /// **'{count} 页'**
  String aiFilePages(int count);

  /// No description provided for @aiFileTruncated.
  ///
  /// In zh, this message translates to:
  /// **'已截去 {count} 个字符'**
  String aiFileTruncated(int count);

  /// No description provided for @aiFileRendered.
  ///
  /// In zh, this message translates to:
  /// **'发送前 {count} 页图片'**
  String aiFileRendered(int count);

  /// No description provided for @aiFileRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除文件'**
  String get aiFileRemove;

  /// No description provided for @scheduleAiImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'AI 导入日程'**
  String get scheduleAiImportTitle;

  /// No description provided for @scheduleAiImportHint.
  ///
  /// In zh, this message translates to:
  /// **'说出要安排的事项，也可以输入或粘贴文字。'**
  String get scheduleAiImportHint;

  /// No description provided for @scheduleAiImportUseExample.
  ///
  /// In zh, this message translates to:
  /// **'点按填入例句'**
  String get scheduleAiImportUseExample;

  /// No description provided for @scheduleAiImportExample.
  ///
  /// In zh, this message translates to:
  /// **'明天下午三点交实验报告，周五复习高数。'**
  String get scheduleAiImportExample;

  /// No description provided for @scheduleAiImportSettings.
  ///
  /// In zh, this message translates to:
  /// **'去 AI 设置'**
  String get scheduleAiImportSettings;

  /// No description provided for @scheduleAiImportSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'日程没保存上，再试一次。'**
  String get scheduleAiImportSaveFailed;

  /// No description provided for @scheduleAiImportNoDate.
  ///
  /// In zh, this message translates to:
  /// **'缺少日期'**
  String get scheduleAiImportNoDate;

  /// No description provided for @scheduleAiImportNoTime.
  ///
  /// In zh, this message translates to:
  /// **'缺少时间'**
  String get scheduleAiImportNoTime;

  /// No description provided for @scheduleAiImportConflict.
  ///
  /// In zh, this message translates to:
  /// **'与其他日程时间冲突'**
  String get scheduleAiImportConflict;

  /// No description provided for @scheduleAiImportSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择{title}'**
  String scheduleAiImportSelect(String title);

  /// No description provided for @settingsEntryAi.
  ///
  /// In zh, this message translates to:
  /// **'AI'**
  String get settingsEntryAi;

  /// No description provided for @aiSettingsIntroTitle.
  ///
  /// In zh, this message translates to:
  /// **'连接模型服务'**
  String get aiSettingsIntroTitle;

  /// No description provided for @aiSettingsIntroBody.
  ///
  /// In zh, this message translates to:
  /// **'先选服务商、填密钥、挑个模型，再试试它能不能用。'**
  String get aiSettingsIntroBody;

  /// No description provided for @aiSettingsAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加 AI 供应商'**
  String get aiSettingsAdd;

  /// No description provided for @aiSettingsShare.
  ///
  /// In zh, this message translates to:
  /// **'共用模型'**
  String get aiSettingsShare;

  /// No description provided for @aiSettingsShareHint.
  ///
  /// In zh, this message translates to:
  /// **'日程助手使用 AI 助手当前选择的模型。'**
  String get aiSettingsShareHint;

  /// No description provided for @aiSettingsButler.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手'**
  String get aiSettingsButler;

  /// No description provided for @aiSettingsSchedule.
  ///
  /// In zh, this message translates to:
  /// **'日程助手'**
  String get aiSettingsSchedule;

  /// No description provided for @aiSettingsChooseModel.
  ///
  /// In zh, this message translates to:
  /// **'请选择模型'**
  String get aiSettingsChooseModel;

  /// No description provided for @aiSettingsProviderList.
  ///
  /// In zh, this message translates to:
  /// **'服务商'**
  String get aiSettingsProviderList;

  /// No description provided for @aiSettingsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载 AI 配置失败'**
  String get aiSettingsLoadFailed;

  /// No description provided for @aiSettingsRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get aiSettingsRetry;

  /// No description provided for @aiSettingsNoModels.
  ///
  /// In zh, this message translates to:
  /// **'先去 AI 设置里，把服务商和模型加上。'**
  String get aiSettingsNoModels;

  /// No description provided for @aiSettingsScheduleShared.
  ///
  /// In zh, this message translates to:
  /// **'当前共用 AI 助手的模型。关闭「共用模型」后可单独选择。'**
  String get aiSettingsScheduleShared;

  /// No description provided for @aiHarnessRequireApprovalHint.
  ///
  /// In zh, this message translates to:
  /// **'每项受控操作执行前都请你确认。'**
  String get aiHarnessRequireApprovalHint;

  /// No description provided for @aiHarnessAutoReviewHint.
  ///
  /// In zh, this message translates to:
  /// **'自动审查受控操作，遇到高风险操作或无法判断时请你确认。'**
  String get aiHarnessAutoReviewHint;

  /// No description provided for @aiHarnessFullAccessHint.
  ///
  /// In zh, this message translates to:
  /// **'直接执行受控操作，包括删除日程和修改课程提醒。'**
  String get aiHarnessFullAccessHint;

  /// No description provided for @aiHarnessFullAccessWarning.
  ///
  /// In zh, this message translates to:
  /// **'开启后，AI 可直接创建、修改或删除日程，也可直接修改应用设置与课程提醒。请确认是否开启。'**
  String get aiHarnessFullAccessWarning;

  /// No description provided for @aiHarnessFullAccessConfirm.
  ///
  /// In zh, this message translates to:
  /// **'仍要开启'**
  String get aiHarnessFullAccessConfirm;

  /// No description provided for @aiSettingsGetKey.
  ///
  /// In zh, this message translates to:
  /// **'去哪里申请 API Key'**
  String get aiSettingsGetKey;

  /// No description provided for @aiSettingsOpenKeyFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开服务商网站'**
  String get aiSettingsOpenKeyFailed;

  /// No description provided for @aiSettingsPresetTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择服务商'**
  String get aiSettingsPresetTitle;

  /// No description provided for @aiSettingsKeyStep.
  ///
  /// In zh, this message translates to:
  /// **'填写 API Key'**
  String get aiSettingsKeyStep;

  /// No description provided for @aiSettingsModelStep.
  ///
  /// In zh, this message translates to:
  /// **'选择模型并测试连通'**
  String get aiSettingsModelStep;

  /// No description provided for @aiSettingsTestRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先测试所选模型的连通性'**
  String get aiSettingsTestRequired;

  /// No description provided for @aiSettingsPresetCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义供应商'**
  String get aiSettingsPresetCustom;

  /// No description provided for @aiSettingsPresetCustomHint.
  ///
  /// In zh, this message translates to:
  /// **'自定义名称、Base URL 与协议类型'**
  String get aiSettingsPresetCustomHint;

  /// No description provided for @aiSettingsPresetMiMo.
  ///
  /// In zh, this message translates to:
  /// **'小米 MiMo 大模型开放平台'**
  String get aiSettingsPresetMiMo;

  /// No description provided for @aiSettingsPresetDeepSeek.
  ///
  /// In zh, this message translates to:
  /// **'DeepSeek 开放平台'**
  String get aiSettingsPresetDeepSeek;

  /// No description provided for @aiSettingsPresetKimi.
  ///
  /// In zh, this message translates to:
  /// **'月之暗面 Kimi 开放平台'**
  String get aiSettingsPresetKimi;

  /// No description provided for @aiSettingsPresetVolc.
  ///
  /// In zh, this message translates to:
  /// **'火山方舟（支持 Chat Completions 与 Responses）'**
  String get aiSettingsPresetVolc;

  /// No description provided for @aiSettingsPresetGlm.
  ///
  /// In zh, this message translates to:
  /// **'智谱开放平台 BigModel'**
  String get aiSettingsPresetGlm;

  /// No description provided for @aiSettingsPresetVolcName.
  ///
  /// In zh, this message translates to:
  /// **'火山引擎'**
  String get aiSettingsPresetVolcName;

  /// No description provided for @aiSettingsPresetGlmName.
  ///
  /// In zh, this message translates to:
  /// **'智谱 GLM'**
  String get aiSettingsPresetGlmName;

  /// No description provided for @aiSettingsPresetTeleAiName.
  ///
  /// In zh, this message translates to:
  /// **'电信星辰'**
  String get aiSettingsPresetTeleAiName;

  /// No description provided for @aiSettingsPresetTeleAi.
  ///
  /// In zh, this message translates to:
  /// **'天翼 AI 开放平台 · 星辰 MaaS'**
  String get aiSettingsPresetTeleAi;

  /// No description provided for @aiSettingsSwitched.
  ///
  /// In zh, this message translates to:
  /// **'已切换模型：{value1}'**
  String aiSettingsSwitched(String value1);

  /// No description provided for @aiSettingsMissingKey.
  ///
  /// In zh, this message translates to:
  /// **'该供应商尚未保存 API Key，请先编辑供应商凭据'**
  String get aiSettingsMissingKey;

  /// No description provided for @aiSettingsTestOk.
  ///
  /// In zh, this message translates to:
  /// **'{value1} 测试通过 · {value2} ms'**
  String aiSettingsTestOk(String value1, int value2);

  /// No description provided for @aiSettingsTestFailed.
  ///
  /// In zh, this message translates to:
  /// **'{value1} 测试失败：{value2}'**
  String aiSettingsTestFailed(String value1, String value2);

  /// No description provided for @aiSettingsRemovedModel.
  ///
  /// In zh, this message translates to:
  /// **'已删除模型：{value1}'**
  String aiSettingsRemovedModel(String value1);

  /// No description provided for @aiSettingsAddedModel.
  ///
  /// In zh, this message translates to:
  /// **'已添加模型：{value1}'**
  String aiSettingsAddedModel(String value1);

  /// No description provided for @aiSettingsUpdatedModel.
  ///
  /// In zh, this message translates to:
  /// **'已更新模型参数：{value1}'**
  String aiSettingsUpdatedModel(String value1);

  /// No description provided for @aiSettingsDeleteProvider.
  ///
  /// In zh, this message translates to:
  /// **'删除供应商'**
  String get aiSettingsDeleteProvider;

  /// No description provided for @aiSettingsDeleteProviderFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除 AI 供应商失败'**
  String get aiSettingsDeleteProviderFailed;

  /// No description provided for @aiSettingsCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get aiSettingsCancel;

  /// No description provided for @aiSettingsDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get aiSettingsDelete;

  /// No description provided for @aiSettingsConfirmDeleteProvider.
  ///
  /// In zh, this message translates to:
  /// **'确认删除「{value1}」及其在本机保存的 API Key 与模型列表吗？'**
  String aiSettingsConfirmDeleteProvider(String value1);

  /// No description provided for @aiSettingsRemovedProvider.
  ///
  /// In zh, this message translates to:
  /// **'已删除供应商：{value1}'**
  String aiSettingsRemovedProvider(String value1);

  /// No description provided for @aiSettingsProviderInfo.
  ///
  /// In zh, this message translates to:
  /// **'{value1} · {value2} 个模型'**
  String aiSettingsProviderInfo(String value1, int value2);

  /// No description provided for @aiSettingsAddCustomModel.
  ///
  /// In zh, this message translates to:
  /// **'自定义添加模型'**
  String get aiSettingsAddCustomModel;

  /// No description provided for @aiSettingsEditProvider.
  ///
  /// In zh, this message translates to:
  /// **'配置供应商'**
  String get aiSettingsEditProvider;

  /// No description provided for @aiSettingsEmptyProvider.
  ///
  /// In zh, this message translates to:
  /// **'该供应商暂无启用模型'**
  String get aiSettingsEmptyProvider;

  /// No description provided for @aiSettingsAddModel.
  ///
  /// In zh, this message translates to:
  /// **'添加模型'**
  String get aiSettingsAddModel;

  /// No description provided for @aiSettingsKeyStorage.
  ///
  /// In zh, this message translates to:
  /// **'密钥会加密存在这台手机上，AI 助手和日程助手可以共用。'**
  String get aiSettingsKeyStorage;

  /// No description provided for @aiSettingsCurrentModel.
  ///
  /// In zh, this message translates to:
  /// **'当前使用模型'**
  String get aiSettingsCurrentModel;

  /// No description provided for @aiSettingsSpeed.
  ///
  /// In zh, this message translates to:
  /// **'测速'**
  String get aiSettingsSpeed;

  /// No description provided for @aiSettingsTestSpeed.
  ///
  /// In zh, this message translates to:
  /// **'测速测试'**
  String get aiSettingsTestSpeed;

  /// No description provided for @aiSettingsEditParameters.
  ///
  /// In zh, this message translates to:
  /// **'编辑参数'**
  String get aiSettingsEditParameters;

  /// No description provided for @aiSettingsVision.
  ///
  /// In zh, this message translates to:
  /// **'识图'**
  String get aiSettingsVision;

  /// No description provided for @aiSettingsReasoning.
  ///
  /// In zh, this message translates to:
  /// **'思考: {value1}'**
  String aiSettingsReasoning(String value1);

  /// No description provided for @aiSettingsContextSize.
  ///
  /// In zh, this message translates to:
  /// **'输入 {value1} · 输出 {value2}'**
  String aiSettingsContextSize(String value1, String value2);

  /// No description provided for @aiSettingsFailedBadge.
  ///
  /// In zh, this message translates to:
  /// **'✗ 测试失败'**
  String get aiSettingsFailedBadge;

  /// No description provided for @aiSettingsNeedProviderName.
  ///
  /// In zh, this message translates to:
  /// **'请填写供应商名称'**
  String get aiSettingsNeedProviderName;

  /// No description provided for @aiSettingsNeedProviderId.
  ///
  /// In zh, this message translates to:
  /// **'服务商 ID 还没填'**
  String get aiSettingsNeedProviderId;

  /// No description provided for @aiSettingsDuplicateProviderId.
  ///
  /// In zh, this message translates to:
  /// **'该服务商 ID 已存在，请更换 ID 或编辑现有配置'**
  String get aiSettingsDuplicateProviderId;

  /// No description provided for @aiSettingsProviderChanged.
  ///
  /// In zh, this message translates to:
  /// **'该服务商配置已变更，请重新打开编辑'**
  String get aiSettingsProviderChanged;

  /// No description provided for @aiSettingsNeedKey.
  ///
  /// In zh, this message translates to:
  /// **'请填写 API Key'**
  String get aiSettingsNeedKey;

  /// No description provided for @aiSettingsEmptyFetch.
  ///
  /// In zh, this message translates to:
  /// **'接口未返回模型列表，可手动自定义添加模型或使用推荐模型'**
  String get aiSettingsEmptyFetch;

  /// No description provided for @aiSettingsNetworkFailure.
  ///
  /// In zh, this message translates to:
  /// **'获取模型列表失败：网络连接异常'**
  String get aiSettingsNetworkFailure;

  /// No description provided for @aiSettingsFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'模型列表没拿到。先检查地址和 API Key。'**
  String get aiSettingsFetchFailed;

  /// No description provided for @aiSettingsNeedModels.
  ///
  /// In zh, this message translates to:
  /// **'请至少勾选或自定义添加一个模型'**
  String get aiSettingsNeedModels;

  /// No description provided for @aiSettingsProviderSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存 {value1}（{value2} 个模型）'**
  String aiSettingsProviderSaved(String value1, int value2);

  /// No description provided for @aiSettingsSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存 AI 供应商配置失败'**
  String get aiSettingsSaveFailed;

  /// No description provided for @aiSettingsKeyBadge.
  ///
  /// In zh, this message translates to:
  /// **'步骤 1 / 2 · 填入接口协议、地址与 API Key'**
  String get aiSettingsKeyBadge;

  /// No description provided for @aiSettingsProtocolHint.
  ///
  /// In zh, this message translates to:
  /// **'默认使用 OpenAI Chat Completions 协议（兼容绝大多数服务商）；如服务商支持 OpenAI Responses 接口（支持原生推理与工具链），可按需切换。'**
  String get aiSettingsProtocolHint;

  /// No description provided for @aiSettingsProviderName.
  ///
  /// In zh, this message translates to:
  /// **'供应商名称'**
  String get aiSettingsProviderName;

  /// No description provided for @aiSettingsProviderNameExample.
  ///
  /// In zh, this message translates to:
  /// **'例如：DeepSeek'**
  String get aiSettingsProviderNameExample;

  /// No description provided for @aiSettingsProviderIdExample.
  ///
  /// In zh, this message translates to:
  /// **'例如：deepseek'**
  String get aiSettingsProviderIdExample;

  /// No description provided for @aiSettingsBaseUrl.
  ///
  /// In zh, this message translates to:
  /// **'服务器地址'**
  String get aiSettingsBaseUrl;

  /// No description provided for @aiSettingsExistingKey.
  ///
  /// In zh, this message translates to:
  /// **'API Key（留空保留已保存密钥）'**
  String get aiSettingsExistingKey;

  /// No description provided for @aiSettingsExistingKeyHint.
  ///
  /// In zh, this message translates to:
  /// **'已保存，输入新值可覆盖'**
  String get aiSettingsExistingKeyHint;

  /// No description provided for @aiSettingsShowKey.
  ///
  /// In zh, this message translates to:
  /// **'显示密钥'**
  String get aiSettingsShowKey;

  /// No description provided for @aiSettingsHideKey.
  ///
  /// In zh, this message translates to:
  /// **'隐藏密钥'**
  String get aiSettingsHideKey;

  /// No description provided for @aiSettingsNext.
  ///
  /// In zh, this message translates to:
  /// **'下一步'**
  String get aiSettingsNext;

  /// No description provided for @aiSettingsModelBadge.
  ///
  /// In zh, this message translates to:
  /// **'步骤 2 / 2 · 自动获取并配置模型（{value1}）'**
  String aiSettingsModelBadge(String value1);

  /// No description provided for @aiSettingsFetching.
  ///
  /// In zh, this message translates to:
  /// **'正在从接口获取模型列表…'**
  String get aiSettingsFetching;

  /// No description provided for @aiSettingsRefetch.
  ///
  /// In zh, this message translates to:
  /// **'重新获取'**
  String get aiSettingsRefetch;

  /// No description provided for @aiSettingsAddManually.
  ///
  /// In zh, this message translates to:
  /// **'手动自定义添加模型'**
  String get aiSettingsAddManually;

  /// No description provided for @aiSettingsSearchModel.
  ///
  /// In zh, this message translates to:
  /// **'搜索模型 ID 或称呼'**
  String get aiSettingsSearchModel;

  /// No description provided for @aiSettingsCustomModel.
  ///
  /// In zh, this message translates to:
  /// **'+ 自定义模型'**
  String get aiSettingsCustomModel;

  /// No description provided for @aiSettingsSelectedCount.
  ///
  /// In zh, this message translates to:
  /// **'已选择 {value1} / {value2} 个模型'**
  String aiSettingsSelectedCount(int value1, int value2);

  /// No description provided for @aiSettingsRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新列表'**
  String get aiSettingsRefresh;

  /// No description provided for @aiSettingsEmptyModels.
  ///
  /// In zh, this message translates to:
  /// **'暂未获取到模型，请点击下方手动添加'**
  String get aiSettingsEmptyModels;

  /// No description provided for @aiSettingsNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的模型'**
  String get aiSettingsNoMatch;

  /// No description provided for @aiSettingsNeedSelection.
  ///
  /// In zh, this message translates to:
  /// **'请至少选择一个模型'**
  String get aiSettingsNeedSelection;

  /// No description provided for @aiSettingsFinish.
  ///
  /// In zh, this message translates to:
  /// **'完成设置（已选 {value1} 个）'**
  String aiSettingsFinish(int value1);

  /// No description provided for @aiSettingsBackToKey.
  ///
  /// In zh, this message translates to:
  /// **'返回修改 URL / API Key'**
  String get aiSettingsBackToKey;

  /// No description provided for @aiSettingsTestAction.
  ///
  /// In zh, this message translates to:
  /// **'测试/测速'**
  String get aiSettingsTestAction;

  /// No description provided for @aiSettingsTuneParameters.
  ///
  /// In zh, this message translates to:
  /// **'调整参数'**
  String get aiSettingsTuneParameters;

  /// No description provided for @aiSettingsMissingModelId.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID 不能为空'**
  String get aiSettingsMissingModelId;

  /// No description provided for @aiSettingsDuplicateModelId.
  ///
  /// In zh, this message translates to:
  /// **'该供应商已存在此模型 ID'**
  String get aiSettingsDuplicateModelId;

  /// No description provided for @aiSettingsBadInputContext.
  ///
  /// In zh, this message translates to:
  /// **'输入上下文大小必须为正整数'**
  String get aiSettingsBadInputContext;

  /// No description provided for @aiSettingsBadOutputContext.
  ///
  /// In zh, this message translates to:
  /// **'输出上下文大小必须为正整数'**
  String get aiSettingsBadOutputContext;

  /// No description provided for @aiSettingsTuneModel.
  ///
  /// In zh, this message translates to:
  /// **'调整模型参数'**
  String get aiSettingsTuneModel;

  /// No description provided for @aiSettingsCustomModelTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义模型'**
  String get aiSettingsCustomModelTitle;

  /// No description provided for @aiSettingsModelName.
  ///
  /// In zh, this message translates to:
  /// **'模型称呼'**
  String get aiSettingsModelName;

  /// No description provided for @aiSettingsModelNameHint.
  ///
  /// In zh, this message translates to:
  /// **'展示用名称，留空默认使用模型 ID'**
  String get aiSettingsModelNameHint;

  /// No description provided for @aiSettingsModelId.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID'**
  String get aiSettingsModelId;

  /// No description provided for @aiSettingsModelIdHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：deepseek-chat / ep-xxxx'**
  String get aiSettingsModelIdHint;

  /// No description provided for @aiSettingsModelEndpoint.
  ///
  /// In zh, this message translates to:
  /// **'模型端点（可选）'**
  String get aiSettingsModelEndpoint;

  /// No description provided for @aiSettingsEndpointHint.
  ///
  /// In zh, this message translates to:
  /// **'留空默认跟随供应商 Base URL'**
  String get aiSettingsEndpointHint;

  /// No description provided for @aiSettingsInputContext.
  ///
  /// In zh, this message translates to:
  /// **'输入上下文大小（Tokens）'**
  String get aiSettingsInputContext;

  /// No description provided for @aiSettingsOutputContext.
  ///
  /// In zh, this message translates to:
  /// **'输出上下文大小（Tokens）'**
  String get aiSettingsOutputContext;

  /// No description provided for @aiSettingsReasoningEffort.
  ///
  /// In zh, this message translates to:
  /// **'思考强度'**
  String get aiSettingsReasoningEffort;

  /// No description provided for @aiSettingsReasoningNone.
  ///
  /// In zh, this message translates to:
  /// **'不支持'**
  String get aiSettingsReasoningNone;

  /// No description provided for @aiSettingsReasoningLow.
  ///
  /// In zh, this message translates to:
  /// **'低'**
  String get aiSettingsReasoningLow;

  /// No description provided for @aiSettingsReasoningMedium.
  ///
  /// In zh, this message translates to:
  /// **'中'**
  String get aiSettingsReasoningMedium;

  /// No description provided for @aiSettingsReasoningHigh.
  ///
  /// In zh, this message translates to:
  /// **'高'**
  String get aiSettingsReasoningHigh;

  /// No description provided for @aiSettingsVisionTitle.
  ///
  /// In zh, this message translates to:
  /// **'支持识图（Vision）'**
  String get aiSettingsVisionTitle;

  /// No description provided for @aiSettingsVisionHint.
  ///
  /// In zh, this message translates to:
  /// **'开启后可用于后续课表截图、通知海报等图片识别场景'**
  String get aiSettingsVisionHint;

  /// No description provided for @aiSettingsVisionLabel.
  ///
  /// In zh, this message translates to:
  /// **'支持识图'**
  String get aiSettingsVisionLabel;

  /// No description provided for @aiSettingsDisableThinkingTitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭思考'**
  String get aiSettingsDisableThinkingTitle;

  /// No description provided for @aiSettingsDisableThinkingHint.
  ///
  /// In zh, this message translates to:
  /// **'按供应商扩展字段 chat_template_kwargs 发送 enable_thinking=false，以服务端实际行为为准'**
  String get aiSettingsDisableThinkingHint;

  /// No description provided for @aiSettingsDisableThinkingLabel.
  ///
  /// In zh, this message translates to:
  /// **'关闭思考'**
  String get aiSettingsDisableThinkingLabel;

  /// No description provided for @aiSettingsSaveParameters.
  ///
  /// In zh, this message translates to:
  /// **'保存参数'**
  String get aiSettingsSaveParameters;

  /// No description provided for @aiSettingsDeleteModel.
  ///
  /// In zh, this message translates to:
  /// **'删除此模型'**
  String get aiSettingsDeleteModel;

  /// No description provided for @aiScheduleExtractFailed.
  ///
  /// In zh, this message translates to:
  /// **'课表没提取出来，再试一次。'**
  String get aiScheduleExtractFailed;

  /// No description provided for @scheduleSaveFailedWithReload.
  ///
  /// In zh, this message translates to:
  /// **'日程没保存上，已重新加载。'**
  String get scheduleSaveFailedWithReload;

  /// No description provided for @profileLayoutSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'布局切换没保存上，再试一次。'**
  String get profileLayoutSaveFailed;

  /// No description provided for @aiModelOptionSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'这个设置没保存上，再试一次。'**
  String get aiModelOptionSaveFailed;

  /// No description provided for @pluginCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'没复制上，再试一次。'**
  String get pluginCopyFailed;

  /// No description provided for @accountDisableAutologinFailed.
  ///
  /// In zh, this message translates to:
  /// **'教务自动登录还没关掉。再试一次。'**
  String get accountDisableAutologinFailed;

  /// No description provided for @librarySeatNicknameCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'昵称没复制上，再试一次。'**
  String get librarySeatNicknameCopyFailed;

  /// No description provided for @timetableRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'课表没恢复好。再试一次。'**
  String get timetableRestoreFailed;

  /// No description provided for @gradesRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'成绩没恢复好。再试一次。'**
  String get gradesRestoreFailed;

  /// No description provided for @noticeRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'通知没恢复好。再试一次。'**
  String get noticeRestoreFailed;

  /// No description provided for @scheduleRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'日程没恢复好。再试一次。'**
  String get scheduleRestoreFailed;

  /// No description provided for @borrowRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'借用记录没恢复好。再试一次。'**
  String get borrowRestoreFailed;

  /// No description provided for @classroomRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'教室数据没恢复好。再试一次。'**
  String get classroomRestoreFailed;

  /// No description provided for @executionPlanRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'执行计划没恢复好。再试一次。'**
  String get executionPlanRestoreFailed;

  /// No description provided for @libraryDatabaseBuiltinAccountToast.
  ///
  /// In zh, this message translates to:
  /// **'这个数据库已内置学校机构账号，会在应用内打开。'**
  String get libraryDatabaseBuiltinAccountToast;

  /// No description provided for @homeworkQuiz.
  ///
  /// In zh, this message translates to:
  /// **'测验 · {title}'**
  String homeworkQuiz(String title);

  /// No description provided for @homeworkExperiment.
  ///
  /// In zh, this message translates to:
  /// **'实验 · {title}'**
  String homeworkExperiment(String title);

  /// No description provided for @homeworkDiscussion.
  ///
  /// In zh, this message translates to:
  /// **'讨论 · {title}'**
  String homeworkDiscussion(String title);

  /// No description provided for @settingsSyncIntervalManual.
  ///
  /// In zh, this message translates to:
  /// **'仅手动更新'**
  String get settingsSyncIntervalManual;

  /// No description provided for @profileNicknameUpdated.
  ///
  /// In zh, this message translates to:
  /// **'昵称已更新'**
  String get profileNicknameUpdated;

  /// No description provided for @profileNicknameSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'昵称没保存上，再试一次。'**
  String get profileNicknameSaveFailed;

  /// No description provided for @profileAvatarEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑头像'**
  String get profileAvatarEditTitle;

  /// No description provided for @profileAvatarResetAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get profileAvatarResetAction;

  /// No description provided for @profileAvatarPickAction.
  ///
  /// In zh, this message translates to:
  /// **'从相册选择'**
  String get profileAvatarPickAction;

  /// No description provided for @profileAvatarEditBody.
  ///
  /// In zh, this message translates to:
  /// **'选一张本地图片做湖应通头像，也可以恢复默认图标。'**
  String get profileAvatarEditBody;

  /// No description provided for @profileAvatarResetDone.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认头像'**
  String get profileAvatarResetDone;

  /// No description provided for @profileAvatarResetFailed.
  ///
  /// In zh, this message translates to:
  /// **'头像还没恢复默认，再试一次。'**
  String get profileAvatarResetFailed;

  /// No description provided for @profileAvatarPickUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前平台还不能从相册选头像'**
  String get profileAvatarPickUnsupported;

  /// No description provided for @profileAvatarUpdated.
  ///
  /// In zh, this message translates to:
  /// **'头像已更新'**
  String get profileAvatarUpdated;

  /// No description provided for @profileAvatarSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'头像没保存上，再试一次。'**
  String get profileAvatarSaveFailed;

  /// No description provided for @profileNicknameEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'修改昵称'**
  String get profileNicknameEditTitle;

  /// No description provided for @profileNicknameHint.
  ///
  /// In zh, this message translates to:
  /// **'输入昵称'**
  String get profileNicknameHint;

  /// No description provided for @profilePluginAutoReloginOn.
  ///
  /// In zh, this message translates to:
  /// **'会自动重新登录'**
  String get profilePluginAutoReloginOn;

  /// No description provided for @profilePluginAutoReloginOff.
  ///
  /// In zh, this message translates to:
  /// **'不会自动重新登录'**
  String get profilePluginAutoReloginOff;

  /// No description provided for @accountStatusLoggedIn.
  ///
  /// In zh, this message translates to:
  /// **'已登录'**
  String get accountStatusLoggedIn;

  /// No description provided for @profilePluginAccountSectionTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}账号信息'**
  String profilePluginAccountSectionTemplate(String name);

  /// No description provided for @accountStatusLoggedOut.
  ///
  /// In zh, this message translates to:
  /// **'未登录'**
  String get accountStatusLoggedOut;

  /// No description provided for @accountActionGoLogin.
  ///
  /// In zh, this message translates to:
  /// **'去登录'**
  String get accountActionGoLogin;

  /// No description provided for @profileFieldName.
  ///
  /// In zh, this message translates to:
  /// **'姓名'**
  String get profileFieldName;

  /// No description provided for @accountPluginFieldAccount.
  ///
  /// In zh, this message translates to:
  /// **'账号'**
  String get accountPluginFieldAccount;

  /// No description provided for @accountAutoLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动登录'**
  String get accountAutoLoginTitle;

  /// No description provided for @accountEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已开启'**
  String get accountEnabled;

  /// No description provided for @accountDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未开启'**
  String get accountDisabled;

  /// No description provided for @profilePluginSyncedCoursesTitle.
  ///
  /// In zh, this message translates to:
  /// **'已同步课程'**
  String get profilePluginSyncedCoursesTitle;

  /// No description provided for @profilePluginSyncedCoursesCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程'**
  String profilePluginSyncedCoursesCountTemplate(int count);

  /// No description provided for @profileLocalSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'湖应通个人资料'**
  String get profileLocalSectionTitle;

  /// No description provided for @profileAvatarTitle.
  ///
  /// In zh, this message translates to:
  /// **'头像'**
  String get profileAvatarTitle;

  /// No description provided for @profileAvatarCustomSet.
  ///
  /// In zh, this message translates to:
  /// **'用了自定义头像'**
  String get profileAvatarCustomSet;

  /// No description provided for @profileAvatarEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没设置头像'**
  String get profileAvatarEmpty;

  /// No description provided for @profileNicknameTitle.
  ///
  /// In zh, this message translates to:
  /// **'昵称'**
  String get profileNicknameTitle;

  /// No description provided for @profileSchoolLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取教务资料…'**
  String get profileSchoolLoading;

  /// No description provided for @profileFieldSchool.
  ///
  /// In zh, this message translates to:
  /// **'学校'**
  String get profileFieldSchool;

  /// No description provided for @libraryAboutImageZoomHint.
  ///
  /// In zh, this message translates to:
  /// **'资料图可以放大全屏看。'**
  String get libraryAboutImageZoomHint;

  /// No description provided for @librarySeatCopiedOpeningWeChatTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已复制「{nickname}」，正在打开微信'**
  String librarySeatCopiedOpeningWeChatTemplate(String nickname);

  /// No description provided for @librarySeatOpeningWeChat.
  ///
  /// In zh, this message translates to:
  /// **'正在打开微信'**
  String get librarySeatOpeningWeChat;

  /// No description provided for @homeworkWebReload.
  ///
  /// In zh, this message translates to:
  /// **'重新加载'**
  String get homeworkWebReload;

  /// No description provided for @accountSchoolAutoLoginDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭教务自动登录'**
  String get accountSchoolAutoLoginDisabled;

  /// No description provided for @accountSchoolSavePasswordTitle.
  ///
  /// In zh, this message translates to:
  /// **'保存教务密码'**
  String get accountSchoolSavePasswordTitle;

  /// No description provided for @accountSchoolSavePasswordBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'输入学号 {account} 现在的教务密码，保存后用于自动登录。它只会加密保存在这台设备上，不会修改教务系统密码。'**
  String accountSchoolSavePasswordBodyTemplate(String account);

  /// No description provided for @accountSchoolPasswordSaved.
  ///
  /// In zh, this message translates to:
  /// **'教务密码已保存，自动登录已开启'**
  String get accountSchoolPasswordSaved;

  /// No description provided for @accountSchoolLogoutTitle.
  ///
  /// In zh, this message translates to:
  /// **'退出教务账号？'**
  String get accountSchoolLogoutTitle;

  /// No description provided for @accountSchoolLogoutDone.
  ///
  /// In zh, this message translates to:
  /// **'已退出教务账号'**
  String get accountSchoolLogoutDone;

  /// No description provided for @accountPluginSavePasswordTitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'保存{name}密码'**
  String accountPluginSavePasswordTitleTemplate(String name);

  /// No description provided for @accountPluginSavePasswordBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'把{name}账号和密码保存在这台设备上，用于自动登录。密码会加密保存。'**
  String accountPluginSavePasswordBodyTemplate(String name);

  /// No description provided for @accountPluginPasswordSavedAutoTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}密码已更新，自动登录已开启'**
  String accountPluginPasswordSavedAutoTemplate(String name);

  /// No description provided for @accountPluginPasswordSavedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}密码已更新'**
  String accountPluginPasswordSavedTemplate(String name);

  /// No description provided for @accountPluginAutoLoginDisabledTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已关闭{name}自动登录'**
  String accountPluginAutoLoginDisabledTemplate(String name);

  /// No description provided for @accountPluginLogoutTitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'退出{name}账号？'**
  String accountPluginLogoutTitleTemplate(String name);

  /// No description provided for @accountPluginLogoutBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'退出后会清除这台设备上保存的{name}登录状态和密码，不影响其他平台账号。'**
  String accountPluginLogoutBodyTemplate(String name);

  /// No description provided for @accountPluginLogoutDoneTemplate.
  ///
  /// In zh, this message translates to:
  /// **'已退出{name}账号'**
  String accountPluginLogoutDoneTemplate(String name);

  /// No description provided for @accountPluginSectionTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}账号'**
  String accountPluginSectionTemplate(String name);

  /// No description provided for @accountActionRelogin.
  ///
  /// In zh, this message translates to:
  /// **'重新登录'**
  String get accountActionRelogin;

  /// No description provided for @accountPluginAutoReloginDesc.
  ///
  /// In zh, this message translates to:
  /// **'会话过期后会自动登录'**
  String get accountPluginAutoReloginDesc;

  /// No description provided for @accountPluginCredentialsSavedDesc.
  ///
  /// In zh, this message translates to:
  /// **'登录信息已加密保存在这台设备上'**
  String get accountPluginCredentialsSavedDesc;

  /// No description provided for @accountPluginAutoLoginSemanticsTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}自动登录'**
  String accountPluginAutoLoginSemanticsTemplate(String name);

  /// No description provided for @accountChangeSavedPasswordAction.
  ///
  /// In zh, this message translates to:
  /// **'修改已保存的密码'**
  String get accountChangeSavedPasswordAction;

  /// No description provided for @accountSavePasswordAction.
  ///
  /// In zh, this message translates to:
  /// **'保存密码'**
  String get accountSavePasswordAction;

  /// No description provided for @accountPluginLogoutActionTemplate.
  ///
  /// In zh, this message translates to:
  /// **'退出{name}账号'**
  String accountPluginLogoutActionTemplate(String name);

  /// No description provided for @accountManagementTitle.
  ///
  /// In zh, this message translates to:
  /// **'账号管理'**
  String get accountManagementTitle;

  /// No description provided for @accountLocalProfileSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'湖应通用户信息'**
  String get accountLocalProfileSectionTitle;

  /// No description provided for @accountSchoolAutoLoginSemantics.
  ///
  /// In zh, this message translates to:
  /// **'教务自动登录'**
  String get accountSchoolAutoLoginSemantics;

  /// No description provided for @accountSchoolLogoutAction.
  ///
  /// In zh, this message translates to:
  /// **'退出教务账号'**
  String get accountSchoolLogoutAction;

  /// No description provided for @accountSchoolPasswordHint.
  ///
  /// In zh, this message translates to:
  /// **'输入教务密码'**
  String get accountSchoolPasswordHint;

  /// No description provided for @homeworkCredentialSaveFallbackBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'把{name}账号和密码加密保存在这台设备上；会话过期后可以自动重新登录。'**
  String homeworkCredentialSaveFallbackBodyTemplate(String name);

  /// No description provided for @libraryAutofillInlineLabel.
  ///
  /// In zh, this message translates to:
  /// **'自动填充：'**
  String get libraryAutofillInlineLabel;

  /// No description provided for @libraryAutofillInlineBody.
  ///
  /// In zh, this message translates to:
  /// **'保存后，下次打开图书馆会自动填好账密。'**
  String get libraryAutofillInlineBody;

  /// No description provided for @libraryDefaultPasswordInlineLabel.
  ///
  /// In zh, this message translates to:
  /// **'默认密码：'**
  String get libraryDefaultPasswordInlineLabel;

  /// No description provided for @libraryDefaultPasswordInlineBody.
  ///
  /// In zh, this message translates to:
  /// **'没改过时，账号是学号，默认密码是 @Hatu+学号（比如 @Hatu20240001）。'**
  String get libraryDefaultPasswordInlineBody;

  /// No description provided for @classroomQuickPeriodCompactTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{mode} {start}–{end} 节'**
  String classroomQuickPeriodCompactTemplate(String mode, int start, int end);

  /// No description provided for @classroomSeatCompactTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{seats} 座'**
  String classroomSeatCompactTemplate(String seats);

  /// No description provided for @classroomSourceRealtimeShort.
  ///
  /// In zh, this message translates to:
  /// **'实时'**
  String get classroomSourceRealtimeShort;

  /// No description provided for @classroomFilterBadge.
  ///
  /// In zh, this message translates to:
  /// **'筛选'**
  String get classroomFilterBadge;

  /// No description provided for @classroomFilterBadgeActiveTemplate.
  ///
  /// In zh, this message translates to:
  /// **'筛选 · {count}'**
  String classroomFilterBadgeActiveTemplate(int count);

  /// No description provided for @settingsEntryAccount.
  ///
  /// In zh, this message translates to:
  /// **'账号管理'**
  String get settingsEntryAccount;

  /// No description provided for @colorPaletteDefaultThemeColor.
  ///
  /// In zh, this message translates to:
  /// **'默认主题色'**
  String get colorPaletteDefaultThemeColor;

  /// No description provided for @colorPaletteEditAction.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get colorPaletteEditAction;

  /// No description provided for @colorPaletteDeleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get colorPaletteDeleteAction;

  /// No description provided for @colorPaletteAddCustomTooltip.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义颜色'**
  String get colorPaletteAddCustomTooltip;

  /// No description provided for @colorPaletteCustomTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义颜色'**
  String get colorPaletteCustomTitle;

  /// No description provided for @colorPaletteConfirmTooltip.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get colorPaletteConfirmTooltip;

  /// No description provided for @colorPaletteModeGrid.
  ///
  /// In zh, this message translates to:
  /// **'网格'**
  String get colorPaletteModeGrid;

  /// No description provided for @colorPaletteModeSpectrum.
  ///
  /// In zh, this message translates to:
  /// **'光谱'**
  String get colorPaletteModeSpectrum;

  /// No description provided for @colorPaletteModeSliders.
  ///
  /// In zh, this message translates to:
  /// **'滑块'**
  String get colorPaletteModeSliders;

  /// No description provided for @colorPaletteHue.
  ///
  /// In zh, this message translates to:
  /// **'色相'**
  String get colorPaletteHue;

  /// No description provided for @colorPaletteSaturation.
  ///
  /// In zh, this message translates to:
  /// **'饱和度'**
  String get colorPaletteSaturation;

  /// No description provided for @colorPaletteValue.
  ///
  /// In zh, this message translates to:
  /// **'明度'**
  String get colorPaletteValue;

  /// No description provided for @colorPaletteHexHint.
  ///
  /// In zh, this message translates to:
  /// **'颜色代码'**
  String get colorPaletteHexHint;

  /// No description provided for @appearanceDeleteColorTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这个颜色？'**
  String get appearanceDeleteColorTitle;

  /// No description provided for @appearanceDeleteColorAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get appearanceDeleteColorAction;

  /// No description provided for @appearanceResetColorsTitle.
  ///
  /// In zh, this message translates to:
  /// **'重置主题色？'**
  String get appearanceResetColorsTitle;

  /// No description provided for @appearanceResetColorsBody.
  ///
  /// In zh, this message translates to:
  /// **'主题色、自定义色块和配色风格都会恢复默认。'**
  String get appearanceResetColorsBody;

  /// No description provided for @settingsAppearancePureBlackStandard.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get settingsAppearancePureBlackStandard;

  /// No description provided for @settingsAppearancePureBlackOn.
  ///
  /// In zh, this message translates to:
  /// **'纯黑'**
  String get settingsAppearancePureBlackOn;

  /// No description provided for @settingsAppearanceNavBarSection.
  ///
  /// In zh, this message translates to:
  /// **'底栏'**
  String get settingsAppearanceNavBarSection;

  /// No description provided for @settingsAppearanceNavBarFloating.
  ///
  /// In zh, this message translates to:
  /// **'悬浮'**
  String get settingsAppearanceNavBarFloating;

  /// No description provided for @settingsAppearanceNavBarDocked.
  ///
  /// In zh, this message translates to:
  /// **'固定'**
  String get settingsAppearanceNavBarDocked;

  /// No description provided for @settingsAppearanceSidebarSection.
  ///
  /// In zh, this message translates to:
  /// **'侧边栏'**
  String get settingsAppearanceSidebarSection;

  /// No description provided for @settingsAppearanceSidebarBlur.
  ///
  /// In zh, this message translates to:
  /// **'背景模糊'**
  String get settingsAppearanceSidebarBlur;

  /// No description provided for @settingsAppearanceSidebarBlurSemantics.
  ///
  /// In zh, this message translates to:
  /// **'侧边栏背景模糊'**
  String get settingsAppearanceSidebarBlurSemantics;

  /// No description provided for @settingsAppearanceSidebarBlurFooter.
  ///
  /// In zh, this message translates to:
  /// **'打开后，侧边栏会微微透出后面的页面。'**
  String get settingsAppearanceSidebarBlurFooter;

  /// No description provided for @settingsAppearanceTimetableAnimationSection.
  ///
  /// In zh, this message translates to:
  /// **'课表切周动画'**
  String get settingsAppearanceTimetableAnimationSection;

  /// No description provided for @settingsAppearanceTimetableGrid.
  ///
  /// In zh, this message translates to:
  /// **'周网格'**
  String get settingsAppearanceTimetableGrid;

  /// No description provided for @settingsAppearanceTimetableGridPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'周网格动画'**
  String get settingsAppearanceTimetableGridPickerTitle;

  /// No description provided for @settingsAppearanceTimetableTimeline.
  ///
  /// In zh, this message translates to:
  /// **'周时间线'**
  String get settingsAppearanceTimetableTimeline;

  /// No description provided for @settingsAppearanceTimetableTimelinePickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'周时间线动画'**
  String get settingsAppearanceTimetableTimelinePickerTitle;

  /// No description provided for @settingsAppearanceTimetableDay.
  ///
  /// In zh, this message translates to:
  /// **'日视图'**
  String get settingsAppearanceTimetableDay;

  /// No description provided for @settingsAppearanceTimetableDayPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'日视图动画'**
  String get settingsAppearanceTimetableDayPickerTitle;

  /// No description provided for @settingsAppearanceFontSection.
  ///
  /// In zh, this message translates to:
  /// **'字体'**
  String get settingsAppearanceFontSection;

  /// No description provided for @settingsAppearanceFontRow.
  ///
  /// In zh, this message translates to:
  /// **'选择字体'**
  String get settingsAppearanceFontRow;

  /// No description provided for @settingsAppearanceFontSystemDefault.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统默认'**
  String get settingsAppearanceFontSystemDefault;

  /// No description provided for @settingsAppearanceFontSystemDefaultDone.
  ///
  /// In zh, this message translates to:
  /// **'已换回系统默认字体'**
  String get settingsAppearanceFontSystemDefaultDone;

  /// No description provided for @settingsAppearanceFontPickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择字体'**
  String get settingsAppearanceFontPickerTitle;

  /// No description provided for @settingsAppearanceFontSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索已安装字体'**
  String get settingsAppearanceFontSearchHint;

  /// No description provided for @settingsAppearanceFontSystemDefaultSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'使用系统自带字体'**
  String get settingsAppearanceFontSystemDefaultSubtitle;

  /// No description provided for @settingsAppearanceFontEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'没找到其他系统字体'**
  String get settingsAppearanceFontEmptyTitle;

  /// No description provided for @settingsAppearanceFontEmptyBody.
  ///
  /// In zh, this message translates to:
  /// **'这台设备没有列出可选择的字体，可以继续用系统默认。'**
  String get settingsAppearanceFontEmptyBody;

  /// No description provided for @settingsAppearanceFontInstalledHeader.
  ///
  /// In zh, this message translates to:
  /// **'已安装字体'**
  String get settingsAppearanceFontInstalledHeader;

  /// No description provided for @appearanceResetColorsTooltip.
  ///
  /// In zh, this message translates to:
  /// **'重置主题色'**
  String get appearanceResetColorsTooltip;

  /// No description provided for @appearanceGridAnimSharedAxisName.
  ///
  /// In zh, this message translates to:
  /// **'平滑滑动'**
  String get appearanceGridAnimSharedAxisName;

  /// No description provided for @appearanceGridAnimColumnDominoName.
  ///
  /// In zh, this message translates to:
  /// **'列多米诺波浪'**
  String get appearanceGridAnimColumnDominoName;

  /// No description provided for @appearanceGridAnimColumnDominoDesc.
  ///
  /// In zh, this message translates to:
  /// **'周一到周日一列接一列入场'**
  String get appearanceGridAnimColumnDominoDesc;

  /// No description provided for @appearanceGridAnimSpringDepthName.
  ///
  /// In zh, this message translates to:
  /// **'立体翻页'**
  String get appearanceGridAnimSpringDepthName;

  /// No description provided for @appearanceGridAnimSpringDepthDesc.
  ///
  /// In zh, this message translates to:
  /// **'翻页时带一点纵深和回弹'**
  String get appearanceGridAnimSpringDepthDesc;

  /// No description provided for @appearanceGridAnimMagneticFlipName.
  ///
  /// In zh, this message translates to:
  /// **'卡片翻转'**
  String get appearanceGridAnimMagneticFlipName;

  /// No description provided for @appearanceGridAnimMagneticFlipDesc.
  ///
  /// In zh, this message translates to:
  /// **'新旧课表像卡片一样翻转衔接'**
  String get appearanceGridAnimMagneticFlipDesc;

  /// No description provided for @appearanceGridAnimElasticParallaxName.
  ///
  /// In zh, this message translates to:
  /// **'分层滑动'**
  String get appearanceGridAnimElasticParallaxName;

  /// No description provided for @appearanceGridAnimElasticParallaxDesc.
  ///
  /// In zh, this message translates to:
  /// **'课程卡片和背景前后错开滑动'**
  String get appearanceGridAnimElasticParallaxDesc;

  /// No description provided for @appearanceTimelineAnimAxisGrowthName.
  ///
  /// In zh, this message translates to:
  /// **'沿时间线展开'**
  String get appearanceTimelineAnimAxisGrowthName;

  /// No description provided for @appearanceTimelineAnimAxisGrowthDesc.
  ///
  /// In zh, this message translates to:
  /// **'时间线上的课程依次展开'**
  String get appearanceTimelineAnimAxisGrowthDesc;

  /// No description provided for @appearanceTimelineAnimStaggerSlideName.
  ///
  /// In zh, this message translates to:
  /// **'依次滑入'**
  String get appearanceTimelineAnimStaggerSlideName;

  /// No description provided for @appearanceTimelineAnimStaggerSlideDesc.
  ///
  /// In zh, this message translates to:
  /// **'课程卡片一张接一张滑进来'**
  String get appearanceTimelineAnimStaggerSlideDesc;

  /// No description provided for @appearanceTimelineAnimBlindFoldName.
  ///
  /// In zh, this message translates to:
  /// **'百叶翻折'**
  String get appearanceTimelineAnimBlindFoldName;

  /// No description provided for @appearanceTimelineAnimBlindFoldDesc.
  ///
  /// In zh, this message translates to:
  /// **'卡片像百叶窗一样翻折过去'**
  String get appearanceTimelineAnimBlindFoldDesc;

  /// No description provided for @appearanceTimelineAnimLiquidRevealName.
  ///
  /// In zh, this message translates to:
  /// **'柔和显现'**
  String get appearanceTimelineAnimLiquidRevealName;

  /// No description provided for @appearanceTimelineAnimLiquidRevealDesc.
  ///
  /// In zh, this message translates to:
  /// **'卡片轻轻放大，柔和显现出来'**
  String get appearanceTimelineAnimLiquidRevealDesc;

  /// No description provided for @appearanceDayAnimDirectionalPageName.
  ///
  /// In zh, this message translates to:
  /// **'按方向滑动'**
  String get appearanceDayAnimDirectionalPageName;

  /// No description provided for @appearanceDayAnimDirectionalPageDesc.
  ///
  /// In zh, this message translates to:
  /// **'跟着日期前后方向平滑滑动'**
  String get appearanceDayAnimDirectionalPageDesc;

  /// No description provided for @appearanceDayAnimLiquidPillName.
  ///
  /// In zh, this message translates to:
  /// **'胶囊联动'**
  String get appearanceDayAnimLiquidPillName;

  /// No description provided for @appearanceDayAnimLiquidPillDesc.
  ///
  /// In zh, this message translates to:
  /// **'顶部日期和课程列表一起过渡'**
  String get appearanceDayAnimLiquidPillDesc;

  /// No description provided for @appearanceDayAnimTimelineRelayName.
  ///
  /// In zh, this message translates to:
  /// **'按时间接力'**
  String get appearanceDayAnimTimelineRelayName;

  /// No description provided for @appearanceDayAnimTimelineRelayDesc.
  ///
  /// In zh, this message translates to:
  /// **'课程卡片按时间先后接力入场'**
  String get appearanceDayAnimTimelineRelayDesc;

  /// No description provided for @appearanceDayAnimTearCalendarName.
  ///
  /// In zh, this message translates to:
  /// **'撕日历翻页'**
  String get appearanceDayAnimTearCalendarName;

  /// No description provided for @appearanceDayAnimTearCalendarDesc.
  ///
  /// In zh, this message translates to:
  /// **'像撕日历一样翻到下一天'**
  String get appearanceDayAnimTearCalendarDesc;

  /// No description provided for @appearanceDayAnimContainerTransformName.
  ///
  /// In zh, this message translates to:
  /// **'卡片展开'**
  String get appearanceDayAnimContainerTransformName;

  /// No description provided for @appearanceDayAnimContainerTransformDesc.
  ///
  /// In zh, this message translates to:
  /// **'焦点卡片平滑展开成日程详情'**
  String get appearanceDayAnimContainerTransformDesc;

  /// No description provided for @settingsAppearanceTextScaleCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get settingsAppearanceTextScaleCustom;

  /// No description provided for @settingsAppearanceTextScaleSample.
  ///
  /// In zh, this message translates to:
  /// **'湖应通课程表与校园生活'**
  String get settingsAppearanceTextScaleSample;

  /// No description provided for @appearanceDeleteColorBodyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'会把 {color} 从主题色列表里删掉。'**
  String appearanceDeleteColorBodyTemplate(String color);

  /// No description provided for @settingsAppearanceFontLoadFailedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'字体 {family} 加载不了，换一种试试。'**
  String settingsAppearanceFontLoadFailedTemplate(String family);

  /// No description provided for @settingsAppearanceFontChangedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'字体已换成 {family}'**
  String settingsAppearanceFontChangedTemplate(String family);

  /// No description provided for @settingsAppearanceFontSearchEmptyTemplate.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配「{query}」的字体'**
  String settingsAppearanceFontSearchEmptyTemplate(String query);

  /// No description provided for @settingsAppearanceFontCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{count} 款'**
  String settingsAppearanceFontCountTemplate(int count);

  /// No description provided for @aiCampusBriefingPrompt.
  ///
  /// In zh, this message translates to:
  /// **'先看看我今天的课表、待办、作业和未读通知，整理成一份今日简报。'**
  String get aiCampusBriefingPrompt;

  /// No description provided for @aiChatNewSessionTitle.
  ///
  /// In zh, this message translates to:
  /// **'新对话'**
  String get aiChatNewSessionTitle;

  /// No description provided for @aiChatOpenAiSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'去设置 AI 接口'**
  String get aiChatOpenAiSettingsTitle;

  /// No description provided for @aiChatOpenAiSettingsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择服务商，填 API Key，并启用一个默认模型'**
  String get aiChatOpenAiSettingsSubtitle;

  /// No description provided for @aiChatMissingConfigurationError.
  ///
  /// In zh, this message translates to:
  /// **'还没配置可用的 AI 模型和 API Key，先去设置接口'**
  String get aiChatMissingConfigurationError;

  /// No description provided for @aiCampusBriefingTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日校园简报'**
  String get aiCampusBriefingTitle;

  /// No description provided for @aiChatNetworkError.
  ///
  /// In zh, this message translates to:
  /// **'网络请求失败，稍后重试'**
  String get aiChatNetworkError;

  /// No description provided for @aiChatGenerateReplyFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能生成回复：{error}'**
  String aiChatGenerateReplyFailed(String error);

  /// No description provided for @aiPersonaDefaultName.
  ///
  /// In zh, this message translates to:
  /// **'通用助手'**
  String get aiPersonaDefaultName;

  /// No description provided for @aiPersonaDefaultTagline.
  ///
  /// In zh, this message translates to:
  /// **'校园事务和日常问答'**
  String get aiPersonaDefaultTagline;

  /// No description provided for @aiPersonaDefaultGreeting.
  ///
  /// In zh, this message translates to:
  /// **'你好，有什么可以帮你？'**
  String get aiPersonaDefaultGreeting;

  /// No description provided for @aiErrorInvalidEndpoint.
  ///
  /// In zh, this message translates to:
  /// **'接口地址必须是能打开的 HTTP 或 HTTPS 链接'**
  String get aiErrorInvalidEndpoint;

  /// No description provided for @aiErrorEndpointOriginMismatch.
  ///
  /// In zh, this message translates to:
  /// **'模型端点必须与供应商地址使用相同的协议、主机和端口'**
  String get aiErrorEndpointOriginMismatch;

  /// No description provided for @aiErrorEmptyModelId.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID 不能为空'**
  String get aiErrorEmptyModelId;

  /// No description provided for @aiErrorMissingApiKey.
  ///
  /// In zh, this message translates to:
  /// **'先填写 API Key'**
  String get aiErrorMissingApiKey;

  /// No description provided for @aiErrorRejectedApiKeyDetail.
  ///
  /// In zh, this message translates to:
  /// **'API Key 无效或没有权限：{detail}'**
  String aiErrorRejectedApiKeyDetail(String detail);

  /// No description provided for @aiErrorRejectedApiKeyStatus.
  ///
  /// In zh, this message translates to:
  /// **'API Key 无效或没有权限（HTTP {statusCode}）'**
  String aiErrorRejectedApiKeyStatus(int statusCode);

  /// No description provided for @aiErrorQuotaDetail.
  ///
  /// In zh, this message translates to:
  /// **'请求太频繁或额度不足：{detail}'**
  String aiErrorQuotaDetail(String detail);

  /// No description provided for @aiErrorQuotaStatus.
  ///
  /// In zh, this message translates to:
  /// **'请求太频繁或额度不足（HTTP 429）'**
  String get aiErrorQuotaStatus;

  /// No description provided for @aiErrorServerDetail.
  ///
  /// In zh, this message translates to:
  /// **'服务商接口异常：{detail}'**
  String aiErrorServerDetail(String detail);

  /// No description provided for @aiErrorServerStatus.
  ///
  /// In zh, this message translates to:
  /// **'服务商暂时不可用（HTTP {statusCode}）'**
  String aiErrorServerStatus(int statusCode);

  /// No description provided for @aiErrorHttpDetail.
  ///
  /// In zh, this message translates to:
  /// **'请求失败（HTTP {statusCode}）：{detail}'**
  String aiErrorHttpDetail(int statusCode, String detail);

  /// No description provided for @aiErrorHttpStatus.
  ///
  /// In zh, this message translates to:
  /// **'请求失败（HTTP {statusCode}）'**
  String aiErrorHttpStatus(int statusCode);

  /// No description provided for @aiErrorDns.
  ///
  /// In zh, this message translates to:
  /// **'找不到这个接口域名，检查网络和地址拼写'**
  String get aiErrorDns;

  /// No description provided for @aiErrorTimeout.
  ///
  /// In zh, this message translates to:
  /// **'请求超时，检查网络或稍后再试'**
  String get aiErrorTimeout;

  /// No description provided for @aiErrorNetwork.
  ///
  /// In zh, this message translates to:
  /// **'网络连接失败，稍后重试'**
  String get aiErrorNetwork;

  /// No description provided for @aiErrorInvalidResponse.
  ///
  /// In zh, this message translates to:
  /// **'接口返回的内容格式不对'**
  String get aiErrorInvalidResponse;

  /// No description provided for @aiErrorModelsMissingData.
  ///
  /// In zh, this message translates to:
  /// **'模型列表接口没有返回 data 数组'**
  String get aiErrorModelsMissingData;

  /// No description provided for @aiTestConnectionSuccess.
  ///
  /// In zh, this message translates to:
  /// **'连接测试通过'**
  String get aiTestConnectionSuccess;

  /// No description provided for @aiTestConnectionSuccessPreview.
  ///
  /// In zh, this message translates to:
  /// **'连接测试通过（{preview}）'**
  String aiTestConnectionSuccessPreview(String preview);

  /// No description provided for @aiTestNetworkFailed.
  ///
  /// In zh, this message translates to:
  /// **'网络连接失败'**
  String get aiTestNetworkFailed;

  /// No description provided for @aiTestFailed.
  ///
  /// In zh, this message translates to:
  /// **'测试失败'**
  String get aiTestFailed;

  /// No description provided for @aiErrorEmptyModelText.
  ///
  /// In zh, this message translates to:
  /// **'模型没有返回有效文本'**
  String get aiErrorEmptyModelText;

  /// No description provided for @aiErrorMissingResponseStream.
  ///
  /// In zh, this message translates to:
  /// **'模型没有返回响应流'**
  String get aiErrorMissingResponseStream;

  /// No description provided for @aiErrorIncompleteResponse.
  ///
  /// In zh, this message translates to:
  /// **'模型响应未完整结束，请重试'**
  String get aiErrorIncompleteResponse;

  /// No description provided for @aiErrorInvalidJsonObject.
  ///
  /// In zh, this message translates to:
  /// **'接口没有返回有效的 JSON 对象'**
  String get aiErrorInvalidJsonObject;

  /// No description provided for @aiErrorMissingChoices.
  ///
  /// In zh, this message translates to:
  /// **'模型没有返回 choices 数据'**
  String get aiErrorMissingChoices;

  /// No description provided for @aiErrorInvalidChoices.
  ///
  /// In zh, this message translates to:
  /// **'模型返回的 choices 格式不对'**
  String get aiErrorInvalidChoices;

  /// No description provided for @aiPluginOpenCenterTitle.
  ///
  /// In zh, this message translates to:
  /// **'去插件中心'**
  String get aiPluginOpenCenterTitle;

  /// No description provided for @aiPluginOpenCenterSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'安装、启停或配置校园插件'**
  String get aiPluginOpenCenterSubtitle;

  /// No description provided for @aiPluginNodeUnavailableSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'节点「{targetId}」没安装，或已在插件设置里关闭'**
  String aiPluginNodeUnavailableSubtitle(String targetId);

  /// No description provided for @aiPluginExtensionUnavailableSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'扩展动作「{targetId}」没安装，或已在插件设置里关闭'**
  String aiPluginExtensionUnavailableSubtitle(String targetId);

  /// No description provided for @aiTodayPulseSinglePeriod.
  ///
  /// In zh, this message translates to:
  /// **'第{period}节'**
  String aiTodayPulseSinglePeriod(int period);

  /// No description provided for @aiTodayPulsePeriodRange.
  ///
  /// In zh, this message translates to:
  /// **'第{first}–{last}节'**
  String aiTodayPulsePeriodRange(int first, int last);

  /// No description provided for @profileDefaultSchoolName.
  ///
  /// In zh, this message translates to:
  /// **'湖南应用技术学院'**
  String get profileDefaultSchoolName;

  /// No description provided for @homeworkAccountPasswordWrong.
  ///
  /// In zh, this message translates to:
  /// **'{platformName}账号或密码不对，检查后重试'**
  String homeworkAccountPasswordWrong(String platformName);

  /// No description provided for @homeworkCredentialSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'凭据没保存成功，检查设备安全存储后重试'**
  String get homeworkCredentialSaveFailed;

  /// No description provided for @homeworkAccountVerifyUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时没法验证{platformName}账号，检查网络后重试'**
  String homeworkAccountVerifyUnavailable(String platformName);

  /// No description provided for @homeworkDefaultAccountHint.
  ///
  /// In zh, this message translates to:
  /// **'账号 / 手机号'**
  String get homeworkDefaultAccountHint;

  /// No description provided for @homeworkCourseCountLabel.
  ///
  /// In zh, this message translates to:
  /// **'{courseCount} 门课程'**
  String homeworkCourseCountLabel(int courseCount);

  /// No description provided for @homeworkChaoxingName.
  ///
  /// In zh, this message translates to:
  /// **'学习通'**
  String get homeworkChaoxingName;

  /// No description provided for @homeworkChaoxingLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录学习通'**
  String get homeworkChaoxingLoginTitle;

  /// No description provided for @homeworkChaoxingLoginHint.
  ///
  /// In zh, this message translates to:
  /// **'扫码或输入账号密码登录，成功后自动返回。'**
  String get homeworkChaoxingLoginHint;

  /// No description provided for @homeworkChaoxingAccountHint.
  ///
  /// In zh, this message translates to:
  /// **'手机号 / 学号'**
  String get homeworkChaoxingAccountHint;

  /// No description provided for @homeworkChaoxingPasswordGuide.
  ///
  /// In zh, this message translates to:
  /// **'保存学习通账号密码到本机安全存储后，可以管理自动登录凭据。'**
  String get homeworkChaoxingPasswordGuide;

  /// No description provided for @homeworkItyxbName.
  ///
  /// In zh, this message translates to:
  /// **'传智'**
  String get homeworkItyxbName;

  /// No description provided for @homeworkItyxbLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录传智'**
  String get homeworkItyxbLoginTitle;

  /// No description provided for @homeworkItyxbAccountHint.
  ///
  /// In zh, this message translates to:
  /// **'传智账号'**
  String get homeworkItyxbAccountHint;

  /// No description provided for @homeworkItyxbPasswordGuide.
  ///
  /// In zh, this message translates to:
  /// **'验证并保存传智账号密码后，会话过期会自动重新登录。'**
  String get homeworkItyxbPasswordGuide;

  /// No description provided for @homeworkItyxbVerifyUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时没法验证传智账号，检查网络后重试。'**
  String get homeworkItyxbVerifyUnavailable;

  /// No description provided for @homeworkItyxbCredentialSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'传智账号已验证，但设备安全存储不可用，凭据没保存。'**
  String get homeworkItyxbCredentialSaveFailed;

  /// No description provided for @profileDefaultNickname.
  ///
  /// In zh, this message translates to:
  /// **'湖应通用户'**
  String get profileDefaultNickname;

  /// No description provided for @aiControlRefreshTimetableInitializing.
  ///
  /// In zh, this message translates to:
  /// **'应用还在初始化或切换账号，暂时不能刷新课表'**
  String get aiControlRefreshTimetableInitializing;

  /// No description provided for @aiControlRefreshTimetableNeedLogin.
  ///
  /// In zh, this message translates to:
  /// **'还没登录教务系统，不能刷新课表'**
  String get aiControlRefreshTimetableNeedLogin;

  /// No description provided for @aiControlRefreshTimetableStarted.
  ///
  /// In zh, this message translates to:
  /// **'已开始刷新课表'**
  String get aiControlRefreshTimetableStarted;

  /// No description provided for @aiControlNoHomeworkPlugin.
  ///
  /// In zh, this message translates to:
  /// **'还没启用作业平台插件'**
  String get aiControlNoHomeworkPlugin;

  /// No description provided for @aiControlHomeworkNeedLogin.
  ///
  /// In zh, this message translates to:
  /// **'已启用的作业平台都没登录，先去作业页登录'**
  String get aiControlHomeworkNeedLogin;

  /// No description provided for @aiControlRefreshHomeworkStarted.
  ///
  /// In zh, this message translates to:
  /// **'已开始刷新 {count} 个作业平台'**
  String aiControlRefreshHomeworkStarted(int count);

  /// No description provided for @aiControlInvalidThemeMode.
  ///
  /// In zh, this message translates to:
  /// **'不支持这个主题模式：{value}（可选 light / dark / system）'**
  String aiControlInvalidThemeMode(String value);

  /// No description provided for @aiThemeModeLightLabel.
  ///
  /// In zh, this message translates to:
  /// **'浅色模式'**
  String get aiThemeModeLightLabel;

  /// No description provided for @aiThemeModeDarkLabel.
  ///
  /// In zh, this message translates to:
  /// **'深色模式'**
  String get aiThemeModeDarkLabel;

  /// No description provided for @aiThemeModeSystemLabel.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get aiThemeModeSystemLabel;

  /// No description provided for @aiControlThemeModeChanged.
  ///
  /// In zh, this message translates to:
  /// **'已把应用主题切换为{label}'**
  String aiControlThemeModeChanged(String label);

  /// No description provided for @aiControlInvalidBoolean.
  ///
  /// In zh, this message translates to:
  /// **'这个开关参数不对：{value}（应为 true 或 false）'**
  String aiControlInvalidBoolean(String value);

  /// No description provided for @aiControlPureBlackEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已开启纯黑深色背景（OLED）'**
  String get aiControlPureBlackEnabled;

  /// No description provided for @aiControlPureBlackDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭纯黑深色背景'**
  String get aiControlPureBlackDisabled;

  /// No description provided for @aiControlInvalidTimetableView.
  ///
  /// In zh, this message translates to:
  /// **'不支持这个课表视图：{value}（可选 weekGrid / weekTimeline / day）'**
  String aiControlInvalidTimetableView(String value);

  /// No description provided for @aiTimetableViewWeekGridLabel.
  ///
  /// In zh, this message translates to:
  /// **'周网格视图'**
  String get aiTimetableViewWeekGridLabel;

  /// No description provided for @aiTimetableViewWeekTimelineLabel.
  ///
  /// In zh, this message translates to:
  /// **'周时间线视图'**
  String get aiTimetableViewWeekTimelineLabel;

  /// No description provided for @aiTimetableViewDayLabel.
  ///
  /// In zh, this message translates to:
  /// **'日视图'**
  String get aiTimetableViewDayLabel;

  /// No description provided for @aiControlTimetableViewChanged.
  ///
  /// In zh, this message translates to:
  /// **'已把课表默认视图切换为{label}'**
  String aiControlTimetableViewChanged(String label);

  /// No description provided for @aiControlCourseRemindersEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已开启上课提醒'**
  String get aiControlCourseRemindersEnabled;

  /// No description provided for @aiControlCourseRemindersDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭上课提醒'**
  String get aiControlCourseRemindersDisabled;

  /// No description provided for @aiControlUnsupportedAction.
  ///
  /// In zh, this message translates to:
  /// **'不支持这个控制动作：{action}'**
  String aiControlUnsupportedAction(String action);

  /// No description provided for @aiDeepLinkTimetableTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开课表'**
  String get aiDeepLinkTimetableTitle;

  /// No description provided for @aiDeepLinkScheduleTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开日程'**
  String get aiDeepLinkScheduleTitle;

  /// No description provided for @aiDeepLinkFeaturesTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开校园功能'**
  String get aiDeepLinkFeaturesTitle;

  /// No description provided for @aiDeepLinkHomeworkTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开作业待办'**
  String get aiDeepLinkHomeworkTitle;

  /// No description provided for @aiDeepLinkProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开个人中心'**
  String get aiDeepLinkProfileTitle;

  /// No description provided for @aiDeepLinkGradesTitle.
  ///
  /// In zh, this message translates to:
  /// **'查看成绩'**
  String get aiDeepLinkGradesTitle;

  /// No description provided for @aiDeepLinkExecutionPlanTitle.
  ///
  /// In zh, this message translates to:
  /// **'查看培养方案'**
  String get aiDeepLinkExecutionPlanTitle;

  /// No description provided for @aiDeepLinkNoticesTitle.
  ///
  /// In zh, this message translates to:
  /// **'查看校园通知'**
  String get aiDeepLinkNoticesTitle;

  /// No description provided for @aiDeepLinkClassroomsTitle.
  ///
  /// In zh, this message translates to:
  /// **'查空闲教室'**
  String get aiDeepLinkClassroomsTitle;

  /// No description provided for @aiDeepLinkAiSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'去设置 AI 接口'**
  String get aiDeepLinkAiSettingsTitle;

  /// No description provided for @aiDeepLinkPluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'去插件中心'**
  String get aiDeepLinkPluginsTitle;

  /// No description provided for @aiDeepLinkSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开设置'**
  String get aiDeepLinkSettingsTitle;

  /// No description provided for @aiDeepLinkAccountTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开账号管理'**
  String get aiDeepLinkAccountTitle;

  /// No description provided for @aiDeepLinkProfileDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'查看个人资料'**
  String get aiDeepLinkProfileDetailTitle;

  /// No description provided for @aiDeepLinkAppearanceTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开外观设置'**
  String get aiDeepLinkAppearanceTitle;

  /// No description provided for @aiDeepLinkRemindersTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开提醒设置'**
  String get aiDeepLinkRemindersTitle;

  /// No description provided for @aiDeepLinkSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'打开同步设置'**
  String get aiDeepLinkSyncTitle;

  /// No description provided for @aiDeepLinkAboutTitle.
  ///
  /// In zh, this message translates to:
  /// **'关于湖应通'**
  String get aiDeepLinkAboutTitle;

  /// No description provided for @aiDeepLinkTimetableWeekSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'直达第 {week} 周课表'**
  String aiDeepLinkTimetableWeekSubtitle(int week);

  /// No description provided for @aiDeepLinkTimetableSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'看看本周课程安排'**
  String get aiDeepLinkTimetableSubtitle;

  /// No description provided for @aiDeepLinkScheduleSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看或编辑本地待办'**
  String get aiDeepLinkScheduleSubtitle;

  /// No description provided for @aiDeepLinkFeaturesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看已安装的功能入口'**
  String get aiDeepLinkFeaturesSubtitle;

  /// No description provided for @aiDeepLinkHomeworkSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看各平台作业和截止时间'**
  String get aiDeepLinkHomeworkSubtitle;

  /// No description provided for @aiDeepLinkProfileSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看个人资料和账号设置'**
  String get aiDeepLinkProfileSubtitle;

  /// No description provided for @aiDeepLinkGradesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看各学期成绩和绩点'**
  String get aiDeepLinkGradesSubtitle;

  /// No description provided for @aiDeepLinkExecutionPlanSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看培养方案学分要求'**
  String get aiDeepLinkExecutionPlanSubtitle;

  /// No description provided for @aiDeepLinkNoticesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看通知公告详情'**
  String get aiDeepLinkNoticesSubtitle;

  /// No description provided for @aiDeepLinkClassroomsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'已预填查询条件；借教室还要在页内确认提交'**
  String get aiDeepLinkClassroomsSubtitle;

  /// No description provided for @aiDeepLinkAiSettingsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'配置服务商、API Key 和模型'**
  String get aiDeepLinkAiSettingsSubtitle;

  /// No description provided for @aiDeepLinkPluginsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'管理教务和作业插件'**
  String get aiDeepLinkPluginsSubtitle;

  /// No description provided for @exportHomeworkTxtTitle.
  ///
  /// In zh, this message translates to:
  /// **'湖应通 · 当前待办作业清单'**
  String get exportHomeworkTxtTitle;

  /// No description provided for @exportTxtExportedAt.
  ///
  /// In zh, this message translates to:
  /// **'导出时间：{time}'**
  String exportTxtExportedAt(String time);

  /// No description provided for @exportHomeworkTxtTotal.
  ///
  /// In zh, this message translates to:
  /// **'待办总数：{count} 项'**
  String exportHomeworkTxtTotal(int count);

  /// No description provided for @exportHomeworkTxtEmpty.
  ///
  /// In zh, this message translates to:
  /// **'当前没有未完成作业。'**
  String get exportHomeworkTxtEmpty;

  /// No description provided for @exportHomeworkKindExam.
  ///
  /// In zh, this message translates to:
  /// **'考试'**
  String get exportHomeworkKindExam;

  /// No description provided for @exportHomeworkKindAssignment.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get exportHomeworkKindAssignment;

  /// No description provided for @exportHomeworkNoDeadline.
  ///
  /// In zh, this message translates to:
  /// **'未标注截止时间'**
  String get exportHomeworkNoDeadline;

  /// No description provided for @exportHomeworkCourseLine.
  ///
  /// In zh, this message translates to:
  /// **'课程：{course}'**
  String exportHomeworkCourseLine(String course);

  /// No description provided for @exportHomeworkDeadlineLine.
  ///
  /// In zh, this message translates to:
  /// **'截止：{deadline}'**
  String exportHomeworkDeadlineLine(String deadline);

  /// No description provided for @exportIcsTeacherLine.
  ///
  /// In zh, this message translates to:
  /// **'教师：{teacher}'**
  String exportIcsTeacherLine(String teacher);

  /// No description provided for @exportIcsWeeksLine.
  ///
  /// In zh, this message translates to:
  /// **'周次：{weeks}'**
  String exportIcsWeeksLine(String weeks);

  /// No description provided for @exportIcsPeriodsLine.
  ///
  /// In zh, this message translates to:
  /// **'节次：第{periods}节'**
  String exportIcsPeriodsLine(String periods);

  /// No description provided for @exportIcsScheduleCategoryLine.
  ///
  /// In zh, this message translates to:
  /// **'分类：{category}'**
  String exportIcsScheduleCategoryLine(String category);

  /// No description provided for @exportIcsScheduleCourseLine.
  ///
  /// In zh, this message translates to:
  /// **'关联课程：{courseName}'**
  String exportIcsScheduleCourseLine(String courseName);

  /// No description provided for @exportGradesCsvHeader.
  ///
  /// In zh, this message translates to:
  /// **'课程名称,课程代码,学期,学分,成绩,修读属性,课程性质,考试性质'**
  String get exportGradesCsvHeader;

  /// No description provided for @exportHomeworkSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {count} 项作业到 {fileName}'**
  String exportHomeworkSavedToast(int count, String fileName);

  /// No description provided for @exportHomeworkCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已把 {count} 项作业 TXT 复制到剪贴板'**
  String exportHomeworkCopiedToast(int count);

  /// No description provided for @exportTimetableTxtTitle.
  ///
  /// In zh, this message translates to:
  /// **'湖应通 · 课表导出'**
  String get exportTimetableTxtTitle;

  /// No description provided for @exportTimetableTxtEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有同步课表数据。'**
  String get exportTimetableTxtEmpty;

  /// No description provided for @exportTimetableWeekTitle.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String exportTimetableWeekTitle(int week);

  /// No description provided for @exportWeekdayMonday.
  ///
  /// In zh, this message translates to:
  /// **'周一'**
  String get exportWeekdayMonday;

  /// No description provided for @exportWeekdayTuesday.
  ///
  /// In zh, this message translates to:
  /// **'周二'**
  String get exportWeekdayTuesday;

  /// No description provided for @exportWeekdayWednesday.
  ///
  /// In zh, this message translates to:
  /// **'周三'**
  String get exportWeekdayWednesday;

  /// No description provided for @exportWeekdayThursday.
  ///
  /// In zh, this message translates to:
  /// **'周四'**
  String get exportWeekdayThursday;

  /// No description provided for @exportWeekdayFriday.
  ///
  /// In zh, this message translates to:
  /// **'周五'**
  String get exportWeekdayFriday;

  /// No description provided for @exportWeekdaySaturday.
  ///
  /// In zh, this message translates to:
  /// **'周六'**
  String get exportWeekdaySaturday;

  /// No description provided for @exportWeekdaySunday.
  ///
  /// In zh, this message translates to:
  /// **'周日'**
  String get exportWeekdaySunday;

  /// No description provided for @exportTimetableNoCourse.
  ///
  /// In zh, this message translates to:
  /// **'无课'**
  String get exportTimetableNoCourse;

  /// No description provided for @exportTimetableNoPeriod.
  ///
  /// In zh, this message translates to:
  /// **'未定节次'**
  String get exportTimetableNoPeriod;

  /// No description provided for @exportTimetableSinglePeriod.
  ///
  /// In zh, this message translates to:
  /// **'第{period}节'**
  String exportTimetableSinglePeriod(int period);

  /// No description provided for @exportTimetablePeriodRange.
  ///
  /// In zh, this message translates to:
  /// **'第{first}-{last}节'**
  String exportTimetablePeriodRange(int first, int last);

  /// No description provided for @exportTimetableTxtSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'课表已导出为 {fileName}'**
  String exportTimetableTxtSavedToast(String fileName);

  /// No description provided for @exportTimetableTxtCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'课表 TXT 已复制到剪贴板'**
  String get exportTimetableTxtCopiedToast;

  /// No description provided for @exportTimetableIcsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前课表缺少完整周历或作息时间，不能导出标准日历 (.ics)'**
  String get exportTimetableIcsUnavailable;

  /// No description provided for @exportTimetableIcsSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'课表日历已导出为 {fileName}'**
  String exportTimetableIcsSavedToast(String fileName);

  /// No description provided for @exportTimetableIcsCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'课表 .ics 已复制到剪贴板'**
  String get exportTimetableIcsCopiedToast;

  /// No description provided for @exportScheduleIcsEmptyToast.
  ///
  /// In zh, this message translates to:
  /// **'现在没有可导出的已排期日程'**
  String get exportScheduleIcsEmptyToast;

  /// No description provided for @exportScheduleIcsSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {count} 项日程至 {fileName}'**
  String exportScheduleIcsSavedToast(int count, String fileName);

  /// No description provided for @exportScheduleIcsCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已把 {count} 项日程 .ics 复制到剪贴板'**
  String exportScheduleIcsCopiedToast(int count);

  /// No description provided for @exportGradesCsvEmptyToast.
  ///
  /// In zh, this message translates to:
  /// **'现在没有成绩记录可导出'**
  String get exportGradesCsvEmptyToast;

  /// No description provided for @exportGradesCsvSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {count} 门课程成绩至 {fileName}'**
  String exportGradesCsvSavedToast(int count, String fileName);

  /// No description provided for @exportGradesCsvCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已把成绩单 CSV 复制到剪贴板'**
  String get exportGradesCsvCopiedToast;

  /// No description provided for @exportQuickJumpSwitched.
  ///
  /// In zh, this message translates to:
  /// **'已切换到{label}'**
  String exportQuickJumpSwitched(String label);

  /// No description provided for @exportQuickPluginTriggeredToast.
  ///
  /// In zh, this message translates to:
  /// **'快捷插件「{label}」已触发'**
  String exportQuickPluginTriggeredToast(String label);

  /// No description provided for @exportQuickJumpNeedLogin.
  ///
  /// In zh, this message translates to:
  /// **'先登录教务账号'**
  String get exportQuickJumpNeedLogin;

  /// No description provided for @exportLinkCopiedToast.
  ///
  /// In zh, this message translates to:
  /// **'已复制扩展链接：{url}'**
  String exportLinkCopiedToast(String url);

  /// No description provided for @pluginChangeContributionMissing.
  ///
  /// In zh, this message translates to:
  /// **'插件或贡献不存在：{id}'**
  String pluginChangeContributionMissing(String id);

  /// No description provided for @pluginChangeHomeworkOwnerExists.
  ///
  /// In zh, this message translates to:
  /// **'作业平台已有所属插件'**
  String get pluginChangeHomeworkOwnerExists;

  /// No description provided for @pluginChangeCategoryMismatch.
  ///
  /// In zh, this message translates to:
  /// **'插件更新不能更改类别'**
  String get pluginChangeCategoryMismatch;

  /// No description provided for @pluginManagerStateChanged.
  ///
  /// In zh, this message translates to:
  /// **'插件状态已变化，请重新确认'**
  String get pluginManagerStateChanged;

  /// No description provided for @pluginManagerMissingHookTargets.
  ///
  /// In zh, this message translates to:
  /// **'缺少 Hook 目标：{value}'**
  String pluginManagerMissingHookTargets(String value);

  /// No description provided for @pluginManagerConfirmDisableRequired.
  ///
  /// In zh, this message translates to:
  /// **'先确认需要停用的插件'**
  String get pluginManagerConfirmDisableRequired;

  /// No description provided for @pluginTypeHomeworkLabel.
  ///
  /// In zh, this message translates to:
  /// **'作业源'**
  String get pluginTypeHomeworkLabel;

  /// No description provided for @pluginTypeHomeworkShortLabel.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get pluginTypeHomeworkShortLabel;

  /// No description provided for @pluginTypeAcademicLabel.
  ///
  /// In zh, this message translates to:
  /// **'校园教务'**
  String get pluginTypeAcademicLabel;

  /// No description provided for @pluginTypeAcademicShortLabel.
  ///
  /// In zh, this message translates to:
  /// **'教务'**
  String get pluginTypeAcademicShortLabel;

  /// No description provided for @pluginTypeFeatureLabel.
  ///
  /// In zh, this message translates to:
  /// **'功能增强'**
  String get pluginTypeFeatureLabel;

  /// No description provided for @pluginTypeFeatureShortLabel.
  ///
  /// In zh, this message translates to:
  /// **'功能'**
  String get pluginTypeFeatureShortLabel;

  /// No description provided for @pluginMountHomeworkQuickLabel.
  ///
  /// In zh, this message translates to:
  /// **'作业页快捷入口'**
  String get pluginMountHomeworkQuickLabel;

  /// No description provided for @pluginMountTimetableQuickLabel.
  ///
  /// In zh, this message translates to:
  /// **'课表页快捷入口'**
  String get pluginMountTimetableQuickLabel;

  /// No description provided for @pluginMountScheduleQuickLabel.
  ///
  /// In zh, this message translates to:
  /// **'日程页快捷入口'**
  String get pluginMountScheduleQuickLabel;

  /// No description provided for @pluginMountScheduleMenuLabel.
  ///
  /// In zh, this message translates to:
  /// **'日程页菜单'**
  String get pluginMountScheduleMenuLabel;

  /// No description provided for @pluginMountGradesQuickLabel.
  ///
  /// In zh, this message translates to:
  /// **'成绩页快捷入口'**
  String get pluginMountGradesQuickLabel;

  /// No description provided for @pluginMountGlobalBubbleLabel.
  ///
  /// In zh, this message translates to:
  /// **'全应用悬浮球'**
  String get pluginMountGlobalBubbleLabel;

  /// No description provided for @pluginMountManualOnlyLabel.
  ///
  /// In zh, this message translates to:
  /// **'仅插件中心手动执行'**
  String get pluginMountManualOnlyLabel;

  /// No description provided for @extensionActionExportHomeworkTxtLabel.
  ///
  /// In zh, this message translates to:
  /// **'导出待办作业文本'**
  String get extensionActionExportHomeworkTxtLabel;

  /// No description provided for @extensionActionExportTimetableTxtLabel.
  ///
  /// In zh, this message translates to:
  /// **'导出本周课表文本'**
  String get extensionActionExportTimetableTxtLabel;

  /// No description provided for @extensionActionExportTimetableIcsLabel.
  ///
  /// In zh, this message translates to:
  /// **'导出课表日历 (.ics)'**
  String get extensionActionExportTimetableIcsLabel;

  /// No description provided for @extensionActionExportScheduleIcsLabel.
  ///
  /// In zh, this message translates to:
  /// **'导出日程表 (.ics)'**
  String get extensionActionExportScheduleIcsLabel;

  /// No description provided for @extensionActionExportGradesCsvLabel.
  ///
  /// In zh, this message translates to:
  /// **'导出成绩单 (.csv)'**
  String get extensionActionExportGradesCsvLabel;

  /// No description provided for @extensionActionQuickJumpLabel.
  ///
  /// In zh, this message translates to:
  /// **'快捷跳转页'**
  String get extensionActionQuickJumpLabel;

  /// No description provided for @extensionActionOpenWebPageLabel.
  ///
  /// In zh, this message translates to:
  /// **'打开内置网页'**
  String get extensionActionOpenWebPageLabel;

  /// No description provided for @pluginPreferenceTypeTextLabel.
  ///
  /// In zh, this message translates to:
  /// **'文本'**
  String get pluginPreferenceTypeTextLabel;

  /// No description provided for @pluginPreferenceTypeNumberLabel.
  ///
  /// In zh, this message translates to:
  /// **'数字'**
  String get pluginPreferenceTypeNumberLabel;

  /// No description provided for @pluginPreferenceTypeSelectLabel.
  ///
  /// In zh, this message translates to:
  /// **'单选'**
  String get pluginPreferenceTypeSelectLabel;

  /// No description provided for @pluginPreferenceTypeBooleanLabel.
  ///
  /// In zh, this message translates to:
  /// **'开关'**
  String get pluginPreferenceTypeBooleanLabel;

  /// No description provided for @pluginPackageJsonMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'设置候选项必须是 JSON 对象'**
  String get pluginPackageJsonMustBeObject;

  /// No description provided for @pluginPackageLabelRequired.
  ///
  /// In zh, this message translates to:
  /// **'设置候选项必须包含非空 label 与 value'**
  String get pluginPackageLabelRequired;

  /// No description provided for @pluginPackagePreferencesMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'preferences 项必须是 JSON 对象'**
  String get pluginPackagePreferencesMustBeObject;

  /// No description provided for @pluginPackagePreferencesInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'preferences.key 格式不对：{key}'**
  String pluginPackagePreferencesInvalidFormat(String key);

  /// No description provided for @pluginPackagePreferencesLabelMissing.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 缺少 label'**
  String pluginPackagePreferencesLabelMissing(String key);

  /// No description provided for @pluginPackagePreferencesTextNumberInvalid.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 的 type 不对（仅支持 text / number / select / boolean）'**
  String pluginPackagePreferencesTextNumberInvalid(String key);

  /// No description provided for @pluginPackagePreferencesOptionsMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 的 options 必须是数组'**
  String pluginPackagePreferencesOptionsMustBeArray(String key);

  /// No description provided for @pluginPackagePreferencesSelectOptionsRequired.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 类型为 select 时 options 不能为空'**
  String pluginPackagePreferencesSelectOptionsRequired(String key);

  /// No description provided for @pluginPackagePreferencesBooleanDefaultValueMustBeBoolean.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 类型为 boolean 时 defaultValue 必须是布尔值'**
  String pluginPackagePreferencesBooleanDefaultValueMustBeBoolean(String key);

  /// No description provided for @pluginPackagePreferencesNumberDefaultValueMustBeNumber.
  ///
  /// In zh, this message translates to:
  /// **'preferences.{key} 类型为 number 时 defaultValue 必须是数字'**
  String pluginPackagePreferencesNumberDefaultValueMustBeNumber(String key);

  /// No description provided for @pluginPackageExtensionMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能增强插件缺少 extension 配置块'**
  String get pluginPackageExtensionMissing;

  /// No description provided for @pluginPackageExtensionMountInvalid.
  ///
  /// In zh, this message translates to:
  /// **'扩展挂载点 extension.mount 不对'**
  String get pluginPackageExtensionMountInvalid;

  /// No description provided for @pluginPackageExtensionActionInvalid.
  ///
  /// In zh, this message translates to:
  /// **'扩展动作类型 extension.action 不对'**
  String get pluginPackageExtensionActionInvalid;

  /// No description provided for @pluginPackageExtensionIdMissing.
  ///
  /// In zh, this message translates to:
  /// **'扩展项缺少 id'**
  String get pluginPackageExtensionIdMissing;

  /// No description provided for @pluginPackageExtensionIdInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 id 格式不对：{id}'**
  String pluginPackageExtensionIdInvalidFormat(String id);

  /// No description provided for @pluginPackageExtensionLabelMissing.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 缺少按钮文案 extension.label'**
  String pluginPackageExtensionLabelMissing(String id);

  /// No description provided for @pluginPackageExtensionFileNamePrefixInvalid.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 的 fileNamePrefix 仅允许字母、数字、下划线或短横线'**
  String pluginPackageExtensionFileNamePrefixInvalid(String id);

  /// No description provided for @pluginPackageExtensionQuickJumpSupportedJumpTargetsInvalid.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 的 quickJump 目标不对（支持：{value}）'**
  String pluginPackageExtensionQuickJumpSupportedJumpTargetsInvalid(
    String id,
    String value,
  );

  /// No description provided for @pluginPackageExtensionOpenWebPageWebUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 的 openWebPage.webUrl 必须是有效的 https:// 链接'**
  String pluginPackageExtensionOpenWebPageWebUrlInvalidHttpsUrl(String id);

  /// No description provided for @pluginPackageExtensionWebUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 的 webUrl 必须是有效的 https:// 链接'**
  String pluginPackageExtensionWebUrlInvalidHttpsUrl(String id);

  /// No description provided for @pluginPackageExtensionAllowedHostsInvalid.
  ///
  /// In zh, this message translates to:
  /// **'扩展项 {id} 的 allowedHosts 包含不在白名单里的域名：{host}'**
  String pluginPackageExtensionAllowedHostsInvalid(String id, String host);

  /// No description provided for @pluginPackageHookMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'Hook 必须是对象'**
  String get pluginPackageHookMustBeObject;

  /// No description provided for @pluginPackageHookInvalidTarget.
  ///
  /// In zh, this message translates to:
  /// **'Hook 目标不是开放入口'**
  String get pluginPackageHookInvalidTarget;

  /// No description provided for @pluginPackageHookInvalid.
  ///
  /// In zh, this message translates to:
  /// **'Hook 外观参数不对'**
  String get pluginPackageHookInvalid;

  /// No description provided for @pluginPackageHookClickActionInvalid.
  ///
  /// In zh, this message translates to:
  /// **'Hook 点击动作不对'**
  String get pluginPackageHookClickActionInvalid;

  /// No description provided for @pluginPackageHookRequired.
  ///
  /// In zh, this message translates to:
  /// **'Hook 至少需要一个接管通道'**
  String get pluginPackageHookRequired;

  /// No description provided for @pluginPackageJsonContributesMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'插件贡献块 contributes 必须是 JSON 对象'**
  String get pluginPackageJsonContributesMustBeObject;

  /// No description provided for @pluginPackageMessageUnknown.
  ///
  /// In zh, this message translates to:
  /// **'插件声明了未知贡献域'**
  String get pluginPackageMessageUnknown;

  /// No description provided for @pluginPackageFeatureSectionsContributesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'contributes.featureSections 必须是数组'**
  String get pluginPackageFeatureSectionsContributesMustBeArray;

  /// No description provided for @pluginPackageFeatureSectionsContributesDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'contributes.featureSections 存在重复分组 id：{id}'**
  String pluginPackageFeatureSectionsContributesDuplicate(String id);

  /// No description provided for @pluginPackageIdDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'功能区节点 id 在插件内重复：{id}'**
  String pluginPackageIdDuplicate(String id);

  /// No description provided for @pluginPackageHomeworkProvidersContributesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'contributes.homeworkProviders 必须是数组'**
  String get pluginPackageHomeworkProvidersContributesMustBeArray;

  /// No description provided for @pluginPackageHomeworkProvidersContributesDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'contributes.homeworkProviders 存在重复作业源 id：{id}'**
  String pluginPackageHomeworkProvidersContributesDuplicate(String id);

  /// No description provided for @pluginPackageExtensionsContributesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'contributes.extensions 必须是数组'**
  String get pluginPackageExtensionsContributesMustBeArray;

  /// No description provided for @pluginPackageExtensionsContributesDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'contributes.extensions 存在重复扩展 id：{id}'**
  String pluginPackageExtensionsContributesDuplicate(String id);

  /// No description provided for @pluginPackageHookHooksMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'hooks 必须是数组'**
  String get pluginPackageHookHooksMustBeArray;

  /// No description provided for @pluginPackageHookDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'Hook 目标重复'**
  String get pluginPackageHookDuplicate;

  /// No description provided for @pluginPackageHookParameterTypeInvalid.
  ///
  /// In zh, this message translates to:
  /// **'Hook 参数类型不对'**
  String get pluginPackageHookParameterTypeInvalid;

  /// No description provided for @pluginPackageContributesRequired.
  ///
  /// In zh, this message translates to:
  /// **'插件 contributes 至少需要一个有效贡献'**
  String get pluginPackageContributesRequired;

  /// No description provided for @pluginPackagePluginJsonJSONEmpty.
  ///
  /// In zh, this message translates to:
  /// **'插件 JSON 内容为空'**
  String get pluginPackagePluginJsonJSONEmpty;

  /// No description provided for @pluginPackagePluginJsonJSONTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'插件 JSON 体积过大（上限 2 MB）'**
  String get pluginPackagePluginJsonJSONTooLarge;

  /// No description provided for @pluginPackageJsonInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'JSON 语法格式不对，检查括号与引号'**
  String get pluginPackageJsonInvalidFormat;

  /// No description provided for @pluginPackagePluginJsonJSONMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'插件 JSON 根节点必须是对象'**
  String get pluginPackagePluginJsonJSONMustBeObject;

  /// No description provided for @pluginPackageMessageInvalid.
  ///
  /// In zh, this message translates to:
  /// **'插件字段类型不对'**
  String get pluginPackageMessageInvalid;

  /// No description provided for @pluginPackageSchemaVersionHatuPluginSchemaVersionUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持的 schemaVersion：{schemaVersion}（仅支持 schemaVersion: {supportedSchemaVersion}）'**
  String pluginPackageSchemaVersionHatuPluginSchemaVersionUnsupported(
    String schemaVersion,
    String supportedSchemaVersion,
  );

  /// No description provided for @pluginPackageIdInvalid.
  ///
  /// In zh, this message translates to:
  /// **'插件 id 仅允许 2~64 位字母、数字、点、短横线或下划线：{id}'**
  String pluginPackageIdInvalid(String id);

  /// No description provided for @pluginPackageIdConflict.
  ///
  /// In zh, this message translates to:
  /// **'插件 id 与系统保留标识冲突：{id}'**
  String pluginPackageIdConflict(String id);

  /// No description provided for @pluginPackageNameInvalidLength.
  ///
  /// In zh, this message translates to:
  /// **'插件名称 name 长度须在 1~48 字符之间'**
  String get pluginPackageNameInvalidLength;

  /// No description provided for @pluginPackageAuthorInvalidLength.
  ///
  /// In zh, this message translates to:
  /// **'插件作者 author 长度须在 1~48 字符之间'**
  String get pluginPackageAuthorInvalidLength;

  /// No description provided for @pluginPackageVersionInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'插件版本 version 须符合语义化版本格式（如 1.0.0）：{version}'**
  String pluginPackageVersionInvalidFormat(String version);

  /// No description provided for @pluginPackageDescriptionInvalidLength.
  ///
  /// In zh, this message translates to:
  /// **'插件说明 description 长度须在 1~240 字符之间'**
  String get pluginPackageDescriptionInvalidLength;

  /// No description provided for @pluginPackageCategoryInvalid.
  ///
  /// In zh, this message translates to:
  /// **'category 必须是 academic、homework 或 feature'**
  String get pluginPackageCategoryInvalid;

  /// No description provided for @pluginPackageSourceUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'sourceUrl 必须是有效的 https:// 链接：{sourceUrl}'**
  String pluginPackageSourceUrlInvalidHttpsUrl(String sourceUrl);

  /// No description provided for @pluginPackageSha256InvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'sha256 校验值格式不对（必须为 64 位十六进制字符串）'**
  String get pluginPackageSha256InvalidFormat;

  /// No description provided for @pluginPackagePermissionsMustBeStringArray.
  ///
  /// In zh, this message translates to:
  /// **'permissions 必须是字符串数组'**
  String get pluginPackagePermissionsMustBeStringArray;

  /// No description provided for @pluginPackageAllowedHostsMustBeStringArray.
  ///
  /// In zh, this message translates to:
  /// **'allowedHosts 必须是域名字符串数组'**
  String get pluginPackageAllowedHostsMustBeStringArray;

  /// No description provided for @pluginPackageAllowedHostsInvalid.
  ///
  /// In zh, this message translates to:
  /// **'allowedHosts 包含不在白名单里的域名：{host}'**
  String pluginPackageAllowedHostsInvalid(String host);

  /// No description provided for @pluginPackagePreferencesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'preferences 必须是数组'**
  String get pluginPackagePreferencesMustBeArray;

  /// No description provided for @pluginPackagePreferencesDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'preferences 中存在重复 key：{key}'**
  String pluginPackagePreferencesDuplicate(String key);

  /// No description provided for @pluginPackageContributesMissing.
  ///
  /// In zh, this message translates to:
  /// **'插件缺少 contributes 字段'**
  String get pluginPackageContributesMissing;

  /// No description provided for @pluginPackageCategoryMismatch.
  ///
  /// In zh, this message translates to:
  /// **'贡献域与 category 不符'**
  String get pluginPackageCategoryMismatch;

  /// No description provided for @pluginRepoEntryMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引插件条目必须是 JSON 对象'**
  String get pluginRepoEntryMustBeObject;

  /// No description provided for @pluginRepoCommunityAuthorFallback.
  ///
  /// In zh, this message translates to:
  /// **'社区作者'**
  String get pluginRepoCommunityAuthorFallback;

  /// No description provided for @pluginRepoEntryMissingRequiredFields.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引条目缺少 id / name / version / downloadUrl'**
  String get pluginRepoEntryMissingRequiredFields;

  /// No description provided for @pluginRepoDownloadUrlInvalidHttps.
  ///
  /// In zh, this message translates to:
  /// **'插件 {id} 下载地址必须是有效的 https:// 链接：{downloadUrl}'**
  String pluginRepoDownloadUrlInvalidHttps(String id, String downloadUrl);

  /// No description provided for @pluginRepoResolvedDownloadUrlInvalidHttps.
  ///
  /// In zh, this message translates to:
  /// **'插件 {id} 解析后下载地址不是有效的 https:// 链接：{resolvedUrl}'**
  String pluginRepoResolvedDownloadUrlInvalidHttps(
    String id,
    String resolvedUrl,
  );

  /// No description provided for @pluginRepoEntrySha256Invalid.
  ///
  /// In zh, this message translates to:
  /// **'插件 {id} 缺少 sha256 或 sha256 格式不对（须为 64 位十六进制）'**
  String pluginRepoEntrySha256Invalid(String id);

  /// No description provided for @pluginRepoIndexMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引根节点必须是 JSON 对象'**
  String get pluginRepoIndexMustBeObject;

  /// No description provided for @pluginRepoIndexSchemaVersionUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'不支持的仓库索引 schemaVersion：{schemaVersion}（仅支持 schemaVersion: {supportedSchemaVersion}）'**
  String pluginRepoIndexSchemaVersionUnsupported(
    String schemaVersion,
    String supportedSchemaVersion,
  );

  /// No description provided for @pluginRepoIndexMissingPlugins.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引缺少 plugins 数组'**
  String get pluginRepoIndexMissingPlugins;

  /// No description provided for @pluginRepoDefaultName.
  ///
  /// In zh, this message translates to:
  /// **'第三方插件仓库'**
  String get pluginRepoDefaultName;

  /// No description provided for @pluginRepoPackageUrlInvalidHttps.
  ///
  /// In zh, this message translates to:
  /// **'插件包链接必须是有效的 https:// 链接'**
  String get pluginRepoPackageUrlInvalidHttps;

  /// No description provided for @pluginRepoExpectedSha256Invalid.
  ///
  /// In zh, this message translates to:
  /// **'期望的 sha256 格式不对（必须为 64 位十六进制）'**
  String get pluginRepoExpectedSha256Invalid;

  /// No description provided for @pluginRepoPackageSha256Mismatch.
  ///
  /// In zh, this message translates to:
  /// **'插件包 SHA-256 校验未通过：实际值为 {actualSha}'**
  String pluginRepoPackageSha256Mismatch(String actualSha);

  /// No description provided for @pluginRepoPackageInvalid.
  ///
  /// In zh, this message translates to:
  /// **'插件包格式不对'**
  String get pluginRepoPackageInvalid;

  /// No description provided for @pluginRepoEmbeddedSha256Mismatch.
  ///
  /// In zh, this message translates to:
  /// **'插件包内声明的 sha256 与实际文件摘要不一致：{actualSha}'**
  String pluginRepoEmbeddedSha256Mismatch(String actualSha);

  /// No description provided for @pluginRepoIndexUrlInvalidHttps.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引链接必须是有效的 https:// 链接'**
  String get pluginRepoIndexUrlInvalidHttps;

  /// No description provided for @pluginRepoIndexJsonInvalid.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引 JSON 解析失败'**
  String get pluginRepoIndexJsonInvalid;

  /// No description provided for @pluginRepoIndexInvalid.
  ///
  /// In zh, this message translates to:
  /// **'仓库索引内容不对'**
  String get pluginRepoIndexInvalid;

  /// No description provided for @pluginRepoNetworkFailed.
  ///
  /// In zh, this message translates to:
  /// **'网络请求失败：{error}'**
  String pluginRepoNetworkFailed(String error);

  /// No description provided for @pluginRepoRedirectRejected.
  ///
  /// In zh, this message translates to:
  /// **'出于安全策略限制，拒绝自动跟随重定向（HTTP {code}）'**
  String pluginRepoRedirectRejected(int code);

  /// No description provided for @pluginRepoHttpError.
  ///
  /// In zh, this message translates to:
  /// **'远程服务器返回 HTTP {code}'**
  String pluginRepoHttpError(int code);

  /// No description provided for @pluginRepoEmptyResponse.
  ///
  /// In zh, this message translates to:
  /// **'远程响应内容为空'**
  String get pluginRepoEmptyResponse;

  /// No description provided for @pluginRepoDownloadTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'下载内容体积超过 2 MB 安全限制'**
  String get pluginRepoDownloadTooLarge;

  /// No description provided for @pluginSelfTestSchemaLabel.
  ///
  /// In zh, this message translates to:
  /// **'Schema 与元数据校验'**
  String get pluginSelfTestSchemaLabel;

  /// No description provided for @pluginSelfTestSchemaPassDetail.
  ///
  /// In zh, this message translates to:
  /// **'v{schemaVersion} 规范通过，声明域名 {count} 个'**
  String pluginSelfTestSchemaPassDetail(int schemaVersion, int count);

  /// No description provided for @pluginSelfTestSchemaRoundTripFailed.
  ///
  /// In zh, this message translates to:
  /// **'Schema 往返校验失败'**
  String get pluginSelfTestSchemaRoundTripFailed;

  /// No description provided for @pluginSelfTestTimetableMissingJsParser.
  ///
  /// In zh, this message translates to:
  /// **'aischedule_js 驱动缺少 jsParser / jsScript 解析脚本'**
  String get pluginSelfTestTimetableMissingJsParser;

  /// No description provided for @pluginSelfTestTimetableMissingStaticData.
  ///
  /// In zh, this message translates to:
  /// **'static 课表驱动缺少 staticData 数据载荷'**
  String get pluginSelfTestTimetableMissingStaticData;

  /// No description provided for @pluginSelfTestTimetableProviderLabel.
  ///
  /// In zh, this message translates to:
  /// **'课表提供者 ({value})'**
  String pluginSelfTestTimetableProviderLabel(String value);

  /// No description provided for @pluginSelfTestTimetableRealtimeReady.
  ///
  /// In zh, this message translates to:
  /// **'完整实时合规：具备周历基准与节次作息时间表'**
  String get pluginSelfTestTimetableRealtimeReady;

  /// No description provided for @pluginSelfTestTimetableStaticOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅静态课表可用：{value}'**
  String pluginSelfTestTimetableStaticOnly(String value);

  /// No description provided for @pluginSelfTestWebNodeInvalidUrl.
  ///
  /// In zh, this message translates to:
  /// **'内置网页节点 {id} 缺少合法 https:// url'**
  String pluginSelfTestWebNodeInvalidUrl(String id);

  /// No description provided for @pluginSelfTestExternalNodeMissingUrl.
  ///
  /// In zh, this message translates to:
  /// **'外跳节点 {id} 缺少 deepLinkUrl 或 fallbackUrl'**
  String pluginSelfTestExternalNodeMissingUrl(String id);

  /// No description provided for @pluginSelfTestFeatureNodesLabel.
  ///
  /// In zh, this message translates to:
  /// **'功能区节点 ({value} 项)'**
  String pluginSelfTestFeatureNodesLabel(int value);

  /// No description provided for @pluginSelfTestDuplicateFeatureNode.
  ///
  /// In zh, this message translates to:
  /// **'存在跨分组重复节点 id：{duplicateNode}'**
  String pluginSelfTestDuplicateFeatureNode(String duplicateNode);

  /// No description provided for @pluginSelfTestFeatureNodesPassDetail.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 个分组、{value} 个节点，模板配置完整'**
  String pluginSelfTestFeatureNodesPassDetail(int count, int value);

  /// No description provided for @pluginSelfTestDuplicateHomeworkProvider.
  ///
  /// In zh, this message translates to:
  /// **'存在重复作业源 id：{id}'**
  String pluginSelfTestDuplicateHomeworkProvider(String id);

  /// No description provided for @pluginSelfTestDeclarativeMissingCoursesEndpoint.
  ///
  /// In zh, this message translates to:
  /// **'声明式作业源 {id} 缺少合法 coursesEndpoint'**
  String pluginSelfTestDeclarativeMissingCoursesEndpoint(String id);

  /// No description provided for @pluginSelfTestJsMissingScript.
  ///
  /// In zh, this message translates to:
  /// **'JS 作业源 {id} 缺少 jsScript 脚本'**
  String pluginSelfTestJsMissingScript(String id);

  /// No description provided for @pluginSelfTestHomeworkProvidersLabel.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商 ({count} 项)'**
  String pluginSelfTestHomeworkProvidersLabel(int count);

  /// No description provided for @pluginSelfTestHomeworkConfigPass.
  ///
  /// In zh, this message translates to:
  /// **'提取字段映射与认证入口配置通过校验'**
  String get pluginSelfTestHomeworkConfigPass;

  /// No description provided for @pluginSelfTestHttpsProbeLabel.
  ///
  /// In zh, this message translates to:
  /// **'HTTPS 端点可达性探测'**
  String get pluginSelfTestHttpsProbeLabel;

  /// No description provided for @pluginSelfTestHttpsProbeNoEndpoint.
  ///
  /// In zh, this message translates to:
  /// **'当前插件未配置远程 HTTPS 端点'**
  String get pluginSelfTestHttpsProbeNoEndpoint;

  /// No description provided for @pluginSelfTestHttpsProbeSkipped.
  ///
  /// In zh, this message translates to:
  /// **'已按配置跳过联网探测'**
  String get pluginSelfTestHttpsProbeSkipped;

  /// No description provided for @pluginSelfTestProbeRedirectSameSite.
  ///
  /// In zh, this message translates to:
  /// **'{target} 返回重定向 HTTP {code}（站内跳转）'**
  String pluginSelfTestProbeRedirectSameSite(String target, int code);

  /// No description provided for @pluginSelfTestProbeRedirectOutsideAllowlist.
  ///
  /// In zh, this message translates to:
  /// **'{target} 重定向至白名单外域名 {host}（HTTP {code}）'**
  String pluginSelfTestProbeRedirectOutsideAllowlist(
    String target,
    String host,
    int code,
  );

  /// No description provided for @pluginSelfTestProbeHttpError.
  ///
  /// In zh, this message translates to:
  /// **'{target} 响应 HTTP {code}'**
  String pluginSelfTestProbeHttpError(String target, int code);

  /// No description provided for @pluginSelfTestProbeServerError.
  ///
  /// In zh, this message translates to:
  /// **'{target} 服务端返回 HTTP {code}'**
  String pluginSelfTestProbeServerError(String target, int code);

  /// No description provided for @pluginSelfTestProbeOffline.
  ///
  /// In zh, this message translates to:
  /// **'当前环境离线或暂时不能直连 {target}（已按离线环境跳过）'**
  String pluginSelfTestProbeOffline(String target);

  /// No description provided for @pluginSelfTestProbeNetworkError.
  ///
  /// In zh, this message translates to:
  /// **'{target} TLS 或网络请求异常：{error}'**
  String pluginSelfTestProbeNetworkError(String target, String error);

  /// No description provided for @featureTemplateQueryListLabel.
  ///
  /// In zh, this message translates to:
  /// **'列表查询'**
  String get featureTemplateQueryListLabel;

  /// No description provided for @featureTemplateFilterActionLabel.
  ///
  /// In zh, this message translates to:
  /// **'筛选与申请'**
  String get featureTemplateFilterActionLabel;

  /// No description provided for @featureTemplateWebviewLabel.
  ///
  /// In zh, this message translates to:
  /// **'内置网页'**
  String get featureTemplateWebviewLabel;

  /// No description provided for @featureTemplateGuidePageLabel.
  ///
  /// In zh, this message translates to:
  /// **'指南介绍'**
  String get featureTemplateGuidePageLabel;

  /// No description provided for @featureTemplateExternalLinkLabel.
  ///
  /// In zh, this message translates to:
  /// **'外部应用跳转'**
  String get featureTemplateExternalLinkLabel;

  /// No description provided for @pluginFeatureSpecNextPathInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'{url} 必须是有效的 https:// 链接'**
  String pluginFeatureSpecNextPathInvalidHttpsUrl(String url);

  /// No description provided for @pluginFeatureSpecNextPathUnsupportedScheme.
  ///
  /// In zh, this message translates to:
  /// **'{url} 仅支持 https://、dingtalk://、intent:// 或 weixin:// 协议'**
  String pluginFeatureSpecNextPathUnsupportedScheme(String url);

  /// No description provided for @pluginFeatureSpecFeatureNodeJSONMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'功能节点必须是 JSON 对象'**
  String get pluginFeatureSpecFeatureNodeJSONMustBeObject;

  /// No description provided for @pluginFeatureSpecFeatureNodeIdMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能节点缺少 id'**
  String get pluginFeatureSpecFeatureNodeIdMissing;

  /// No description provided for @pluginFeatureSpecFeatureNodeTitleMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能节点 {id} 缺少 title'**
  String pluginFeatureSpecFeatureNodeTitleMissing(String id);

  /// No description provided for @pluginFeatureSpecOpenHookInvalid.
  ///
  /// In zh, this message translates to:
  /// **'开放节点需要稳定标识和布尔 openHook'**
  String get pluginFeatureSpecOpenHookInvalid;

  /// No description provided for @pluginFeatureSpecFeatureNodeTemplateQueryListInvalid.
  ///
  /// In zh, this message translates to:
  /// **'功能节点 {id} 的 template 不对（支持 queryList / filterAction / webview / guidePage / externalLink）'**
  String pluginFeatureSpecFeatureNodeTemplateQueryListInvalid(String id);

  /// No description provided for @pluginFeatureSpecFeatureNodeConfigMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'功能节点 {id} 的 config 必须是 JSON 对象'**
  String pluginFeatureSpecFeatureNodeConfigMustBeObject(String id);

  /// No description provided for @pluginFeatureSpecNodeUrlInvalidWrapper.
  ///
  /// In zh, this message translates to:
  /// **'功能节点 {id} 的 {urlError}'**
  String pluginFeatureSpecNodeUrlInvalidWrapper(String id, String urlError);

  /// No description provided for @pluginFeatureSpecFeatureSectionJSONMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'功能分组必须是 JSON 对象'**
  String get pluginFeatureSpecFeatureSectionJSONMustBeObject;

  /// No description provided for @pluginFeatureSpecFeatureSectionIdMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能分组缺少 id'**
  String get pluginFeatureSpecFeatureSectionIdMissing;

  /// No description provided for @pluginFeatureSpecFeatureSectionTitleMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能分组 {id} 缺少 title'**
  String pluginFeatureSpecFeatureSectionTitleMissing(String id);

  /// No description provided for @pluginFeatureSpecFeatureSectionNodesMissing.
  ///
  /// In zh, this message translates to:
  /// **'功能分组 {id} 缺少 nodes 数组'**
  String pluginFeatureSpecFeatureSectionNodesMissing(String id);

  /// No description provided for @pluginFeatureSpecFeatureSectionParsedNodeDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'功能分组 {sectionId} 中存在重复节点 id：{nodeId}'**
  String pluginFeatureSpecFeatureSectionParsedNodeDuplicate(
    String sectionId,
    String nodeId,
  );

  /// No description provided for @pluginFeatureSpecFeatureSectionNodesRequired.
  ///
  /// In zh, this message translates to:
  /// **'功能分组 {id} 的 nodes 不能为空'**
  String pluginFeatureSpecFeatureSectionNodesRequired(String id);

  /// No description provided for @homeworkDriverChaoxingLabel.
  ///
  /// In zh, this message translates to:
  /// **'超星学习通'**
  String get homeworkDriverChaoxingLabel;

  /// No description provided for @homeworkDriverItyxbLabel.
  ///
  /// In zh, this message translates to:
  /// **'传智教育'**
  String get homeworkDriverItyxbLabel;

  /// No description provided for @homeworkDriverDeclarativeLabel.
  ///
  /// In zh, this message translates to:
  /// **'声明式 HTTP'**
  String get homeworkDriverDeclarativeLabel;

  /// No description provided for @homeworkDriverJsLabel.
  ///
  /// In zh, this message translates to:
  /// **'JS 脚本沙箱'**
  String get homeworkDriverJsLabel;

  /// No description provided for @homeworkDefaultLoginHint.
  ///
  /// In zh, this message translates to:
  /// **'登录后点击「登录完成」即可同步作业。'**
  String get homeworkDefaultLoginHint;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderMissing.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件缺少配置块'**
  String get pluginHomeworkSpecHomeworkProviderMissing;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderDriverChaoxingInvalid.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商 driver 不对（仅支持 chaoxing / ityxb / declarative / js）'**
  String get pluginHomeworkSpecHomeworkProviderDriverChaoxingInvalid;

  /// No description provided for @pluginHomeworkSpecBuiltInDriverIdMismatch.
  ///
  /// In zh, this message translates to:
  /// **'内置作业驱动的平台标识必须是 {defaultId}'**
  String pluginHomeworkSpecBuiltInDriverIdMismatch(String defaultId);

  /// No description provided for @pluginHomeworkSpecHomeworkProviderIdMissing.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件缺少 id'**
  String get pluginHomeworkSpecHomeworkProviderIdMissing;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderIdInvalid.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商 id 不对：{id}'**
  String pluginHomeworkSpecHomeworkProviderIdInvalid(String id);

  /// No description provided for @pluginHomeworkSpecHomeworkProviderIdConflict.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商 id 与系统保留标识冲突：{id}'**
  String pluginHomeworkSpecHomeworkProviderIdConflict(String id);

  /// No description provided for @pluginHomeworkSpecReservedIdDriverMismatch.
  ///
  /// In zh, this message translates to:
  /// **'保留作业供应商 id \"{id}\" 仅允许对应内置驱动使用'**
  String pluginHomeworkSpecReservedIdDriverMismatch(String id);

  /// No description provided for @pluginHomeworkSpecHomeworkProviderIsEmptyMissing.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商 {value} 缺少有效名称（1–48 字）'**
  String pluginHomeworkSpecHomeworkProviderIsEmptyMissing(String value);

  /// No description provided for @pluginHomeworkSpecHomeworkProviderLoginUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件 loginUrl 必须是有效的 https:// 链接'**
  String get pluginHomeworkSpecHomeworkProviderLoginUrlInvalidHttpsUrl;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderCoursesEndpointInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件 coursesEndpoint 必须是有效的 https:// 链接'**
  String get pluginHomeworkSpecHomeworkProviderCoursesEndpointInvalidHttpsUrl;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderCourseTasksEndpointInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件 courseTasksEndpoint 必须是有效的 https:// 链接'**
  String
  get pluginHomeworkSpecHomeworkProviderCourseTasksEndpointInvalidHttpsUrl;

  /// No description provided for @pluginHomeworkSpecHttpMethodUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件 httpMethod 仅支持 GET 或 POST'**
  String get pluginHomeworkSpecHttpMethodUnsupported;

  /// No description provided for @pluginHomeworkSpecTasksHttpMethodUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'作业供应商插件 tasksHttpMethod 仅支持 GET 或 POST'**
  String get pluginHomeworkSpecTasksHttpMethodUnsupported;

  /// No description provided for @pluginHomeworkSpecHomeworkProviderJsJsScriptRequired.
  ///
  /// In zh, this message translates to:
  /// **'js 驱动的作业供应商插件必须提供 jsScript'**
  String get pluginHomeworkSpecHomeworkProviderJsJsScriptRequired;

  /// No description provided for @homeworkDeclarativeLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录{platformName}'**
  String homeworkDeclarativeLoginTitle(String platformName);

  /// No description provided for @homeworkUnnamedCourse.
  ///
  /// In zh, this message translates to:
  /// **'未命名课程'**
  String get homeworkUnnamedCourse;

  /// No description provided for @homeworkUnnamedTask.
  ///
  /// In zh, this message translates to:
  /// **'未命名任务'**
  String get homeworkUnnamedTask;

  /// No description provided for @homeworkJsLoginTitle.
  ///
  /// In zh, this message translates to:
  /// **'登录{platformName}'**
  String homeworkJsLoginTitle(String platformName);

  /// No description provided for @pluginTimetableSpecPeriodTimeJSONMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'节次时刻项必须是 JSON 对象'**
  String get pluginTimetableSpecPeriodTimeJSONMustBeObject;

  /// No description provided for @pluginTimetableSpecPeriodTimePeriodInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'节次编号 period 必须是 >= 1 的整数'**
  String get pluginTimetableSpecPeriodTimePeriodInvalidRange;

  /// No description provided for @pluginTimetableSpecPeriodInvalidTimeFormat.
  ///
  /// In zh, this message translates to:
  /// **'第 {period} 节起止时间格式必须是 HH:mm（当前：{startTime}–{endTime}）'**
  String pluginTimetableSpecPeriodInvalidTimeFormat(
    int period,
    String startTime,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecPeriodInvalidTimeRange.
  ///
  /// In zh, this message translates to:
  /// **'第 {period} 节开始时间 {startTime} 必须早于结束时间 {endTime}'**
  String pluginTimetableSpecPeriodInvalidTimeRange(
    int period,
    String startTime,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecCourseJSONMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'课程项必须是 JSON 对象'**
  String get pluginTimetableSpecCourseJSONMustBeObject;

  /// No description provided for @pluginTimetableSpecJsonMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'课表载荷必须是 JSON 对象'**
  String get pluginTimetableSpecJsonMustBeObject;

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesMustBeMap.
  ///
  /// In zh, this message translates to:
  /// **'explicitWeekDates 必须是周次映射对象'**
  String get pluginTimetableSpecExplicitWeekDatesMustBeMap;

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesInvalid.
  ///
  /// In zh, this message translates to:
  /// **'explicitWeekDates 存在不符合要求周次或日期数组'**
  String get pluginTimetableSpecExplicitWeekDatesInvalid;

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesDateMustBeString.
  ///
  /// In zh, this message translates to:
  /// **'explicitWeekDates 日期必须是字符串'**
  String get pluginTimetableSpecExplicitWeekDatesDateMustBeString;

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesInvalidDateFormat.
  ///
  /// In zh, this message translates to:
  /// **'explicitWeekDates 包含不符合要求日期格式：{value}'**
  String pluginTimetableSpecExplicitWeekDatesInvalidDateFormat(String value);

  /// No description provided for @pluginTimetableSpecSectionTimesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'sectionTimes 必须是数组'**
  String get pluginTimetableSpecSectionTimesMustBeArray;

  /// No description provided for @pluginTimetableSpecCoursesMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'courses 必须是数组'**
  String get pluginTimetableSpecCoursesMustBeArray;

  /// No description provided for @pluginTimetableSpecSemesterIdMissing.
  ///
  /// In zh, this message translates to:
  /// **'缺少学期标识 semesterId'**
  String get pluginTimetableSpecSemesterIdMissing;

  /// No description provided for @pluginTimetableSpecPayloadMaxWeekInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'maxWeek 必须在 1..60 之间（当前：{maxWeek}）'**
  String pluginTimetableSpecPayloadMaxWeekInvalidRange(int maxWeek);

  /// No description provided for @pluginTimetableCoursesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'课程列表为空'**
  String get pluginTimetableCoursesEmpty;

  /// No description provided for @pluginTimetableSpecSemesterStartMondayMustBeMonday.
  ///
  /// In zh, this message translates to:
  /// **'semesterStartMonday ({semesterStartMonday}) 必须是周一'**
  String pluginTimetableSpecSemesterStartMondayMustBeMonday(
    String semesterStartMonday,
  );

  /// No description provided for @pluginTimetableSpecSemesterStartMondayYYYYDDInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'semesterStartMonday 格式不对（应为 YYYY-MM-DD）：{semesterStartMonday}'**
  String pluginTimetableSpecSemesterStartMondayYYYYDDInvalidFormat(
    String semesterStartMonday,
  );

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesWeekOutOfRange.
  ///
  /// In zh, this message translates to:
  /// **'explicitWeekDates 包含超出 1..{maxWeek} 的周次：{week}'**
  String pluginTimetableSpecExplicitWeekDatesWeekOutOfRange(
    int maxWeek,
    int week,
  );

  /// No description provided for @pluginTimetableSpecExplicitWeekDatesWeekMustBeMonday.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周 explicitWeekDates 必须是周一至周日连续 7 天'**
  String pluginTimetableSpecExplicitWeekDatesWeekMustBeMonday(int week);

  /// No description provided for @pluginTimetableSpecSectionTimesPeriodInvalid.
  ///
  /// In zh, this message translates to:
  /// **'sectionTimes 存在不符合要求节次或起止时间（period={period}, {startTime}-{endTime}）'**
  String pluginTimetableSpecSectionTimesPeriodInvalid(
    int period,
    String startTime,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecSectionTimesPeriodDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'sectionTimes 第 {period} 节存在重复且冲突的时刻定义'**
  String pluginTimetableSpecSectionTimesPeriodDuplicate(int period);

  /// No description provided for @pluginTimetableSpecCourseIMissing.
  ///
  /// In zh, this message translates to:
  /// **'第 {value} 门课程缺少课程名称 name'**
  String pluginTimetableSpecCourseIMissing(int value);

  /// No description provided for @pluginTimetableSpecCourseDayOfWeekInvalid.
  ///
  /// In zh, this message translates to:
  /// **'课程「{name}」dayOfWeek={value} 不符合要求（必须为 1..7）'**
  String pluginTimetableSpecCourseDayOfWeekInvalid(String name, int value);

  /// No description provided for @pluginTimetableSpecCoursePeriodsRequired.
  ///
  /// In zh, this message translates to:
  /// **'课程「{name}」periods 不能为空且必须全部为正整数'**
  String pluginTimetableSpecCoursePeriodsRequired(String name);

  /// No description provided for @pluginTimetableSpecCourseStartTimeInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'课程「{name}」startTime 格式不对（必须为 HH:mm）：{startTime}'**
  String pluginTimetableSpecCourseStartTimeInvalidFormat(
    String name,
    String startTime,
  );

  /// No description provided for @pluginTimetableSpecCourseEndTimeInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'课程「{name}」endTime 格式不对（必须为 HH:mm）：{endTime}'**
  String pluginTimetableSpecCourseEndTimeInvalidFormat(
    String name,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecCourseInvalidTimeRange.
  ///
  /// In zh, this message translates to:
  /// **'课程「{name}」开始时间 {startTime} 必须早于结束时间 {endTime}'**
  String pluginTimetableSpecCourseInvalidTimeRange(
    String name,
    String startTime,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecSemesterStartMondayMissing.
  ///
  /// In zh, this message translates to:
  /// **'缺少开学周一日期（semesterStartMonday）或完整周历日期'**
  String get pluginTimetableSpecSemesterStartMondayMissing;

  /// No description provided for @pluginTimetableSpecSortedMissingMissing.
  ///
  /// In zh, this message translates to:
  /// **'第 {value} 节缺少作息起止时间'**
  String pluginTimetableSpecSortedMissingMissing(String value);

  /// No description provided for @pluginTimetableSpecSectionTimesMissing.
  ///
  /// In zh, this message translates to:
  /// **'缺少节次作息时刻表（sectionTimes）'**
  String get pluginTimetableSpecSectionTimesMissing;

  /// No description provided for @pluginTimetableSpecMaxWeekInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'maxWeek 必须在 1..60 之间'**
  String get pluginTimetableSpecMaxWeekInvalidRange;

  /// No description provided for @pluginTimetableSpecSemesterStartMondayInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'semesterStartMonday 格式不对：{semesterStartMonday}'**
  String pluginTimetableSpecSemesterStartMondayInvalidFormat(
    String semesterStartMonday,
  );

  /// No description provided for @pluginTimetableSpecStaticSemesterStartMondayMissing.
  ///
  /// In zh, this message translates to:
  /// **'未配置开学周一日期（semesterStartMonday）或内置周历源'**
  String get pluginTimetableSpecStaticSemesterStartMondayMissing;

  /// No description provided for @pluginTimetableSpecSectionTimeRangeInvalid.
  ///
  /// In zh, this message translates to:
  /// **'sectionTimes 第 {period} 节起止时刻不符合要求：{startTime}-{endTime}'**
  String pluginTimetableSpecSectionTimeRangeInvalid(
    int period,
    String startTime,
    String endTime,
  );

  /// No description provided for @pluginTimetableSpecStaticSectionTimesMissing.
  ///
  /// In zh, this message translates to:
  /// **'未配置节次作息时刻表（sectionTimes）'**
  String get pluginTimetableSpecStaticSectionTimesMissing;

  /// No description provided for @pluginTimetableWeekListCompact.
  ///
  /// In zh, this message translates to:
  /// **'{value}周'**
  String pluginTimetableWeekListCompact(String value);

  /// No description provided for @pluginTimetableNoticeBellDefaultName.
  ///
  /// In zh, this message translates to:
  /// **'通知公告'**
  String get pluginTimetableNoticeBellDefaultName;

  /// No description provided for @pluginTimetableSpecNoticeBellMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'noticeBell 必须是 JSON 对象'**
  String get pluginTimetableSpecNoticeBellMustBeObject;

  /// No description provided for @pluginTimetableSpecNoticeBellDriverQiangzhiNoticeInvalid.
  ///
  /// In zh, this message translates to:
  /// **'noticeBell.driver 不对（仅支持 qiangzhi_notice / declarative）'**
  String get pluginTimetableSpecNoticeBellDriverQiangzhiNoticeInvalid;

  /// No description provided for @pluginTimetableSpecNoticeBellEndpointApiBaseUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'noticeBell.endpoint 必须是有效的 https:// 链接（或配合 apiBaseUrl 的绝对路径）'**
  String get pluginTimetableSpecNoticeBellEndpointApiBaseUrlInvalidHttpsUrl;

  /// No description provided for @pluginTimetableSpecJsonContributesTimetableMustBeObject.
  ///
  /// In zh, this message translates to:
  /// **'课表配置 contributes.timetable 必须是 JSON 对象'**
  String get pluginTimetableSpecJsonContributesTimetableMustBeObject;

  /// No description provided for @pluginTimetableSpecTimetableDriverQiangzhiAppInvalid.
  ///
  /// In zh, this message translates to:
  /// **'timetable.driver 不对（支持 qiangzhi_app / zfsoft_new / shuwei / aischedule_js / declarative / static）'**
  String get pluginTimetableSpecTimetableDriverQiangzhiAppInvalid;

  /// No description provided for @pluginTimetableSpecTimetableSchoolNameMissing.
  ///
  /// In zh, this message translates to:
  /// **'timetable 缺少 schoolName（院校名称）'**
  String get pluginTimetableSpecTimetableSchoolNameMissing;

  /// No description provided for @pluginTimetableSpecTimetableWebLoginUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'timetable.webLoginUrl 必须是有效的 https:// 链接'**
  String get pluginTimetableSpecTimetableWebLoginUrlInvalidHttpsUrl;

  /// No description provided for @pluginTimetableSpecTimetableApiBaseUrlInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'timetable.apiBaseUrl 必须是有效的 https:// 链接'**
  String get pluginTimetableSpecTimetableApiBaseUrlInvalidHttpsUrl;

  /// No description provided for @pluginTimetableSpecTimetableEndpointInvalidHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'timetable.endpoint 必须是有效的 https:// 链接'**
  String get pluginTimetableSpecTimetableEndpointInvalidHttpsUrl;

  /// No description provided for @pluginTimetableSpecTimetableAllowedHostsInvalid.
  ///
  /// In zh, this message translates to:
  /// **'timetable.allowedHosts 包含不在白名单里的域名：{host}'**
  String pluginTimetableSpecTimetableAllowedHostsInvalid(String host);

  /// No description provided for @pluginTimetableSpecSemesterStartMondayTimetableMustBeMonday.
  ///
  /// In zh, this message translates to:
  /// **'timetable.semesterStartMonday ({value}) 必须是周一'**
  String pluginTimetableSpecSemesterStartMondayTimetableMustBeMonday(
    String value,
  );

  /// No description provided for @pluginTimetableSpecSemesterStartMondayTimetableYYYYInvalidFormat.
  ///
  /// In zh, this message translates to:
  /// **'timetable.semesterStartMonday 格式不对（必须为 YYYY-MM-DD）：{value}'**
  String pluginTimetableSpecSemesterStartMondayTimetableYYYYInvalidFormat(
    String value,
  );

  /// No description provided for @pluginTimetableSpecTimetableMaxWeekInvalidRange.
  ///
  /// In zh, this message translates to:
  /// **'timetable.maxWeek 必须在 1..60 之间'**
  String get pluginTimetableSpecTimetableMaxWeekInvalidRange;

  /// No description provided for @pluginTimetableSpecSectionTimesTimetableMustBeArray.
  ///
  /// In zh, this message translates to:
  /// **'timetable.sectionTimes 必须是数组'**
  String get pluginTimetableSpecSectionTimesTimetableMustBeArray;

  /// No description provided for @pluginTimetableSpecTimetableStaticDataErrorsInvalid.
  ///
  /// In zh, this message translates to:
  /// **'timetable.staticData 校验失败：{value}'**
  String pluginTimetableSpecTimetableStaticDataErrorsInvalid(String value);

  /// No description provided for @aiSharedImportTitle.
  ///
  /// In zh, this message translates to:
  /// **'系统分享内容'**
  String get aiSharedImportTitle;

  /// No description provided for @aiSharedImportTextTitle.
  ///
  /// In zh, this message translates to:
  /// **'文字内容'**
  String get aiSharedImportTextTitle;

  /// No description provided for @aiSharedImportFilesTitle.
  ///
  /// In zh, this message translates to:
  /// **'文件列表'**
  String get aiSharedImportFilesTitle;

  /// No description provided for @aiSharedImportPreparing.
  ///
  /// In zh, this message translates to:
  /// **'正在解析文件，完成后即可发送'**
  String get aiSharedImportPreparing;

  /// No description provided for @aiSharedImportSendHint.
  ///
  /// In zh, this message translates to:
  /// **'确认内容与文件后，点击发送按钮'**
  String get aiSharedImportSendHint;

  /// No description provided for @aiSharedImportReady.
  ///
  /// In zh, this message translates to:
  /// **'已就绪'**
  String get aiSharedImportReady;

  /// No description provided for @aiSharedImportImporting.
  ///
  /// In zh, this message translates to:
  /// **'解析中…'**
  String get aiSharedImportImporting;

  /// No description provided for @aiSharedImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法导入'**
  String get aiSharedImportFailed;

  /// No description provided for @aiSharedImportCopyFailed.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个文件接收失败'**
  String aiSharedImportCopyFailed(int count);

  /// No description provided for @aiSharedImportTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个文件超过大小限制'**
  String aiSharedImportTooLarge(int count);

  /// No description provided for @aiSharedImportExcess.
  ///
  /// In zh, this message translates to:
  /// **'超出单次最多 {limit} 个文件的限制，已忽略 {count} 个'**
  String aiSharedImportExcess(int count, int limit);

  /// No description provided for @homeworkHiddenTaskToast.
  ///
  /// In zh, this message translates to:
  /// **'已隐藏此作业，可在「已隐藏作业」中恢复'**
  String get homeworkHiddenTaskToast;

  /// No description provided for @homeworkHiddenCourseToast.
  ///
  /// In zh, this message translates to:
  /// **'已隐藏该课程作业，可在「已隐藏作业」中恢复'**
  String get homeworkHiddenCourseToast;

  /// No description provided for @homeworkHideTaskAction.
  ///
  /// In zh, this message translates to:
  /// **'隐藏此作业'**
  String get homeworkHideTaskAction;

  /// No description provided for @homeworkHideCourseAction.
  ///
  /// In zh, this message translates to:
  /// **'隐藏该课程作业'**
  String get homeworkHideCourseAction;

  /// No description provided for @homeworkHiddenManageAction.
  ///
  /// In zh, this message translates to:
  /// **'已隐藏作业'**
  String get homeworkHiddenManageAction;

  /// No description provided for @homeworkHiddenRestoredToast.
  ///
  /// In zh, this message translates to:
  /// **'已恢复显示'**
  String get homeworkHiddenRestoredToast;

  /// No description provided for @homeworkHiddenActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试'**
  String get homeworkHiddenActionFailed;

  /// No description provided for @homeworkHiddenManageTitle.
  ///
  /// In zh, this message translates to:
  /// **'已隐藏作业'**
  String get homeworkHiddenManageTitle;

  /// No description provided for @homeworkHiddenEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有已隐藏的作业'**
  String get homeworkHiddenEmpty;

  /// No description provided for @homeworkHiddenCourseMetaTemplate.
  ///
  /// In zh, this message translates to:
  /// **'整门课程 · {platform} · {course}'**
  String homeworkHiddenCourseMetaTemplate(String platform, String course);

  /// No description provided for @homeworkHiddenTaskMetaTemplate.
  ///
  /// In zh, this message translates to:
  /// **'单个作业 · {platform} · {course}'**
  String homeworkHiddenTaskMetaTemplate(String platform, String course);

  /// No description provided for @homeworkHiddenBadge.
  ///
  /// In zh, this message translates to:
  /// **'已隐藏'**
  String get homeworkHiddenBadge;

  /// No description provided for @homeworkHiddenRestoreAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复显示'**
  String get homeworkHiddenRestoreAction;

  /// No description provided for @accountPluginDataSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'{name}作业同步'**
  String accountPluginDataSyncTitle(String name);

  /// No description provided for @accountPluginSyncCoursesTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{count} 门课程'**
  String accountPluginSyncCoursesTemplate(int count);

  /// No description provided for @accountPluginSyncFailed.
  ///
  /// In zh, this message translates to:
  /// **'同步失败，可重试'**
  String get accountPluginSyncFailed;

  /// No description provided for @accountPluginSyncUpdateFailedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}作业同步失败，请重试'**
  String accountPluginSyncUpdateFailedTemplate(String name);

  /// No description provided for @accountPluginSyncUpdatedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{name}作业已同步'**
  String accountPluginSyncUpdatedTemplate(String name);

  /// No description provided for @settingsAppearanceColorPreview.
  ///
  /// In zh, this message translates to:
  /// **'当前颜色预览'**
  String get settingsAppearanceColorPreview;

  /// No description provided for @settingsSchoolSyncTitle.
  ///
  /// In zh, this message translates to:
  /// **'教务数据同步'**
  String get settingsSchoolSyncTitle;

  /// No description provided for @settingsSyncFrequencySaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'更新频率保存失败，请重试'**
  String get settingsSyncFrequencySaveFailed;

  /// No description provided for @settingsSyncFrequencyTitle.
  ///
  /// In zh, this message translates to:
  /// **'课表自动更新频率'**
  String get settingsSyncFrequencyTitle;

  /// No description provided for @settingsSyncFrequencyUpdatedTemplate.
  ///
  /// In zh, this message translates to:
  /// **'课表自动更新已设为：{label}'**
  String settingsSyncFrequencyUpdatedTemplate(String label);

  /// No description provided for @settingsSyncIntervalEveryOpen.
  ///
  /// In zh, this message translates to:
  /// **'每次打开应用'**
  String get settingsSyncIntervalEveryOpen;

  /// No description provided for @settingsSyncIntervalEveryOpenSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'进入前台时自动检查更新'**
  String get settingsSyncIntervalEveryOpenSubtitle;

  /// No description provided for @settingsSyncIntervalHoursSubtitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'距离上次同步超过 {hours} 小时后自动更新'**
  String settingsSyncIntervalHoursSubtitleTemplate(int hours);

  /// No description provided for @settingsSyncIntervalHoursTemplate.
  ///
  /// In zh, this message translates to:
  /// **'每 {hours} 小时'**
  String settingsSyncIntervalHoursTemplate(int hours);

  /// No description provided for @settingsSyncIntervalManualSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'不自动同步，仅在你点击同步按钮时更新'**
  String get settingsSyncIntervalManualSubtitle;

  /// No description provided for @settingsSyncIntervalThreeHoursSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'平衡课表时效与电量的推荐间隔'**
  String get settingsSyncIntervalThreeHoursSubtitle;

  /// No description provided for @reminderDisplaySectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'提醒展示'**
  String get reminderDisplaySectionTitle;

  /// 第三方声明 Sheet 顶部说明块
  ///
  /// In zh, this message translates to:
  /// **'以下为本应用使用的主要第三方组件与许可范围；完整清单随安装包由系统许可登记表提供。'**
  String get settingsAboutThirdPartyNote;

  /// No description provided for @featureEntryExam.
  ///
  /// In zh, this message translates to:
  /// **'考试安排'**
  String get featureEntryExam;

  /// No description provided for @featureEntryLevelExam.
  ///
  /// In zh, this message translates to:
  /// **'等级考试'**
  String get featureEntryLevelExam;

  /// No description provided for @featureEntryResitRelearn.
  ///
  /// In zh, this message translates to:
  /// **'重修查询'**
  String get featureEntryResitRelearn;

  /// No description provided for @featureEntryGradeRanking.
  ///
  /// In zh, this message translates to:
  /// **'成绩排名与加分'**
  String get featureEntryGradeRanking;

  /// No description provided for @featureRestoreFailed.
  ///
  /// In zh, this message translates to:
  /// **'数据恢复失败，请重试'**
  String get featureRestoreFailed;

  /// No description provided for @featureRefreshAction.
  ///
  /// In zh, this message translates to:
  /// **'同步数据'**
  String get featureRefreshAction;

  /// No description provided for @featureSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索关键词'**
  String get featureSearchHint;

  /// No description provided for @featureSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的结果'**
  String get featureSearchEmpty;

  /// No description provided for @featureCountTemplate.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 条'**
  String featureCountTemplate(int count);

  /// No description provided for @featureDetailLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'详情加载失败，请重试'**
  String get featureDetailLoadFailed;

  /// No description provided for @featureDetailEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无明细数据'**
  String get featureDetailEmpty;

  /// No description provided for @examScheduleReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'考试安排读取失败，请重试'**
  String get examScheduleReadFailed;

  /// No description provided for @examScheduleEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无考试安排'**
  String get examScheduleEmpty;

  /// No description provided for @examScheduleSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索课程名、考场或时间'**
  String get examScheduleSearchHint;

  /// No description provided for @examFieldPlace.
  ///
  /// In zh, this message translates to:
  /// **'考试地点'**
  String get examFieldPlace;

  /// No description provided for @examFieldTime.
  ///
  /// In zh, this message translates to:
  /// **'考试时间'**
  String get examFieldTime;

  /// No description provided for @examFieldTeacher.
  ///
  /// In zh, this message translates to:
  /// **'任课教师'**
  String get examFieldTeacher;

  /// No description provided for @levelExamScoresTab.
  ///
  /// In zh, this message translates to:
  /// **'考试成绩'**
  String get levelExamScoresTab;

  /// No description provided for @levelExamAppsTab.
  ///
  /// In zh, this message translates to:
  /// **'我的报名'**
  String get levelExamAppsTab;

  /// No description provided for @levelExamScoresReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'等级考试成绩读取失败，请重试'**
  String get levelExamScoresReadFailed;

  /// No description provided for @levelExamAppsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'等级考试报名记录读取失败，请重试'**
  String get levelExamAppsReadFailed;

  /// No description provided for @levelExamScoresEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无等级考试成绩'**
  String get levelExamScoresEmpty;

  /// No description provided for @levelExamAppsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无等级考试报名记录'**
  String get levelExamAppsEmpty;

  /// No description provided for @levelExamSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索考试名称、等级或准考证号'**
  String get levelExamSearchHint;

  /// No description provided for @levelExamFieldOverall.
  ///
  /// In zh, this message translates to:
  /// **'总成绩'**
  String get levelExamFieldOverall;

  /// No description provided for @levelExamFieldWritten.
  ///
  /// In zh, this message translates to:
  /// **'笔试成绩'**
  String get levelExamFieldWritten;

  /// No description provided for @levelExamFieldPractice.
  ///
  /// In zh, this message translates to:
  /// **'机试成绩'**
  String get levelExamFieldPractice;

  /// No description provided for @levelExamFieldDate.
  ///
  /// In zh, this message translates to:
  /// **'考试时间'**
  String get levelExamFieldDate;

  /// No description provided for @levelExamFieldTicket.
  ///
  /// In zh, this message translates to:
  /// **'准考证号'**
  String get levelExamFieldTicket;

  /// No description provided for @levelExamFieldDeadline.
  ///
  /// In zh, this message translates to:
  /// **'截止时间'**
  String get levelExamFieldDeadline;

  /// No description provided for @levelExamFieldStatus.
  ///
  /// In zh, this message translates to:
  /// **'审核状态'**
  String get levelExamFieldStatus;

  /// No description provided for @levelExamDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'等级考试成绩详情'**
  String get levelExamDetailTitle;

  /// No description provided for @relearnReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'重修信息读取失败，请重试'**
  String get relearnReadFailed;

  /// No description provided for @relearnEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无重修记录'**
  String get relearnEmpty;

  /// No description provided for @relearnFieldSemester.
  ///
  /// In zh, this message translates to:
  /// **'学年学期'**
  String get relearnFieldSemester;

  /// No description provided for @relearnFieldOpenSemester.
  ///
  /// In zh, this message translates to:
  /// **'开课学期'**
  String get relearnFieldOpenSemester;

  /// No description provided for @relearnFieldHours.
  ///
  /// In zh, this message translates to:
  /// **'学时'**
  String get relearnFieldHours;

  /// No description provided for @relearnFieldBestScore.
  ///
  /// In zh, this message translates to:
  /// **'最好成绩'**
  String get relearnFieldBestScore;

  /// No description provided for @relearnFieldEnrolled.
  ///
  /// In zh, this message translates to:
  /// **'是否报名'**
  String get relearnFieldEnrolled;

  /// No description provided for @relearnFieldPaid.
  ///
  /// In zh, this message translates to:
  /// **'是否缴费'**
  String get relearnFieldPaid;

  /// No description provided for @relearnFieldSelected.
  ///
  /// In zh, this message translates to:
  /// **'是否选课'**
  String get relearnFieldSelected;

  /// No description provided for @gradeRankingDetailTab.
  ///
  /// In zh, this message translates to:
  /// **'成绩明细'**
  String get gradeRankingDetailTab;

  /// No description provided for @gradeRankingPointsTab.
  ///
  /// In zh, this message translates to:
  /// **'附加分'**
  String get gradeRankingPointsTab;

  /// No description provided for @gradeRankingReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'成绩排名明细读取失败，请重试'**
  String get gradeRankingReadFailed;

  /// No description provided for @gradeRankingPointsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'附加分读取失败，请重试'**
  String get gradeRankingPointsReadFailed;

  /// No description provided for @gradeRankingEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无排名明细'**
  String get gradeRankingEmpty;

  /// No description provided for @gradeRankingPointsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无附加分记录'**
  String get gradeRankingPointsEmpty;

  /// No description provided for @gradeRankingSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索课程名称或编号'**
  String get gradeRankingSearchHint;

  /// No description provided for @gradeRankingFieldFirstScore.
  ///
  /// In zh, this message translates to:
  /// **'首次成绩'**
  String get gradeRankingFieldFirstScore;

  /// No description provided for @gradeRankingFieldParticipates.
  ///
  /// In zh, this message translates to:
  /// **'是否参与'**
  String get gradeRankingFieldParticipates;

  /// No description provided for @gradeRankingFieldExempt.
  ///
  /// In zh, this message translates to:
  /// **'免修'**
  String get gradeRankingFieldExempt;

  /// No description provided for @gradeRankingFieldGroup.
  ///
  /// In zh, this message translates to:
  /// **'选课组'**
  String get gradeRankingFieldGroup;

  /// No description provided for @gradeRankingFieldEffectiveScore.
  ///
  /// In zh, this message translates to:
  /// **'参与计算分值'**
  String get gradeRankingFieldEffectiveScore;

  /// No description provided for @gradeRankingFieldRemark.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get gradeRankingFieldRemark;

  /// No description provided for @gradeRankingFieldPoints.
  ///
  /// In zh, this message translates to:
  /// **'附加分'**
  String get gradeRankingFieldPoints;

  /// No description provided for @gradeRankingDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'排名课程详情'**
  String get gradeRankingDetailTitle;

  /// No description provided for @featureEntryStudentStatus.
  ///
  /// In zh, this message translates to:
  /// **'学籍信息'**
  String get featureEntryStudentStatus;

  /// No description provided for @featureEntryStatusAlerts.
  ///
  /// In zh, this message translates to:
  /// **'预警与异动'**
  String get featureEntryStatusAlerts;

  /// No description provided for @studentRollReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'学籍信息读取失败，请重试'**
  String get studentRollReadFailed;

  /// No description provided for @studentRollEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无学籍信息'**
  String get studentRollEmpty;

  /// No description provided for @studentRollFieldId.
  ///
  /// In zh, this message translates to:
  /// **'学号'**
  String get studentRollFieldId;

  /// No description provided for @studentRollFieldName.
  ///
  /// In zh, this message translates to:
  /// **'姓名'**
  String get studentRollFieldName;

  /// No description provided for @studentRollFieldGender.
  ///
  /// In zh, this message translates to:
  /// **'性别'**
  String get studentRollFieldGender;

  /// No description provided for @studentRollFieldDepartment.
  ///
  /// In zh, this message translates to:
  /// **'院系'**
  String get studentRollFieldDepartment;

  /// No description provided for @studentRollFieldMajor.
  ///
  /// In zh, this message translates to:
  /// **'专业'**
  String get studentRollFieldMajor;

  /// No description provided for @studentRollFieldClass.
  ///
  /// In zh, this message translates to:
  /// **'班级'**
  String get studentRollFieldClass;

  /// No description provided for @studentRollFieldEthnicity.
  ///
  /// In zh, this message translates to:
  /// **'民族'**
  String get studentRollFieldEthnicity;

  /// No description provided for @studentRollFieldBirthday.
  ///
  /// In zh, this message translates to:
  /// **'出生日期'**
  String get studentRollFieldBirthday;

  /// No description provided for @studentRollFieldIdNumber.
  ///
  /// In zh, this message translates to:
  /// **'身份证件号'**
  String get studentRollFieldIdNumber;

  /// No description provided for @studentRollRevealSensitiveHint.
  ///
  /// In zh, this message translates to:
  /// **'点击显示完整证件号'**
  String get studentRollRevealSensitiveHint;

  /// No description provided for @studentRollHideSensitiveHint.
  ///
  /// In zh, this message translates to:
  /// **'点击隐藏证件号'**
  String get studentRollHideSensitiveHint;

  /// No description provided for @statusAlertsWarningsTab.
  ///
  /// In zh, this message translates to:
  /// **'学籍预警'**
  String get statusAlertsWarningsTab;

  /// No description provided for @statusAlertsAlienationsTab.
  ///
  /// In zh, this message translates to:
  /// **'学籍异动'**
  String get statusAlertsAlienationsTab;

  /// No description provided for @statusWarningsScopeCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前预警'**
  String get statusWarningsScopeCurrent;

  /// No description provided for @statusWarningsScopeAll.
  ///
  /// In zh, this message translates to:
  /// **'全部预警'**
  String get statusWarningsScopeAll;

  /// No description provided for @statusWarningsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'学籍预警读取失败，请重试'**
  String get statusWarningsReadFailed;

  /// No description provided for @statusWarningsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无学籍预警'**
  String get statusWarningsEmpty;

  /// No description provided for @statusWarningFieldMajor.
  ///
  /// In zh, this message translates to:
  /// **'上课专业'**
  String get statusWarningFieldMajor;

  /// No description provided for @statusWarningFieldResult.
  ///
  /// In zh, this message translates to:
  /// **'处理结果'**
  String get statusWarningFieldResult;

  /// No description provided for @statusWarningFieldTime.
  ///
  /// In zh, this message translates to:
  /// **'预警时间'**
  String get statusWarningFieldTime;

  /// No description provided for @statusWarningFieldName.
  ///
  /// In zh, this message translates to:
  /// **'预警名称'**
  String get statusWarningFieldName;

  /// No description provided for @statusWarningDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'学籍预警详情'**
  String get statusWarningDetailTitle;

  /// No description provided for @statusAlienationsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'学籍异动读取失败，请重试'**
  String get statusAlienationsReadFailed;

  /// No description provided for @statusAlienationsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无学籍异动记录'**
  String get statusAlienationsEmpty;

  /// No description provided for @statusAlienationFieldType.
  ///
  /// In zh, this message translates to:
  /// **'异动类别'**
  String get statusAlienationFieldType;

  /// No description provided for @statusAlienationFieldState.
  ///
  /// In zh, this message translates to:
  /// **'审核状态'**
  String get statusAlienationFieldState;

  /// No description provided for @statusAlienationFieldReason.
  ///
  /// In zh, this message translates to:
  /// **'异动原因'**
  String get statusAlienationFieldReason;

  /// No description provided for @statusAlienationFieldNewAcademy.
  ///
  /// In zh, this message translates to:
  /// **'新学院'**
  String get statusAlienationFieldNewAcademy;

  /// No description provided for @statusAlienationFieldNewMajor.
  ///
  /// In zh, this message translates to:
  /// **'新专业'**
  String get statusAlienationFieldNewMajor;

  /// No description provided for @statusAlienationFieldNewClass.
  ///
  /// In zh, this message translates to:
  /// **'新班级'**
  String get statusAlienationFieldNewClass;

  /// No description provided for @statusAlienationFieldNewStatus.
  ///
  /// In zh, this message translates to:
  /// **'新学籍'**
  String get statusAlienationFieldNewStatus;

  /// No description provided for @statusAlienationFieldNewInSchool.
  ///
  /// In zh, this message translates to:
  /// **'新在校状态'**
  String get statusAlienationFieldNewInSchool;

  /// No description provided for @statusAlienationFieldOldAcademy.
  ///
  /// In zh, this message translates to:
  /// **'原学院'**
  String get statusAlienationFieldOldAcademy;

  /// No description provided for @statusAlienationFieldOldMajor.
  ///
  /// In zh, this message translates to:
  /// **'原专业'**
  String get statusAlienationFieldOldMajor;

  /// No description provided for @statusAlienationFieldOldClass.
  ///
  /// In zh, this message translates to:
  /// **'原班级'**
  String get statusAlienationFieldOldClass;

  /// No description provided for @statusAlienationFieldOldStatus.
  ///
  /// In zh, this message translates to:
  /// **'原学籍'**
  String get statusAlienationFieldOldStatus;

  /// No description provided for @statusAlienationFieldOldInSchool.
  ///
  /// In zh, this message translates to:
  /// **'原在校状态'**
  String get statusAlienationFieldOldInSchool;

  /// No description provided for @statusAlienationDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'学籍异动详情'**
  String get statusAlienationDetailTitle;

  /// No description provided for @featureEntryCultivatePlan.
  ///
  /// In zh, this message translates to:
  /// **'培养方案'**
  String get featureEntryCultivatePlan;

  /// No description provided for @featureEntryAcademicProgress.
  ///
  /// In zh, this message translates to:
  /// **'学业进度'**
  String get featureEntryAcademicProgress;

  /// No description provided for @featureEntrySyllabus.
  ///
  /// In zh, this message translates to:
  /// **'教学进度'**
  String get featureEntrySyllabus;

  /// No description provided for @featureEntryTextbook.
  ///
  /// In zh, this message translates to:
  /// **'教材查询'**
  String get featureEntryTextbook;

  /// No description provided for @cultivateCoursesTab.
  ///
  /// In zh, this message translates to:
  /// **'课程设置总表'**
  String get cultivateCoursesTab;

  /// No description provided for @cultivateOverviewTab.
  ///
  /// In zh, this message translates to:
  /// **'培养目标与说明'**
  String get cultivateOverviewTab;

  /// No description provided for @cultivateCoursesReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'培养方案课程读取失败，请重试'**
  String get cultivateCoursesReadFailed;

  /// No description provided for @cultivateOverviewReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'培养目标与说明读取失败，请重试'**
  String get cultivateOverviewReadFailed;

  /// No description provided for @cultivateCoursesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无培养方案课程'**
  String get cultivateCoursesEmpty;

  /// No description provided for @cultivateOverviewEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无培养目标与说明'**
  String get cultivateOverviewEmpty;

  /// No description provided for @cultivateTargetTitle.
  ///
  /// In zh, this message translates to:
  /// **'培养目标'**
  String get cultivateTargetTitle;

  /// No description provided for @cultivateExplainTitle.
  ///
  /// In zh, this message translates to:
  /// **'详细说明'**
  String get cultivateExplainTitle;

  /// No description provided for @cultivateCourseDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'培养方案课程详情'**
  String get cultivateCourseDetailTitle;

  /// No description provided for @cultivateFieldTotalHours.
  ///
  /// In zh, this message translates to:
  /// **'总学时'**
  String get cultivateFieldTotalHours;

  /// No description provided for @cultivateFieldOpenSemester.
  ///
  /// In zh, this message translates to:
  /// **'开设学期'**
  String get cultivateFieldOpenSemester;

  /// No description provided for @cultivateHoursBreakdownTitle.
  ///
  /// In zh, this message translates to:
  /// **'学时分类'**
  String get cultivateHoursBreakdownTitle;

  /// No description provided for @academicProgressOverviewTab.
  ///
  /// In zh, this message translates to:
  /// **'学习完成情况'**
  String get academicProgressOverviewTab;

  /// No description provided for @academicProgressReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'学习完成情况读取失败，请重试'**
  String get academicProgressReadFailed;

  /// No description provided for @academicProgressEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无学习完成情况'**
  String get academicProgressEmpty;

  /// No description provided for @academicProgressAllCategories.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get academicProgressAllCategories;

  /// No description provided for @academicProgressEarnedCredits.
  ///
  /// In zh, this message translates to:
  /// **'已修学分'**
  String get academicProgressEarnedCredits;

  /// No description provided for @academicProgressInProgressCredits.
  ///
  /// In zh, this message translates to:
  /// **'正修读学分'**
  String get academicProgressInProgressCredits;

  /// No description provided for @syllabusReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'教学进度读取失败，请重试'**
  String get syllabusReadFailed;

  /// No description provided for @syllabusEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无教学进度'**
  String get syllabusEmpty;

  /// No description provided for @syllabusWeekTitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String syllabusWeekTitleTemplate(int week);

  /// No description provided for @textbookReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'教材信息读取失败，请重试'**
  String get textbookReadFailed;

  /// No description provided for @textbookEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无教材信息'**
  String get textbookEmpty;

  /// No description provided for @textbookSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索教材名、作者、出版社或 ISBN'**
  String get textbookSearchHint;

  /// No description provided for @textbookFilterCourse.
  ///
  /// In zh, this message translates to:
  /// **'课程'**
  String get textbookFilterCourse;

  /// No description provided for @textbookAllCourses.
  ///
  /// In zh, this message translates to:
  /// **'全部课程'**
  String get textbookAllCourses;

  /// No description provided for @textbookFieldAuthor.
  ///
  /// In zh, this message translates to:
  /// **'作者'**
  String get textbookFieldAuthor;

  /// No description provided for @textbookFieldPublisher.
  ///
  /// In zh, this message translates to:
  /// **'出版社'**
  String get textbookFieldPublisher;

  /// No description provided for @textbookFieldIsbn.
  ///
  /// In zh, this message translates to:
  /// **'ISBN 书号'**
  String get textbookFieldIsbn;

  /// No description provided for @textbookFieldEdition.
  ///
  /// In zh, this message translates to:
  /// **'版次'**
  String get textbookFieldEdition;

  /// No description provided for @textbookFieldUnitPrice.
  ///
  /// In zh, this message translates to:
  /// **'单价'**
  String get textbookFieldUnitPrice;

  /// No description provided for @textbookDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'教材详情'**
  String get textbookDetailTitle;

  /// No description provided for @featureEntryLabTimetable.
  ///
  /// In zh, this message translates to:
  /// **'实验课表'**
  String get featureEntryLabTimetable;

  /// No description provided for @featureEntryClassTimetable.
  ///
  /// In zh, this message translates to:
  /// **'班级课表'**
  String get featureEntryClassTimetable;

  /// No description provided for @featureEntryAnnouncement.
  ///
  /// In zh, this message translates to:
  /// **'教务公告'**
  String get featureEntryAnnouncement;

  /// No description provided for @featureWeekdayMon.
  ///
  /// In zh, this message translates to:
  /// **'周一'**
  String get featureWeekdayMon;

  /// No description provided for @featureWeekdayTue.
  ///
  /// In zh, this message translates to:
  /// **'周二'**
  String get featureWeekdayTue;

  /// No description provided for @featureWeekdayWed.
  ///
  /// In zh, this message translates to:
  /// **'周三'**
  String get featureWeekdayWed;

  /// No description provided for @featureWeekdayThu.
  ///
  /// In zh, this message translates to:
  /// **'周四'**
  String get featureWeekdayThu;

  /// No description provided for @featureWeekdayFri.
  ///
  /// In zh, this message translates to:
  /// **'周五'**
  String get featureWeekdayFri;

  /// No description provided for @featureWeekdaySat.
  ///
  /// In zh, this message translates to:
  /// **'周六'**
  String get featureWeekdaySat;

  /// No description provided for @featureWeekdaySun.
  ///
  /// In zh, this message translates to:
  /// **'周日'**
  String get featureWeekdaySun;

  /// No description provided for @featureWeekDefault.
  ///
  /// In zh, this message translates to:
  /// **'当前周'**
  String get featureWeekDefault;

  /// No description provided for @featureTimeModeFilter.
  ///
  /// In zh, this message translates to:
  /// **'时间模式'**
  String get featureTimeModeFilter;

  /// No description provided for @featureTimeModeDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认节次模式'**
  String get featureTimeModeDefault;

  /// No description provided for @featureWeekFilter.
  ///
  /// In zh, this message translates to:
  /// **'教学周'**
  String get featureWeekFilter;

  /// No description provided for @featureWeekOptionTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String featureWeekOptionTemplate(String week);

  /// No description provided for @featureFieldPeriods.
  ///
  /// In zh, this message translates to:
  /// **'节次'**
  String get featureFieldPeriods;

  /// No description provided for @featureFieldClassGroup.
  ///
  /// In zh, this message translates to:
  /// **'课堂/班级'**
  String get featureFieldClassGroup;

  /// No description provided for @featureFieldTimeSpan.
  ///
  /// In zh, this message translates to:
  /// **'上课时间'**
  String get featureFieldTimeSpan;

  /// No description provided for @labTimetableReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'实验课表读取失败，请重试'**
  String get labTimetableReadFailed;

  /// No description provided for @labTimetableEmpty.
  ///
  /// In zh, this message translates to:
  /// **'本周暂无实验课安排'**
  String get labTimetableEmpty;

  /// No description provided for @labTimetableRemarkTitle.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get labTimetableRemarkTitle;

  /// No description provided for @classTimetableReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'班级课表读取失败，请重试'**
  String get classTimetableReadFailed;

  /// No description provided for @classTimetableFilterAcademy.
  ///
  /// In zh, this message translates to:
  /// **'上课院系'**
  String get classTimetableFilterAcademy;

  /// No description provided for @classTimetableFilterGrade.
  ///
  /// In zh, this message translates to:
  /// **'上课年级'**
  String get classTimetableFilterGrade;

  /// No description provided for @classTimetableFilterMajor.
  ///
  /// In zh, this message translates to:
  /// **'上课专业'**
  String get classTimetableFilterMajor;

  /// No description provided for @classTimetableFilterClass.
  ///
  /// In zh, this message translates to:
  /// **'上课班级'**
  String get classTimetableFilterClass;

  /// No description provided for @classTimetableSelectHint.
  ///
  /// In zh, this message translates to:
  /// **'请选择'**
  String get classTimetableSelectHint;

  /// No description provided for @classTimetablePromptBeforeQuery.
  ///
  /// In zh, this message translates to:
  /// **'选好院系、年级、专业和班级后，点「查询」查看班级课表。'**
  String get classTimetablePromptBeforeQuery;

  /// No description provided for @classTimetableEmpty.
  ///
  /// In zh, this message translates to:
  /// **'本周暂无班级课程'**
  String get classTimetableEmpty;

  /// No description provided for @announcementTabList.
  ///
  /// In zh, this message translates to:
  /// **'教务公告'**
  String get announcementTabList;

  /// No description provided for @announcementTabSummary.
  ///
  /// In zh, this message translates to:
  /// **'消息汇总'**
  String get announcementTabSummary;

  /// No description provided for @announcementsReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'教务公告读取失败，请重试'**
  String get announcementsReadFailed;

  /// No description provided for @messageSummaryReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'消息汇总读取失败，请重试'**
  String get messageSummaryReadFailed;

  /// No description provided for @announcementsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无教务公告'**
  String get announcementsEmpty;

  /// No description provided for @messageSummaryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无消息汇总'**
  String get messageSummaryEmpty;

  /// No description provided for @announcementBadgePinned.
  ///
  /// In zh, this message translates to:
  /// **'置顶'**
  String get announcementBadgePinned;

  /// No description provided for @announcementBadgeUnread.
  ///
  /// In zh, this message translates to:
  /// **'未读'**
  String get announcementBadgeUnread;

  /// No description provided for @announcementFieldCategory.
  ///
  /// In zh, this message translates to:
  /// **'公告类别'**
  String get announcementFieldCategory;

  /// No description provided for @announcementFieldPublisher.
  ///
  /// In zh, this message translates to:
  /// **'发布人'**
  String get announcementFieldPublisher;

  /// No description provided for @announcementFieldPublishedAt.
  ///
  /// In zh, this message translates to:
  /// **'发布时间'**
  String get announcementFieldPublishedAt;

  /// No description provided for @announcementFieldValidity.
  ///
  /// In zh, this message translates to:
  /// **'有效期'**
  String get announcementFieldValidity;

  /// No description provided for @announcementFieldAttachment.
  ///
  /// In zh, this message translates to:
  /// **'附件'**
  String get announcementFieldAttachment;

  /// No description provided for @announcementDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'公告详情'**
  String get announcementDetailTitle;

  /// No description provided for @messageSummaryPending.
  ///
  /// In zh, this message translates to:
  /// **'待处理消息'**
  String get messageSummaryPending;

  /// No description provided for @messageSummaryUnread.
  ///
  /// In zh, this message translates to:
  /// **'未读消息'**
  String get messageSummaryUnread;

  /// No description provided for @messageSummaryRead.
  ///
  /// In zh, this message translates to:
  /// **'已读消息'**
  String get messageSummaryRead;

  /// No description provided for @messageSummaryUnreadNotices.
  ///
  /// In zh, this message translates to:
  /// **'未读通知数'**
  String get messageSummaryUnreadNotices;

  /// No description provided for @messageSummaryUnreadAnnouncements.
  ///
  /// In zh, this message translates to:
  /// **'未读公告数'**
  String get messageSummaryUnreadAnnouncements;

  /// No description provided for @messageSummaryWarnings.
  ///
  /// In zh, this message translates to:
  /// **'学籍预警数'**
  String get messageSummaryWarnings;

  /// No description provided for @settingsEntryWidgets.
  ///
  /// In zh, this message translates to:
  /// **'桌面小组件'**
  String get settingsEntryWidgets;

  /// No description provided for @widgetSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'桌面小组件'**
  String get widgetSettingsTitle;

  /// No description provided for @widgetSettingsRefreshAction.
  ///
  /// In zh, this message translates to:
  /// **'刷新列表'**
  String get widgetSettingsRefreshAction;

  /// No description provided for @widgetSettingsSyncNowAction.
  ///
  /// In zh, this message translates to:
  /// **'立即同步桌面数据'**
  String get widgetSettingsSyncNowAction;

  /// No description provided for @widgetSettingsSyncedToast.
  ///
  /// In zh, this message translates to:
  /// **'已刷新桌面小组件数据'**
  String get widgetSettingsSyncedToast;

  /// No description provided for @widgetSettingsSyncFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'桌面小组件同步失败，请稍后重试'**
  String get widgetSettingsSyncFailedToast;

  /// No description provided for @widgetSettingsActiveSection.
  ///
  /// In zh, this message translates to:
  /// **'已添加到桌面'**
  String get widgetSettingsActiveSection;

  /// No description provided for @widgetSettingsActiveEmptyTitle.
  ///
  /// In zh, this message translates to:
  /// **'桌面还没有添加小组件'**
  String get widgetSettingsActiveEmptyTitle;

  /// No description provided for @widgetSettingsActiveEmptyDesc.
  ///
  /// In zh, this message translates to:
  /// **'点击下方模板一键添加到桌面，或在系统桌面长按空白处添加「湖应通」小组件。'**
  String get widgetSettingsActiveEmptyDesc;

  /// No description provided for @widgetSettingsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能读取桌面小组件列表'**
  String get widgetSettingsLoadFailed;

  /// No description provided for @widgetSettingsRetryAction.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get widgetSettingsRetryAction;

  /// No description provided for @widgetSettingsTemplatesSection.
  ///
  /// In zh, this message translates to:
  /// **'小组件样式与模板'**
  String get widgetSettingsTemplatesSection;

  /// No description provided for @widgetSettingsFooterHint.
  ///
  /// In zh, this message translates to:
  /// **'可在「设置 → 桌面小组件」随时自定义每个小组件的外观与快捷槽，保存后立即生效。'**
  String get widgetSettingsFooterHint;

  /// No description provided for @widgetKindNextCourseTitle.
  ///
  /// In zh, this message translates to:
  /// **'下一节课程'**
  String get widgetKindNextCourseTitle;

  /// No description provided for @widgetKindNextCourseSize.
  ///
  /// In zh, this message translates to:
  /// **'2×2'**
  String get widgetKindNextCourseSize;

  /// No description provided for @widgetKindNextCourseDesc.
  ///
  /// In zh, this message translates to:
  /// **'智能切换上课倒计时、放学明日预告、待办角标与情景贴图'**
  String get widgetKindNextCourseDesc;

  /// No description provided for @widgetKindTodayHubTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日融合看板'**
  String get widgetKindTodayHubTitle;

  /// No description provided for @widgetKindTodayHubSize.
  ///
  /// In zh, this message translates to:
  /// **'4×2'**
  String get widgetKindTodayHubSize;

  /// No description provided for @widgetKindTodayHubDesc.
  ///
  /// In zh, this message translates to:
  /// **'左栏展示今日课程卡片，右上直勾日程与作业 DDL，右下自定义双快捷入口'**
  String get widgetKindTodayHubDesc;

  /// No description provided for @widgetKindWeekGridTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局周课表'**
  String get widgetKindWeekGridTitle;

  /// No description provided for @widgetKindWeekGridSize.
  ///
  /// In zh, this message translates to:
  /// **'4×4'**
  String get widgetKindWeekGridSize;

  /// No description provided for @widgetKindWeekGridDesc.
  ///
  /// In zh, this message translates to:
  /// **'整周课程网格，支持桌面离线翻周、5/7 天切换与透明壁纸融合'**
  String get widgetKindWeekGridDesc;

  /// No description provided for @widgetTemplatePreviewAction.
  ///
  /// In zh, this message translates to:
  /// **'预览与定制'**
  String get widgetTemplatePreviewAction;

  /// No description provided for @widgetPinToDesktopAction.
  ///
  /// In zh, this message translates to:
  /// **'添加到桌面'**
  String get widgetPinToDesktopAction;

  /// No description provided for @widgetPinRequestedToast.
  ///
  /// In zh, this message translates to:
  /// **'已请求系统添加到桌面'**
  String get widgetPinRequestedToast;

  /// No description provided for @widgetPinUnsupportedToast.
  ///
  /// In zh, this message translates to:
  /// **'当前桌面不支持一键固定，请在桌面长按空白处手动添加小组件'**
  String get widgetPinUnsupportedToast;

  /// No description provided for @widgetPinFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'添加到桌面失败，请重试'**
  String get widgetPinFailedToast;

  /// No description provided for @widgetInstanceTitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{kind} #{id}'**
  String widgetInstanceTitleTemplate(String kind, int id);

  /// No description provided for @widgetInstanceMetaTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{art} · {background}'**
  String widgetInstanceMetaTemplate(String art, String background);

  /// No description provided for @widgetInstanceGridMetaTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{days} · {background}'**
  String widgetInstanceGridMetaTemplate(String days, String background);

  /// No description provided for @widgetEditorTitle.
  ///
  /// In zh, this message translates to:
  /// **'小组件自定义'**
  String get widgetEditorTitle;

  /// No description provided for @widgetEditorPreviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'实时预览'**
  String get widgetEditorPreviewTitle;

  /// No description provided for @widgetEditorPreviewOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'当前为模板预览模式，添加到桌面后可独立保存每个实例的外观设置。'**
  String get widgetEditorPreviewOnlyHint;

  /// No description provided for @widgetEditorSaveAction.
  ///
  /// In zh, this message translates to:
  /// **'保存并应用'**
  String get widgetEditorSaveAction;

  /// No description provided for @widgetEditorSavingAction.
  ///
  /// In zh, this message translates to:
  /// **'正在应用…'**
  String get widgetEditorSavingAction;

  /// No description provided for @widgetEditorSavedToast.
  ///
  /// In zh, this message translates to:
  /// **'已应用到桌面小组件'**
  String get widgetEditorSavedToast;

  /// No description provided for @widgetEditorSaveFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'保存小组件设置失败，请重试'**
  String get widgetEditorSaveFailedToast;

  /// No description provided for @widgetEditorResetAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get widgetEditorResetAction;

  /// No description provided for @widgetEditorResetToast.
  ///
  /// In zh, this message translates to:
  /// **'已恢复默认样式，记得保存应用'**
  String get widgetEditorResetToast;

  /// No description provided for @widgetEditorArtSection.
  ///
  /// In zh, this message translates to:
  /// **'情景贴图风格'**
  String get widgetEditorArtSection;

  /// No description provided for @widgetEditorArtClay.
  ///
  /// In zh, this message translates to:
  /// **'3D 黏土'**
  String get widgetEditorArtClay;

  /// No description provided for @widgetEditorArtSticker.
  ///
  /// In zh, this message translates to:
  /// **'潮玩贴纸'**
  String get widgetEditorArtSticker;

  /// No description provided for @widgetEditorArtNone.
  ///
  /// In zh, this message translates to:
  /// **'隐藏贴图'**
  String get widgetEditorArtNone;

  /// No description provided for @widgetEditorArtSceneHint.
  ///
  /// In zh, this message translates to:
  /// **'预览情景'**
  String get widgetEditorArtSceneHint;

  /// No description provided for @widgetEditorSceneInClass.
  ///
  /// In zh, this message translates to:
  /// **'上课中'**
  String get widgetEditorSceneInClass;

  /// No description provided for @widgetEditorSceneMorning.
  ///
  /// In zh, this message translates to:
  /// **'早八出发'**
  String get widgetEditorSceneMorning;

  /// No description provided for @widgetEditorSceneFreeDay.
  ///
  /// In zh, this message translates to:
  /// **'无课放松'**
  String get widgetEditorSceneFreeDay;

  /// No description provided for @widgetEditorSceneNight.
  ///
  /// In zh, this message translates to:
  /// **'晚间预告'**
  String get widgetEditorSceneNight;

  /// No description provided for @widgetEditorBackgroundSection.
  ///
  /// In zh, this message translates to:
  /// **'卡片背景'**
  String get widgetEditorBackgroundSection;

  /// No description provided for @widgetEditorBgTheme.
  ///
  /// In zh, this message translates to:
  /// **'跟随主题'**
  String get widgetEditorBgTheme;

  /// No description provided for @widgetEditorBgColor.
  ///
  /// In zh, this message translates to:
  /// **'纯色'**
  String get widgetEditorBgColor;

  /// No description provided for @widgetEditorBgImage.
  ///
  /// In zh, this message translates to:
  /// **'相册图片'**
  String get widgetEditorBgImage;

  /// No description provided for @widgetEditorPickColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'背景纯色'**
  String get widgetEditorPickColorLabel;

  /// No description provided for @widgetEditorCustomColorAction.
  ///
  /// In zh, this message translates to:
  /// **'自定义颜色'**
  String get widgetEditorCustomColorAction;

  /// No description provided for @widgetEditorPickImageAction.
  ///
  /// In zh, this message translates to:
  /// **'从相册选择图片'**
  String get widgetEditorPickImageAction;

  /// No description provided for @widgetEditorReplaceImageAction.
  ///
  /// In zh, this message translates to:
  /// **'更换背景图片'**
  String get widgetEditorReplaceImageAction;

  /// No description provided for @widgetEditorClearImageAction.
  ///
  /// In zh, this message translates to:
  /// **'清除背景图'**
  String get widgetEditorClearImageAction;

  /// No description provided for @widgetEditorImageSelectedHint.
  ///
  /// In zh, this message translates to:
  /// **'已设置自定义背景图'**
  String get widgetEditorImageSelectedHint;

  /// No description provided for @widgetEditorImageEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'尚未选择背景图，点击下方从相册选取'**
  String get widgetEditorImageEmptyHint;

  /// No description provided for @widgetEditorImagePreviewOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'先将小组件添加到桌面，即可从相册选取专属背景图'**
  String get widgetEditorImagePreviewOnlyHint;

  /// No description provided for @widgetEditorImagePickedToast.
  ///
  /// In zh, this message translates to:
  /// **'背景图已更新到桌面'**
  String get widgetEditorImagePickedToast;

  /// No description provided for @widgetEditorImageClearedToast.
  ///
  /// In zh, this message translates to:
  /// **'已清除自定义背景图'**
  String get widgetEditorImageClearedToast;

  /// No description provided for @widgetEditorImageFailedToast.
  ///
  /// In zh, this message translates to:
  /// **'处理背景图片失败，请重试'**
  String get widgetEditorImageFailedToast;

  /// No description provided for @widgetEditorAppearanceSection.
  ///
  /// In zh, this message translates to:
  /// **'透明、圆角与字号'**
  String get widgetEditorAppearanceSection;

  /// No description provided for @widgetEditorAlphaLabel.
  ///
  /// In zh, this message translates to:
  /// **'背景不透明度'**
  String get widgetEditorAlphaLabel;

  /// No description provided for @widgetEditorScrimLabel.
  ///
  /// In zh, this message translates to:
  /// **'可读性遮罩'**
  String get widgetEditorScrimLabel;

  /// No description provided for @widgetEditorCornerLabel.
  ///
  /// In zh, this message translates to:
  /// **'卡片圆角'**
  String get widgetEditorCornerLabel;

  /// No description provided for @widgetEditorFontScaleLabel.
  ///
  /// In zh, this message translates to:
  /// **'字体大小'**
  String get widgetEditorFontScaleLabel;

  /// No description provided for @widgetEditorPercentTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{percent}%'**
  String widgetEditorPercentTemplate(int percent);

  /// No description provided for @widgetEditorDpTemplate.
  ///
  /// In zh, this message translates to:
  /// **'{dp} dp'**
  String widgetEditorDpTemplate(int dp);

  /// No description provided for @widgetEditorTextColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'文字颜色'**
  String get widgetEditorTextColorLabel;

  /// No description provided for @widgetEditorTextColorAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动对比色'**
  String get widgetEditorTextColorAuto;

  /// No description provided for @widgetEditorTextColorWhite.
  ///
  /// In zh, this message translates to:
  /// **'纯白'**
  String get widgetEditorTextColorWhite;

  /// No description provided for @widgetEditorTextColorDark.
  ///
  /// In zh, this message translates to:
  /// **'深炭黑'**
  String get widgetEditorTextColorDark;

  /// No description provided for @widgetEditorTextColorWarm.
  ///
  /// In zh, this message translates to:
  /// **'暖米白'**
  String get widgetEditorTextColorWarm;

  /// No description provided for @widgetEditorTextColorAccent.
  ///
  /// In zh, this message translates to:
  /// **'主题主色'**
  String get widgetEditorTextColorAccent;

  /// No description provided for @widgetEditorShortcutsSection.
  ///
  /// In zh, this message translates to:
  /// **'右下快捷入口（2 槽位）'**
  String get widgetEditorShortcutsSection;

  /// No description provided for @widgetEditorShortcutSlot1.
  ///
  /// In zh, this message translates to:
  /// **'快捷槽 1'**
  String get widgetEditorShortcutSlot1;

  /// No description provided for @widgetEditorShortcutSlot2.
  ///
  /// In zh, this message translates to:
  /// **'快捷槽 2'**
  String get widgetEditorShortcutSlot2;

  /// No description provided for @widgetEditorShortcutEmpty.
  ///
  /// In zh, this message translates to:
  /// **'留空（显示 + 号）'**
  String get widgetEditorShortcutEmpty;

  /// No description provided for @widgetEditorShortcutPickerTitleTemplate.
  ///
  /// In zh, this message translates to:
  /// **'选择快捷槽 {slot} 功能'**
  String widgetEditorShortcutPickerTitleTemplate(int slot);

  /// No description provided for @widgetEditorGridSection.
  ///
  /// In zh, this message translates to:
  /// **'周课表显示'**
  String get widgetEditorGridSection;

  /// No description provided for @widgetEditorShowWeekendTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示周末（7 天视图）'**
  String get widgetEditorShowWeekendTitle;

  /// No description provided for @widgetEditorShowWeekendSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭为仅显示周一至周五（5 天）'**
  String get widgetEditorShowWeekendSubtitle;

  /// No description provided for @widgetEditorDaysFive.
  ///
  /// In zh, this message translates to:
  /// **'5 天视图'**
  String get widgetEditorDaysFive;

  /// No description provided for @widgetEditorDaysSeven.
  ///
  /// In zh, this message translates to:
  /// **'7 天视图'**
  String get widgetEditorDaysSeven;

  /// No description provided for @widgetEditorDaysAuto.
  ///
  /// In zh, this message translates to:
  /// **'智能 5/7 天'**
  String get widgetEditorDaysAuto;

  /// No description provided for @widgetShortcutClassroom.
  ///
  /// In zh, this message translates to:
  /// **'空教室'**
  String get widgetShortcutClassroom;

  /// No description provided for @widgetShortcutAi.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手'**
  String get widgetShortcutAi;

  /// No description provided for @widgetShortcutQuickSchedule.
  ///
  /// In zh, this message translates to:
  /// **'快录日程'**
  String get widgetShortcutQuickSchedule;

  /// No description provided for @widgetShortcutHomework.
  ///
  /// In zh, this message translates to:
  /// **'作业'**
  String get widgetShortcutHomework;

  /// No description provided for @widgetShortcutGrades.
  ///
  /// In zh, this message translates to:
  /// **'成绩'**
  String get widgetShortcutGrades;

  /// No description provided for @widgetShortcutCultivatePlan.
  ///
  /// In zh, this message translates to:
  /// **'培养方案'**
  String get widgetShortcutCultivatePlan;

  /// No description provided for @widgetShortcutAnnouncement.
  ///
  /// In zh, this message translates to:
  /// **'站内通知'**
  String get widgetShortcutAnnouncement;

  /// No description provided for @widgetShortcutLibrary.
  ///
  /// In zh, this message translates to:
  /// **'图书馆'**
  String get widgetShortcutLibrary;

  /// No description provided for @widgetShortcutTimetable.
  ///
  /// In zh, this message translates to:
  /// **'课表'**
  String get widgetShortcutTimetable;

  /// No description provided for @widgetShortcutNightCheckin.
  ///
  /// In zh, this message translates to:
  /// **'晚归打卡'**
  String get widgetShortcutNightCheckin;

  /// No description provided for @widgetPreviewStatusUpcoming.
  ///
  /// In zh, this message translates to:
  /// **'距上课 15 分钟'**
  String get widgetPreviewStatusUpcoming;

  /// No description provided for @widgetPreviewSampleCourse1.
  ///
  /// In zh, this message translates to:
  /// **'高等数学 A'**
  String get widgetPreviewSampleCourse1;

  /// No description provided for @widgetPreviewSampleCourse1Meta.
  ///
  /// In zh, this message translates to:
  /// **'08:00–09:40 · 教二 301'**
  String get widgetPreviewSampleCourse1Meta;

  /// No description provided for @widgetPreviewSampleCourse2.
  ///
  /// In zh, this message translates to:
  /// **'大学英语'**
  String get widgetPreviewSampleCourse2;

  /// No description provided for @widgetPreviewSampleCourse2Meta.
  ///
  /// In zh, this message translates to:
  /// **'10:00–11:40 · 外语楼 204'**
  String get widgetPreviewSampleCourse2Meta;

  /// No description provided for @widgetPreviewSampleCourse3.
  ///
  /// In zh, this message translates to:
  /// **'数据结构'**
  String get widgetPreviewSampleCourse3;

  /// No description provided for @widgetPreviewSampleCourse3Meta.
  ///
  /// In zh, this message translates to:
  /// **'14:00–15:40 · 实验楼 402'**
  String get widgetPreviewSampleCourse3Meta;

  /// No description provided for @widgetPreviewSampleTodo1.
  ///
  /// In zh, this message translates to:
  /// **'提交实验报告'**
  String get widgetPreviewSampleTodo1;

  /// No description provided for @widgetPreviewSampleTodo1Meta.
  ///
  /// In zh, this message translates to:
  /// **'18:00'**
  String get widgetPreviewSampleTodo1Meta;

  /// No description provided for @widgetPreviewSampleTodo2.
  ///
  /// In zh, this message translates to:
  /// **'高数第三章作业'**
  String get widgetPreviewSampleTodo2;

  /// No description provided for @widgetPreviewSampleTodo2Meta.
  ///
  /// In zh, this message translates to:
  /// **'明日截止'**
  String get widgetPreviewSampleTodo2Meta;

  /// No description provided for @widgetPreviewHubCoursesTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日课程'**
  String get widgetPreviewHubCoursesTitle;

  /// No description provided for @widgetPreviewHubTodosTitle.
  ///
  /// In zh, this message translates to:
  /// **'待办与作业 (2)'**
  String get widgetPreviewHubTodosTitle;

  /// No description provided for @widgetPreviewWeekHeaderTemplate.
  ///
  /// In zh, this message translates to:
  /// **'第 {week} 周'**
  String widgetPreviewWeekHeaderTemplate(int week);

  /// No description provided for @widgetPreviewWeekdayMon.
  ///
  /// In zh, this message translates to:
  /// **'一'**
  String get widgetPreviewWeekdayMon;

  /// No description provided for @widgetPreviewWeekdayTue.
  ///
  /// In zh, this message translates to:
  /// **'二'**
  String get widgetPreviewWeekdayTue;

  /// No description provided for @widgetPreviewWeekdayWed.
  ///
  /// In zh, this message translates to:
  /// **'三'**
  String get widgetPreviewWeekdayWed;

  /// No description provided for @widgetPreviewWeekdayThu.
  ///
  /// In zh, this message translates to:
  /// **'四'**
  String get widgetPreviewWeekdayThu;

  /// No description provided for @widgetPreviewWeekdayFri.
  ///
  /// In zh, this message translates to:
  /// **'五'**
  String get widgetPreviewWeekdayFri;

  /// No description provided for @widgetPreviewWeekdaySat.
  ///
  /// In zh, this message translates to:
  /// **'六'**
  String get widgetPreviewWeekdaySat;

  /// No description provided for @widgetPreviewWeekdaySun.
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get widgetPreviewWeekdaySun;

  /// No description provided for @aiHubThinkingDurationLive.
  ///
  /// In zh, this message translates to:
  /// **'正在思考 {seconds}s'**
  String aiHubThinkingDurationLive(String seconds);

  /// No description provided for @aiHubThinkingDurationDone.
  ///
  /// In zh, this message translates to:
  /// **'已思考 {seconds} 秒'**
  String aiHubThinkingDurationDone(String seconds);

  /// No description provided for @aiHubToolsCompleted.
  ///
  /// In zh, this message translates to:
  /// **'已调用 {count} 项能力'**
  String aiHubToolsCompleted(int count);

  /// No description provided for @aiHubToolDetailsTitle.
  ///
  /// In zh, this message translates to:
  /// **'工具调用明细'**
  String get aiHubToolDetailsTitle;

  /// No description provided for @aiHubContinueGenerate.
  ///
  /// In zh, this message translates to:
  /// **'继续生成'**
  String get aiHubContinueGenerate;

  /// No description provided for @aiHubStreamInterrupted.
  ///
  /// In zh, this message translates to:
  /// **'连接中断，已保留已生成内容'**
  String get aiHubStreamInterrupted;

  /// No description provided for @aiHubCopyPlainText.
  ///
  /// In zh, this message translates to:
  /// **'复制纯文本'**
  String get aiHubCopyPlainText;

  /// No description provided for @aiHubCopyMarkdown.
  ///
  /// In zh, this message translates to:
  /// **'复制 Markdown'**
  String get aiHubCopyMarkdown;

  /// No description provided for @aiHubRegenerateAction.
  ///
  /// In zh, this message translates to:
  /// **'重新生成'**
  String get aiHubRegenerateAction;

  /// No description provided for @aiFileUploading.
  ///
  /// In zh, this message translates to:
  /// **'解析中…'**
  String get aiFileUploading;

  /// No description provided for @aiFileUploadFailed.
  ///
  /// In zh, this message translates to:
  /// **'解析失败，点击重试'**
  String get aiFileUploadFailed;

  /// No description provided for @aiHubVoiceCancelAction.
  ///
  /// In zh, this message translates to:
  /// **'取消语音录入'**
  String get aiHubVoiceCancelAction;

  /// No description provided for @aiHubVoiceConfirmAction.
  ///
  /// In zh, this message translates to:
  /// **'填入输入框'**
  String get aiHubVoiceConfirmAction;

  /// No description provided for @aiHubVoiceDictatingHint.
  ///
  /// In zh, this message translates to:
  /// **'正在聆听，请说话…'**
  String get aiHubVoiceDictatingHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
