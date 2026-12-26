import 'package:fairtrail/core/routing/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const loading = AsyncLoading<String?>();
  const signedOut = AsyncData<String?>(null);
  const signedIn = AsyncData<String?>('u1');
  const noFamily = AsyncData<Object?>(null);
  const hasFamily = AsyncData<Object?>('family');

  String? go(AsyncValue<String?> auth, AsyncValue<dynamic> family, String at) =>
      redirectFor(auth: auth, family: family, location: at);

  test('auth still loading goes to loading screen', () {
    expect(go(loading, noFamily, '/'), AppRoutes.loading);
    expect(go(loading, noFamily, AppRoutes.loading), isNull);
  });

  test('signed out always goes to sign in', () {
    expect(go(signedOut, noFamily, '/'), AppRoutes.auth);
    expect(go(signedOut, noFamily, AppRoutes.familySetup), AppRoutes.auth);
    expect(go(signedOut, noFamily, AppRoutes.auth), isNull);
  });

  test('signed in without a family goes to setup', () {
    expect(go(signedIn, noFamily, AppRoutes.auth), AppRoutes.familySetup);
    expect(go(signedIn, noFamily, '/'), AppRoutes.familySetup);
    expect(go(signedIn, noFamily, AppRoutes.familySetup), isNull);
  });

  test('signed in with a family goes home and stays off entry screens', () {
    expect(go(signedIn, hasFamily, AppRoutes.auth), AppRoutes.home);
    expect(go(signedIn, hasFamily, AppRoutes.familySetup), AppRoutes.home);
    expect(go(signedIn, hasFamily, AppRoutes.loading), AppRoutes.home);
    expect(go(signedIn, hasFamily, AppRoutes.home), isNull);
  });

  test('family still loading waits on the loading screen', () {
    expect(go(signedIn, const AsyncLoading<Object?>(), '/'), AppRoutes.loading);
  });

  test('family load error parks the user on the loading screen', () {
    final err = AsyncError<Object?>('x', StackTrace.empty);
    expect(go(signedIn, err, '/'), AppRoutes.loading);
  });

  test('the join screen is open to a signed-in user without a family', () {
    expect(go(signedIn, noFamily, AppRoutes.join), isNull);
    expect(go(signedOut, noFamily, AppRoutes.join), AppRoutes.auth);
  });

  test('a signed-in user without a family can reach Delete account', () {
    // Otherwise someone who signs in and never sets up a family has no way to
    // delete their account from inside the app.
    expect(go(signedIn, noFamily, AppRoutes.deleteAccount), isNull);
    expect(go(signedOut, noFamily, AppRoutes.deleteAccount), AppRoutes.auth);
  });

  test('a user with a family is sent home from the join screen', () {
    expect(go(signedIn, hasFamily, AppRoutes.join), AppRoutes.home);
  });

  group('intro', () {
    String? goIntro(AsyncValue<String?> auth, String at, {bool seen = false}) =>
        redirectFor(
          auth: auth,
          family: noFamily,
          location: at,
          introSeen: seen,
        );

    test('signed out and unseen goes to the intro', () {
      expect(goIntro(signedOut, '/'), AppRoutes.intro);
      expect(goIntro(signedOut, AppRoutes.auth), AppRoutes.intro);
      expect(goIntro(signedOut, AppRoutes.intro), isNull);
    });

    test('signed out and seen goes to sign in, off the intro', () {
      expect(goIntro(signedOut, AppRoutes.intro, seen: true), AppRoutes.auth);
      expect(goIntro(signedOut, AppRoutes.auth, seen: true), isNull);
    });

    test('loading wins over the intro', () {
      expect(goIntro(loading, '/'), AppRoutes.loading);
    });

    test('signed in users never see the intro', () {
      expect(goIntro(signedIn, '/'), AppRoutes.familySetup);
      expect(
        redirectFor(
          auth: signedIn,
          family: hasFamily,
          location: AppRoutes.intro,
          introSeen: false,
        ),
        AppRoutes.home,
      );
    });
  });
}
