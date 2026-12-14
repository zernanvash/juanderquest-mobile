import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/home_recommended_quest_provider.dart';
import '../models/hidden_gem_model.dart';

Future<({double lat, double lng})?> _readPassiveLocation(Ref ref) async {
  try {
    final cached = ref.read(homeLastKnownLocationProvider).valueOrNull;
    if (cached != null) {
      return (
        lat: double.parse(cached.lat.toStringAsFixed(2)),
        lng: double.parse(cached.lng.toStringAsFixed(2)),
      );
    }
  } catch (_) {}
  try {
    final permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }
    final pos = await Geolocator.getLastKnownPosition();
    if (pos == null) return null;
    return (
      lat: double.parse(pos.latitude.toStringAsFixed(2)),
      lng: double.parse(pos.longitude.toStringAsFixed(2)),
    );
  } catch (_) {
    return null;
  }
}

/// Personalized Featured Hidden Gem recommendations for the Explore feed.
///
/// Personalization happens server-side from the authenticated token
/// (interests + server-saved/liked places) plus passive 2-decimal GPS when
/// location permission is already granted. Watching the user id makes the
/// card refetch when the traveler signs in or out.
final hiddenGemProvider = FutureProvider<List<HiddenGemModel>>((ref) async {
  ref.watch(authProvider.select((state) => state.user?.id));
  final loc = await _readPassiveLocation(ref);
  final queryParameters = loc == null
      ? null
      : <String, dynamic>{
          'lat': loc.lat,
          'lng': loc.lng,
        };
  final response = await ref.read(apiClientProvider).dio.get(
        '/spots/highlights',
        queryParameters: queryParameters,
      );
  final data = response.data;
  if (data is! Map || data['data'] is! List) return const [];
  return (data['data'] as List)
      .whereType<Map>()
      .map((item) => HiddenGemModel.fromJson(Map<String, dynamic>.from(item)))
      .where((gem) => gem.id.isNotEmpty && gem.name.isNotEmpty)
      .toList();
});
