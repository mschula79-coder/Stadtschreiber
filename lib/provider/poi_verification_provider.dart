import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final poiVerificationProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, poiId) async {
      final supabase = Supabase.instance.client;

      final poi = await supabase
          .from('pois')
          .select('verified_at, verified_by')
          .eq('id', poiId)
          .single();

      final verifiedBy = poi['verified_by'] as String?;

      String? username;

      if (verifiedBy != null) {
        final profile = await supabase
            .from('profiles')
            .select('username')
            .eq('id', verifiedBy)
            .maybeSingle();

        username = profile?['username'] as String?;
      }

      return {
        'verified_at': poi['verified_at'],
        'verified_by': verifiedBy,
        'username': username,
      };
    });
