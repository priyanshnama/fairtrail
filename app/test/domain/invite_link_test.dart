import 'package:fairtrail/domain/services/invite_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const token = 'a1b2c3d4e5f60718293a4b5c6d7e8f901234';

  test('the link round-trips', () {
    expect(inviteLink(token), 'https://fairtrail.ganax.app/join/$token');
    expect(parseInviteToken(inviteLink(token)), token);
  });

  test('accepts a bare code, any case, with spaces', () {
    expect(parseInviteToken(token), token);
    expect(parseInviteToken('  ${token.toUpperCase()}\n'), token);
  });

  test('accepts a ?token= link and trailing slash', () {
    expect(
      parseInviteToken('https://fairtrail.ganax.app/join?token=$token'),
      token,
    );
    expect(parseInviteToken('https://fairtrail.ganax.app/join/$token'), token);
  });

  test('rejects things that are not invites', () {
    for (final bad in [
      '',
      '   ',
      'hello',
      'https://fairtrail.ganax.app/join/',
      'https://fairtrail.ganax.app/join/short',
      '${token}ff',
      token.substring(1),
      'g1b2c3d4e5f60718293a4b5c6d7e8f901234',
    ]) {
      expect(parseInviteToken(bad), isNull, reason: bad);
    }
  });
}
