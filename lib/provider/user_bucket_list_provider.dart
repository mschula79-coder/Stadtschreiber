import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stadtschreiber/models/bucket_list.dart';
import 'package:stadtschreiber/provider/poi_selection_provider.dart';
import 'package:stadtschreiber/provider/supabase_user_state_provider.dart';
import 'package:stadtschreiber/repositories/bucket_list_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final bucketListRepositoryProvider = Provider<BucketListRepository>((ref) {
  return BucketListRepository(Supabase.instance.client);
});

final userBucketListProvider =
    AsyncNotifierProvider<UserBucketListNotifier, BucketList?>(
      UserBucketListNotifier.new,
    );

class UserBucketListNotifier extends AsyncNotifier<BucketList?> {
  bool _isUpdating = false;

  @override
  Future<BucketList?> build() async {
    final userId = ref.watch(supabaseUserStateProvider).userid.trim();

    if (userId.isEmpty) {
      return null;
    }

    final repository = ref.read(bucketListRepositoryProvider);

    return repository.fetchBucketList(userId);
  }

  BucketMode? _nextBucketMode(BucketMode? currentMode) {
    return switch (currentMode) {
      null => BucketMode.wannago,
      BucketMode.wannago => BucketMode.wasthere,
      BucketMode.wasthere => BucketMode.comeback,
      BucketMode.comeback => null,
    };
  }

  Future<void> toggleBucketMode(String poiId) async {
    if (_isUpdating) {
      return;
    }

    final userId = ref.read(supabaseUserStateProvider).userid.trim();

    if (userId.isEmpty) {
      throw StateError('Kein Benutzer angemeldet.');
    }

    _isUpdating = true;

    try {
      final bucketList = await future;

      if (bucketList == null) {
        throw StateError('Bucket List nicht vorhanden.');
      }

      final currentMode = bucketList.getPoiStatus(poiId);
      final nextMode = _nextBucketMode(currentMode);

      final repository = ref.read(bucketListRepositoryProvider);

      await repository.setBucketMode(
        userId: userId,
        poiId: poiId,
        mode: nextMode,
      );

      final updatedBucketList = await repository.fetchBucketList(userId);

      if (ref.read(supabaseUserStateProvider).userid.trim() != userId) {
        return;
      }

      state = AsyncData(updatedBucketList);
    } finally {
      _isUpdating = false;
    }
  }

  Future<void> setBucketMode(String poiId, BucketMode? newMode) async {
    if (_isUpdating) {
      return;
    }

    final userId = ref.read(supabaseUserStateProvider).userid.trim();

    if (userId.isEmpty) {
      throw StateError('Kein Benutzer angemeldet.');
    }

    _isUpdating = true;

    try {
      final bucketList = await future;

      if (bucketList == null) {
        throw StateError('Bucket List nicht vorhanden.');
      }

      final repository = ref.read(bucketListRepositoryProvider);

      await repository.setBucketMode(
        userId: userId,
        poiId: poiId,
        mode: newMode,
      );

      final updatedBucketList = await repository.fetchBucketList(userId);

      if (ref.read(supabaseUserStateProvider).userid.trim() != userId) {
        return;
      }

      state = AsyncData(updatedBucketList);
    } finally {
      _isUpdating = false;
    }
  }

  Future<void> toggleBucketModeForSelectedPois(BucketMode? newMode) async {
    if (_isUpdating) {
      return;
    }

    final selectedPois = ref.read(poiSelectionProvider).toList();
    final userId = ref.read(supabaseUserStateProvider).userid.trim();

    if (userId.isEmpty) {
      throw StateError('Kein Benutzer angemeldet.');
    }

    if (selectedPois.isEmpty) {
      return;
    }

    _isUpdating = true;

    try {
      final bucketList = await future;

      if (bucketList == null) {
        throw StateError('Bucket List nicht vorhanden.');
      }

      final repository = ref.read(bucketListRepositoryProvider);

      for (final poi in selectedPois) {
        await repository.setBucketMode(
          userId: userId,
          poiId: poi.id,
          mode: newMode,
        );
      }

      final updatedBucketList = await repository.fetchBucketList(userId);

      if (ref.read(supabaseUserStateProvider).userid.trim() != userId) {
        return;
      }

      state = AsyncData(updatedBucketList);
    } finally {
      _isUpdating = false;
    }
  }
}
