import 'spot_model.dart';

/// A personalized lower-activity destination from `GET /spots/highlights`.
///
/// Mirrors the bounded public payload of `backend/src/spots/highlights.ts`;
/// the API never returns internal scores or actor history.
class HiddenGemModel {
  final String id;
  final String slug;
  final String name;
  final String municipality;
  final String? imageUrl;
  final String crowdStatus;
  final bool isHiddenGem;
  final String badgeLabel;
  final String reason;
  final double? distanceKm;
  final bool hasActiveQuest;

  const HiddenGemModel({
    required this.id,
    String? slug,
    required this.name,
    required this.municipality,
    this.imageUrl,
    this.crowdStatus = 'unknown',
    this.isHiddenGem = true,
    String? badgeLabel,
    this.reason = 'Discover somewhere different',
    this.distanceKm,
    this.hasActiveQuest = false,
  })  : slug = slug ?? id,
        badgeLabel = badgeLabel ??
            (isHiddenGem ? 'FEATURED · HIDDEN GEM' : 'FEATURED');

  factory HiddenGemModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final rawSlug = (json['slug'] as String?)?.trim();
    final slug = (rawSlug != null && rawSlug.isNotEmpty) ? rawSlug : id;
    final image = json['image_url'] as String?;
    final isHiddenGem = json['is_hidden_gem'] as bool? ?? true;
    final rawBadge = (json['badge_label'] as String?)?.trim();
    final badgeLabel = (rawBadge != null && rawBadge.isNotEmpty)
        ? rawBadge
        : (isHiddenGem ? 'FEATURED · HIDDEN GEM' : 'FEATURED');
    final rawDistance = json['distance_km'];
    final distanceKm = rawDistance is num ? rawDistance.toDouble() : null;
    final hasActiveQuest = json['has_active_quest'] as bool? ?? false;
    return HiddenGemModel(
      id: id,
      slug: slug,
      name: json['name'] as String? ?? '',
      municipality: json['municipality'] as String? ?? '',
      imageUrl: image != null && image.trim().isNotEmpty
          ? SpotModel.resolveImageUrl(image.trim())
          : null,
      crowdStatus: json['crowd_status'] as String? ?? 'unknown',
      isHiddenGem: isHiddenGem,
      badgeLabel: badgeLabel,
      reason: json['reason'] as String? ?? 'Discover somewhere different',
      distanceKm: distanceKm,
      hasActiveQuest: hasActiveQuest,
    );
  }

  /// Crowd copy stays honest: the backend only estimates, it never measures.
  String get crowdLabel => switch (crowdStatus) {
        'quiet' || 'estimated_quiet' => 'Estimated quiet',
        'moderate' || 'estimated_moderate' => 'Some activity reported',
        _ => 'Crowd level unknown',
      };
}
