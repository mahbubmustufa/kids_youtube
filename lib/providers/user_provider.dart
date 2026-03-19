import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

class UserNotifier extends Notifier<GoogleSignInAccount?> {
  @override
  GoogleSignInAccount? build() => null;

  void setUser(GoogleSignInAccount? user) {
    state = user;
  }
}

final userProvider = NotifierProvider<UserNotifier, GoogleSignInAccount?>(UserNotifier.new);
