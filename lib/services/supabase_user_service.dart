import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart'; 

Future<UserProfile> loadSupabaseUserProfile() async {
  final authUser =
      Supabase.instance.client.auth.currentUser;

  if (authUser == null) {
    return const UserProfile(
      id: '',
      username: 'Guest',
      email: '',
      role: 'guest',
    );
  }

  final response =
      await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', authUser.id)
          .single();

  return UserProfile.fromJson(response);
}
