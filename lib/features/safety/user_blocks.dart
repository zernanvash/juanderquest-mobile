import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_language.dart';
import '../../core/network/api_client.dart';
import '../../core/pixel/pixel_controls.dart';
import '../../core/pixel/pixel_feedback.dart';
import '../auth/providers/auth_provider.dart';

/// Plan 133 WP-2: an explorer you blocked (`GET /me/blocks`).
class BlockedUser {
  const BlockedUser({required this.id, required this.displayName, this.handle});

  final String id;
  final String displayName;
  final String? handle;

  static BlockedUser? fromJson(Map<String, dynamic> json) {
    final nested = json['user'];
    final user = nested is Map ? Map<String, dynamic>.from(nested) : json;
    final id = '${json['blocked_id'] ?? user['user_id'] ?? user['id'] ?? ''}';
    if (id.isEmpty) return null;
    final name = '${user['display_name'] ?? user['displayName'] ?? ''}'.trim();
    final handle = user['handle'] ?? user['username'];
    return BlockedUser(
      id: id,
      displayName: name.isEmpty ? 'An explorer' : name,
      handle: handle is String && handle.isNotEmpty ? handle : null,
    );
  }
}

/// The signed-in explorer's block list. Plaza posts and comments by these
/// explorers are hidden in the app as well as on the server.
class UserBlocksNotifier extends StateNotifier<AsyncValue<List<BlockedUser>>> {
  UserBlocksNotifier(this._api, {required bool signedIn})
      : super(const AsyncValue.data([])) {
    if (signedIn) load();
  }

  final ApiClient _api;

  Future<void> load() async {
    if (!state.hasValue) state = const AsyncValue.loading();
    try {
      final res = await _api.dio.get('/me/blocks');
      final data = res.data is Map ? res.data['data'] : null;
      final raw = data is List
          ? data
          : (data is Map ? (data['items'] ?? data['blocks']) : null);
      final list = <BlockedUser?>[
        for (final e in (raw is List ? raw : const []))
          if (e is Map) BlockedUser.fromJson(Map<String, dynamic>.from(e)),
      ].whereType<BlockedUser>().toList();
      if (mounted) state = AsyncValue.data(list);
    } catch (e, st) {
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  /// Returns null on success, else a message for the traveler.
  Future<String?> block(BlockedUser user) async {
    try {
      await _api.dio.post('/users/${Uri.encodeComponent(user.id)}/block');
      final current = state.valueOrNull ?? const <BlockedUser>[];
      if (!current.any((b) => b.id == user.id)) {
        state = AsyncValue.data([...current, user]);
      }
      return null;
    } on DioException catch (e) {
      final err = e.response?.data is Map ? e.response?.data['error'] : null;
      return (err is Map ? err['message'] as String? : null) ??
          'Could not block this explorer. Please try again.';
    } catch (_) {
      return 'Could not block this explorer. Please try again.';
    }
  }

  Future<bool> unblock(String userId) async {
    try {
      await _api.dio.delete('/users/${Uri.encodeComponent(userId)}/block');
      final current = state.valueOrNull ?? const <BlockedUser>[];
      state = AsyncValue.data(current.where((b) => b.id != userId).toList());
      return true;
    } catch (_) {
      return false;
    }
  }
}

final userBlocksProvider =
    StateNotifierProvider<UserBlocksNotifier, AsyncValue<List<BlockedUser>>>(
        (ref) {
  final signedIn = ref
      .watch(authProvider.select((s) => s.user?.id != null && s.token != null));
  return UserBlocksNotifier(ref.watch(apiClientProvider), signedIn: signedIn);
});

/// Ids of blocked explorers (empty when signed out or not loaded).
final blockedUserIdsProvider = Provider<Set<String>>((ref) {
  final list = ref.watch(userBlocksProvider).valueOrNull;
  return {for (final b in list ?? const <BlockedUser>[]) b.id};
});

/// Asks, then blocks [userId]. Returns true when the explorer was blocked.
Future<bool> confirmBlockUser(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String displayName,
  String? handle,
}) async {
  final name = displayName.trim().isEmpty ? 'this explorer' : displayName;
  final ok = await showPixelDialog<bool>(
    context: context,
    title: tr(context, en: 'Block $name?', tl: 'I-block si $name?'),
    message: tr(context,
        en: "You won't see their Plaza posts or comments, and you won't "
            'follow each other. You can unblock them in Settings.',
        tl: 'Hindi mo na makikita ang kanilang mga post at komento sa '
            'Plaza. Maaari mo silang i-unblock sa Settings.'),
    actions: [
      PixelButton(
        key: const ValueKey('block_user_cancel'),
        label: tr(context, en: 'Cancel', tl: 'Kanselahin'),
        variant: PixelButtonVariant.ghost,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
      ),
      PixelButton(
        key: const ValueKey('block_user_confirm'),
        label: tr(context, en: 'Block', tl: 'I-block'),
        variant: PixelButtonVariant.danger,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
    ],
  );
  if (ok != true) return false;
  final error = await ref
      .read(userBlocksProvider.notifier)
      .block(BlockedUser(id: userId, displayName: displayName, handle: handle));
  if (!context.mounted) return error == null;
  showPixelToast(
      context,
      error ??
          tr(context, en: '$name is blocked.', tl: 'Na-block na si $name.'));
  return error == null;
}
