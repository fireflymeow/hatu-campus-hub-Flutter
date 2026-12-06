import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/school_password_encoding.dart';

void main() {
  test('matchesSchoolFrontendAsciiVector', () {
    expect(
      encodeSchoolPassword('synthetic-password'),
      'TG9sZWdya3NhVnYvVmpPK0VHWkdmazg0aXRpZVhwT2dhT3M0MHZnMVFRQT0=',
    );
  });

  test('matchesSchoolFrontendUnicodeJsonEscaping', () {
    expect(
      encodeSchoolPassword('包含引号"和换行\n'),
      'OXd6MkZzSkEyQm5SQks1N1FwZU5PRkQ3akNNZ3FpeGdWdXU0dDQ4MjFtRT0=',
    );
  });

  test('matchesAndroidJsonStringerEscapes', () {
    expect(encodeSchoolPassword(r'"\/</'), 'WDgwdnZjVkl5VGZsQkdZSk50ZmQ5Zz09');
    expect(
      encodeSchoolPassword('\b\f\n\r\t\x00\x0b\x1f'),
      'U0VQMk9raXlsbUZETVFhNW9ncUljRFFOVVJTTVFpNFRCV2lpeDZSRVpETT0=',
    );
    expect(
      encodeSchoolPassword('\u2028\u2029中文😀'),
      'czQycGpsOVFLaEs2Z0dqRXFJb3JKQjA3M01xZDloaGx6UVhXbFpOclZPWT0=',
    );
    expect(
      encodeSchoolPassword(String.fromCharCode(0xd800)),
      'ZTVBa2J3M3RnMDcyTmIzV0RFR1dRdz09',
    );
  });
}
