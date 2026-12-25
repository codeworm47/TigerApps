import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightclubchat/data/services/auth_service.dart';

void main() {
  test('signs in anonymously on first launch', () async {
    final auth = MockFirebaseAuth();

    final uid = await AuthService(auth).signInSilently();

    expect(uid, auth.currentUser!.uid);
    expect(auth.currentUser!.isAnonymous, isTrue);
  });

  test('reuses the existing user', () async {
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'u1', isAnonymous: true),
    );

    expect(await AuthService(auth).signInSilently(), 'u1');
  });
}
