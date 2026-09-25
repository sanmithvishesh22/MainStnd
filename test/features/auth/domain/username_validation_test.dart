// Auth form validation unit tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:mainstnd/features/auth/domain/auth_validation.dart';

void main() {
  test('empty username is rejected', () {
    expect(validateUsername(''), isNotNull);
    expect(validateUsername('   '), isNotNull);
  });

  test('too-short username is rejected', () {
    expect(validateUsername('ab'), isNotNull);
  });

  test('too-long username is rejected', () {
    expect(validateUsername(List.filled(21, 'a').join()), isNotNull);
  });

  test('disallowed characters are rejected', () {
    expect(validateUsername('san mith'), isNotNull);
    expect(validateUsername('san-mith!'), isNotNull);
  });

  test('valid usernames pass', () {
    expect(validateUsername('sanmith'), isNull);
    expect(validateUsername('abc'), isNull);
    expect(validateUsername('user_123'), isNull);
    expect(validateUsername(List.filled(20, 'a').join()), isNull);
  });

  test('empty email is rejected', () {
    expect(validateEmail(''), isNotNull);
    expect(validateEmail('   '), isNotNull);
  });

  test('malformed email is rejected', () {
    expect(validateEmail('not-an-email'), isNotNull);
    expect(validateEmail('a@b'), isNotNull);
    expect(validateEmail('a b@c.com'), isNotNull);
  });

  test('valid emails pass', () {
    expect(validateEmail('rider@example.com'), isNull);
    expect(validateEmail('  rider@example.com  '), isNull);
  });

  test('empty password is rejected', () {
    expect(validatePassword(''), isNotNull);
  });

  test('short password is rejected', () {
    expect(validatePassword('12345'), isNotNull);
  });

  test('acceptable password passes', () {
    expect(validatePassword('123456'), isNull);
    expect(validatePassword('correct horse battery staple'), isNull);
  });
}
