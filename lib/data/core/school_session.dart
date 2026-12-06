import 'student_profile.dart';

class SchoolSession {
  const SchoolSession({
    required this.account,
    required this.token,
    required this.profile,
  });

  final String account;
  final String token;
  final StudentProfile profile;
}
