import 'package:fairtrail/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

GoogleSignInException _canceled(String? description) => GoogleSignInException(
  code: GoogleSignInExceptionCode.canceled,
  description: description,
);

void main() {
  test('closing the account picker is a quiet cancel', () {
    expect(
      isUserCancel(_canceled('activity is cancelled by the user.')),
      isTrue,
    );
    expect(isUserCancel(_canceled(null)), isTrue);
  });

  test('a Google failure reported as "canceled" is not treated as a cancel', () {
    // Seen on a real phone when the Android sign-in client was missing: Google
    // answers "canceled" and the app used to show nothing at all.
    expect(isUserCancel(_canceled('[16] Account reauth failed.')), isFalse);
    expect(
      isUserCancel(
        _canceled('[28444] Developer console is not set up correctly.'),
      ),
      isFalse,
    );
  });

  test('other error codes are never a cancel', () {
    expect(
      isUserCancel(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      ),
      isFalse,
    );
  });
}
