import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseUserState {
  final UserProfile profile;
  final bool loading;

  const SupabaseUserState({required this.profile, required this.loading});

  factory SupabaseUserState.loggedOut() => const SupabaseUserState(
    profile: UserProfile(
      id: '',
      username: 'anonymous',
      email: '',
      role: 'guest',
    ),
    loading: false,
  );

  bool get isAdmin => profile.isAdmin;

  bool get isEditor => profile.isEditor;

  bool get isLocalGuide => profile.isLocalGuide;

  bool get isUser => profile.isUser;

  bool get isGuest => profile.isGuest;

  String get userid => profile.id;

  String get username => profile.username;
}

final supabaseUserStateProvider =
    NotifierProvider<SupabaseUserStateNotifier, SupabaseUserState>(
      SupabaseUserStateNotifier.new,
    );

class SupabaseUserStateNotifier extends Notifier<SupabaseUserState> {
  @override
  SupabaseUserState build() {
    final auth = Supabase.instance.client.auth;

    state = SupabaseUserState.loggedOut();

    final authSubscription = auth.onAuthStateChange.listen((data) {
      final event = data.event;
      final session = data.session;

      if ((event == AuthChangeEvent.signedIn ||
              event == AuthChangeEvent.initialSession) &&
          session?.user != null) {
        loadProfile();
      }

      if (event == AuthChangeEvent.signedOut) {
        state = SupabaseUserState.loggedOut();
      }
    });

    ref.onDispose(() {
      authSubscription.cancel();
    });

    return state;
  }

  Future<void> loadProfile() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      state = SupabaseUserState.loggedOut();
      return;
    }

    try {
      final json = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();

      final profile = UserProfile.fromJson(json);

      state = SupabaseUserState(profile: profile, loading: false);
    } catch (_) {
      state = SupabaseUserState.loggedOut();
    }
  }
}
