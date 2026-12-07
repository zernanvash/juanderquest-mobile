part of '../screens/quest_detail_screen.dart';

// Plan 131 C.3: split out of quest_detail_screen.dart.
extension _QuestHeroHeader on _DetailContentState {
  /// v0.3.1: the same top bar as destination details: back, save, share.
  /// It scrolls with the hero (a pinned bar covered the short landscape
  /// list under the bottom bar).
  Widget _topBar(BuildContext context, QuestModel quest, bool saved) =>
      KeyedSubtree(
        key: const Key('quest_pinned_bar'),
        child: PixelAppBar(
          title: '',
          onBack: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/dashboard');
            }
          },
          actions: [
            SpotLikeBarButton(
              key: const Key('quest_save_btn'),
              liked: saved,
              semanticLabel: saved
                  ? 'Remove ${quest.title} from saved'
                  : 'Save ${quest.title}',
              onPressed: () =>
                  ref.read(savedQuestsProvider.notifier).toggle(quest.id),
            ),
            PixelIconButton(
              key: const Key('quest_share_btn'),
              icon: StudioIcons.share,
              semanticLabel: 'Copy quest link',
              iconHeight: 20,
              onPressed: () => _shareQuest(quest),
            ),
          ],
        ),
      );

  Future<void> _shareQuest(QuestModel quest) async {
    final link = 'https://juanderquest.app/quests/${quest.id}';
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    // Plan 131 A.3.6: the pixel toast, not a raw SnackBar.
    showPixelToast(context, 'Quest link copied: $link');
  }

  /// v0.3.1: the title block fades from the photo into the brand dark brown.
  Widget _heroTitle(BuildContext context, PixelGrid grid, QuestModel quest,
      {required bool overPhoto}) {
    final sponsorRows = quest.funding?.sponsors ?? const [];
    final sponsorNames = [
      for (final s in sponsorRows)
        if ((s['name']?.toString().trim() ?? '').isNotEmpty)
          s['name'].toString().trim(),
    ];
    final firstLogo = sponsorRows
        .map((s) => s['logo']?.toString().trim() ?? '')
        .firstWhere((url) => url.isNotEmpty, orElse: () => '');
    return Container(
      key: const Key('quest_title_fade'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: overPhoto
              ? [
                  PixelPalette.woodNight.withValues(alpha: 0),
                  PixelPalette.woodNight.withValues(alpha: 0.72),
                  PixelPalette.woodNight.withValues(alpha: 0.94),
                ]
              : const [PixelPalette.wood, PixelPalette.woodNight],
          stops: overPhoto ? const [0, 0.38, 1] : null,
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        grid.px(3),
        overPhoto ? grid.px(16) : grid.px(2),
        grid.px(3),
        grid.px(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PixelTag(
            '${quest.categoryDisplay} · Eco-Quest',
            style: PixelBoxStyle.gold,
            textColor: PixelPalette.ink,
            maxWidth: grid.px(140),
          ),
          SizedBox(height: grid.px(1)),
          ShadowText(
            quest.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            shadow: PixelPalette.woodNight,
            style: PixelType.title(context, color: PixelPalette.cream),
          ),
          if (sponsorNames.isNotEmpty) ...[
            SizedBox(height: grid.px(1)),
            SponsoredByLine(
              key: const Key('quest_sponsored_by'),
              names: sponsorNames,
              logoUrl: firstLogo,
              textColor: PixelPalette.sunLight,
            ),
          ],
          SizedBox(height: grid.px(1)),
          Text(
            quest.locationName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PixelType.small(context, color: PixelPalette.woodLight),
          ),
          SizedBox(height: grid.px(2)),
          PixelButton(
            label: 'Directions',
            style: PixelBoxStyle.wood,
            textColor: PixelPalette.white,
            onPressed: _openDirections,
          ),
        ],
      ),
    );
  }

  Widget _hero(
    BuildContext context,
    PixelGrid grid,
    QuestModel quest,
    bool saved,
  ) {
    final isSofa = isMismatchedQuestPhoto(quest.imageUrl);
    final hasImage = !isSofa &&
        quest.imageUrl != null &&
        quest.imageUrl!.isNotEmpty &&
        (quest.imageUrl!.startsWith('http://') ||
            quest.imageUrl!.startsWith('https://'));
    if (!hasImage) {
      // Room for the pinned bar above the title.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Positioned.fill(child: _heroPlaceholder(context, quest)),
              Padding(
                padding: EdgeInsets.only(bottom: grid.px(4)),
                child: _topBar(context, quest, saved),
              ),
            ],
          ),
          _heroTitle(context, grid, quest, overPhoto: false),
        ],
      );
    }
    return SizedBox(
      height: 300,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.network(
              quest.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _heroPlaceholder(context, quest),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _heroTitle(context, grid, quest, overPhoto: true),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _topBar(context, quest, saved),
          ),
        ],
      ),
    );
  }

  /// No photo: the dither pattern only. The title panel already shows the
  /// town, and a centred marker sat behind that panel.
  Widget _heroPlaceholder(BuildContext context, QuestModel quest) =>
      const DitherBackground(
        top: PixelPalette.woodDeep,
        bottom: PixelPalette.wood,
      );
}
