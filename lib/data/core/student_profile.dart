import 'dart:ui' show Locale;

import '../../l10n/l10n.dart';

class StudentProfile {
  const StudentProfile({
    this.name = '',
    this.account = '',
    String? school,
    this.department = '',
    this.major = '',
    this.className = '',
    this.enrollmentYear = '',
    this.birthday = '',
  }) : // 保持对外形参名 school 且字段保持私有，故不复用初始化形参。
       // ignore: prefer_initializing_formals
       _school = school;

  static String get defaultSchool =>
      lookupAppLocalizations(const Locale('zh')).profileDefaultSchoolName;

  final String name;
  final String account;
  final String? _school;

  String get school => _school ?? defaultSchool;
  final String department;
  final String major;
  final String className;
  final String enrollmentYear;
  final String birthday;

  @override
  bool operator ==(Object other) =>
      other is StudentProfile &&
      other.name == name &&
      other.account == account &&
      other.school == school &&
      other.department == department &&
      other.major == major &&
      other.className == className &&
      other.enrollmentYear == enrollmentYear &&
      other.birthday == birthday;

  @override
  int get hashCode => Object.hash(
    name,
    account,
    school,
    department,
    major,
    className,
    enrollmentYear,
    birthday,
  );
}
