import '../core/semester_importer.dart';
import '../core/student_profile.dart';
import '../core/week_timetable.dart';

enum AppIssue {
  restoreFailed,
  storageFailed,
  passwordSaveFailed,
  automaticLoginRejected,
  automaticLoginFailed,
}

class AppState {
  const AppState({
    this.account = '',
    this.restoring = true,
    this.syncing = false,
    this.authenticated = false,
    this.requiresLogin = false,
    this.sessionSaved = false,
    this.credentialsSaved = false,
    this.webLoginOpen = false,
    this.saveCredentialPrompt = false,
    this.borrowSubmissionPending = false,
    this.profile,
    this.semesterId = '',
    this.timetables = const {},
    this.availableWeeks = const [],
    this.currentWeek,
    this.selectedWeek = 1,
    this.todayNavigationVersion = 0,
    this.reminderTarget,
    this.lastSuccessAt = 0,
    this.progress,
    this.error,
    this.issue,
  });

  final String account;
  final bool restoring;
  final bool syncing;
  final bool authenticated;
  final bool requiresLogin;
  final bool sessionSaved;
  final bool credentialsSaved;
  final bool webLoginOpen;
  final bool saveCredentialPrompt;
  final bool borrowSubmissionPending;
  final StudentProfile? profile;
  final String semesterId;
  final Map<int, WeekTimetable> timetables;
  final List<int> availableWeeks;
  final int? currentWeek;
  final int selectedWeek;
  final int todayNavigationVersion;
  final Object? reminderTarget;
  final int lastSuccessAt;
  final ImportProgress? progress;
  final Object? error;
  final AppIssue? issue;

  static const _keep = Object();

  AppState copyWith({
    String? account,
    bool? restoring,
    bool? syncing,
    bool? authenticated,
    bool? requiresLogin,
    bool? sessionSaved,
    bool? credentialsSaved,
    bool? webLoginOpen,
    bool? saveCredentialPrompt,
    bool? borrowSubmissionPending,
    Object? profile = _keep,
    String? semesterId,
    Map<int, WeekTimetable>? timetables,
    List<int>? availableWeeks,
    Object? currentWeek = _keep,
    int? selectedWeek,
    int? todayNavigationVersion,
    Object? reminderTarget = _keep,
    int? lastSuccessAt,
    Object? progress = _keep,
    Object? error = _keep,
    Object? issue = _keep,
  }) => AppState(
    account: account ?? this.account,
    restoring: restoring ?? this.restoring,
    syncing: syncing ?? this.syncing,
    authenticated: authenticated ?? this.authenticated,
    requiresLogin: requiresLogin ?? this.requiresLogin,
    sessionSaved: sessionSaved ?? this.sessionSaved,
    credentialsSaved: credentialsSaved ?? this.credentialsSaved,
    webLoginOpen: webLoginOpen ?? this.webLoginOpen,
    saveCredentialPrompt: saveCredentialPrompt ?? this.saveCredentialPrompt,
    borrowSubmissionPending:
        borrowSubmissionPending ?? this.borrowSubmissionPending,
    profile: identical(profile, _keep)
        ? this.profile
        : profile as StudentProfile?,
    semesterId: semesterId ?? this.semesterId,
    timetables: timetables ?? this.timetables,
    availableWeeks: availableWeeks ?? this.availableWeeks,
    currentWeek: identical(currentWeek, _keep)
        ? this.currentWeek
        : currentWeek as int?,
    selectedWeek: selectedWeek ?? this.selectedWeek,
    todayNavigationVersion:
        todayNavigationVersion ?? this.todayNavigationVersion,
    reminderTarget: identical(reminderTarget, _keep)
        ? this.reminderTarget
        : reminderTarget,
    lastSuccessAt: lastSuccessAt ?? this.lastSuccessAt,
    progress: identical(progress, _keep)
        ? this.progress
        : progress as ImportProgress?,
    error: identical(error, _keep) ? this.error : error,
    issue: identical(issue, _keep) ? this.issue : issue as AppIssue?,
  );
}
