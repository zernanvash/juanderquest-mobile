import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_release.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/pixel/generated/designer_art.g.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_art.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_nav.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/services/push_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../app_update/providers/app_update_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../cosmetics/widgets/cosmetic_avatar.dart';
import '../../dashboard/home_tips.dart';
import '../../dashboard/pixel/home_pixel_art.dart';
import '../../onboarding/page_tutorials.dart';
import '../../vote/pixel/wave3_art.dart';
import '../../../core/config/distribution.dart';
import '../../../core/config/policy_links.dart';
import '../../../core/utils/safe_url_launcher.dart';
import '../widgets/delete_account_dialog.dart';

/// Settings home: short categories that open their own pages, so a new
/// setting adds a row here instead of growing one long screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(pixelSettingsProvider);
    final notifier = ref.read(pixelSettingsProvider.notifier);
    final user = ref.watch(authProvider).user;
    final updateState = ref.watch(appUpdateProvider);
    final version =
        '${versionLabel(updateState.installedVersionName)} (${updateState.installedVersionCode})';
    return Theme(
      data: AppTheme.pixel,
      child: Builder(
        builder: (context) {
          final grid = PixelGrid.of(context);
          final canPop = Navigator.of(context).canPop();
          return Scaffold(
            backgroundColor: PixelPalette.paper,
            body: DitherBackground(
              top: PixelPalette.paper,
              bottom: PixelPalette.parchment,
              child: Column(
                children: [
                  PixelAppBar(
                    title: tr(context, en: 'Settings', tl: 'Mga Setting'),
                    onBack:
                        canPop ? () => Navigator.of(context).maybePop() : null,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        grid.gutter,
                        grid.px(3),
                        grid.gutter,
                        grid.px(8) + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _identity(context, grid, user),
                          _SettingsGroup(
                              title: tr(context, en: 'ACCOUNT', tl: 'ACCOUNT'),
                              tiles: [
                                _SettingsTile(
                                  key: const ValueKey('settings_interests'),
                                  pixelIcon: DesignerArt.heartLiked,
                                  title: tr(context,
                                      en: 'Travel interests',
                                      tl: 'Hilig sa Paglalakbay'),
                                  onTap: () =>
                                      context.push('/onboarding/interests'),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_email'),
                                  pixelIcon: DesignerArt.navProfile,
                                  title: tr(context, en: 'Email', tl: 'Email'),
                                  value: (user != null &&
                                          user.email.trim().isNotEmpty)
                                      ? user.email
                                      : tr(context,
                                          en: 'Not set', tl: 'Hindi nakatakda'),
                                  onTap: () =>
                                      context.push('/settings/change-email'),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_wallet'),
                                  pixelIcon: DesignerArt.gem,
                                  title: tr(context,
                                      en: 'Wallet & Blockchain',
                                      tl: 'Wallet at Blockchain'),
                                  // Keeps the testnet disclosure in one word.
                                  value: user?.hasBoundWallet == true
                                      ? user!.formattedWalletAddress
                                      : 'Testnet',
                                  onTap: () =>
                                      context.push('/transactions?tab=account'),
                                ),
                                // Plan 131 B.2: kept here; proof history has
                                // no other entry point in the app yet.
                                _SettingsTile(
                                  key: const ValueKey('settings_submissions'),
                                  pixelIcon: HomePixelArt.stampCheck,
                                  title: tr(context,
                                      en: 'My submissions',
                                      tl: 'Mga Isinumite'),
                                  onTap: () => context.push('/history'),
                                ),
                                // Plan 133 WP-2: explorers you blocked.
                                if (user != null)
                                  _SettingsTile(
                                    key: const ValueKey('settings_blocked'),
                                    pixelIcon: DesignerArt.navProfile,
                                    title: tr(context,
                                        en: 'Blocked explorers',
                                        tl: 'Mga Na-block'),
                                    onTap: () =>
                                        context.push('/settings/blocked'),
                                  ),
                              ]),
                          _SettingsGroup(
                              title: tr(context,
                                  en: 'PREFERENCES', tl: 'MGA KAGUSTUHAN'),
                              tiles: [
                                _SettingsTile(
                                  key: const ValueKey('settings_language'),
                                  pixelIcon: DesignerArt.juanChoice,
                                  title:
                                      tr(context, en: 'Language', tl: 'Wika'),
                                  value: settings.language.label,
                                  onTap: () =>
                                      _showLanguageDialog(context, ref),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_text_size'),
                                  pixelIcon: DesignerArt.search,
                                  title: tr(context,
                                      en: 'Text size', tl: 'Laki ng Teksto'),
                                  value: settings.textSize.label,
                                  onTap: () =>
                                      _showTextSizeDialog(context, ref),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_notifications'),
                                  pixelIcon: DesignerArt.notifBell,
                                  title: tr(context,
                                      en: 'Notifications', tl: 'Mga Abiso'),
                                  onTap: () =>
                                      context.push('/settings/notifications'),
                                ),
                                // Owner 2026-11-16: music and button sounds.
                                // Plan 131 B.2: real switches, no chevrons.
                                _SettingsToggle(
                                  key: const ValueKey('settings_music'),
                                  pixelIcon: DesignerArt.questMarker,
                                  title: tr(context, en: 'Music', tl: 'Musika'),
                                  value: settings.music,
                                  onChanged: notifier.setMusic,
                                ),
                                _SettingsToggle(
                                  key: const ValueKey('settings_sounds'),
                                  pixelIcon: DesignerArt.plazaTrophy,
                                  title: tr(context,
                                      en: 'Button sounds',
                                      tl: 'Tunog ng button'),
                                  value: settings.sounds,
                                  onChanged: notifier.setSounds,
                                ),
                                _SettingsToggle(
                                  key: const ValueKey('settings_reduce_motion'),
                                  pixelIcon: DesignerArt.navMap,
                                  title: tr(context,
                                      en: 'Reduce motion',
                                      tl: 'Bawasan ang galaw'),
                                  value: settings.reduceMotion,
                                  onChanged: notifier.setReduceMotion,
                                ),
                              ]),
                          _SettingsGroup(
                              title: tr(context,
                                  en: 'SYSTEM & ABOUT', tl: 'SISTEMA'),
                              tiles: [
                                // Owner 2026-11-04 / Plan 116: replay all page tutorials.
                                _SettingsTile(
                                  key: const ValueKey(
                                      'settings_replay_tutorial'),
                                  pixelIcon: Wave3Art.refresh,
                                  title: tr(context,
                                      en: 'Replay tutorials',
                                      tl: 'Ulitin ang mga Gabay'),
                                  onTap: () async {
                                    await ref
                                        .read(
                                            homeTipsControllerProvider.notifier)
                                        .resetForReplay();
                                    final replayAll = ref
                                        .read(tutorialCoordinatorProvider
                                            .notifier)
                                        .replayAll();
                                    if (context.mounted) {
                                      context.go('/dashboard');
                                    }
                                    await replayAll;
                                  },
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_updates'),
                                  pixelIcon: DesignerArt.navShop,
                                  title: tr(context,
                                      en: 'App updates', tl: 'Update ng App'),
                                  value: updateState.hasUpdate
                                      ? '$version · update'
                                      : version,
                                  highlight: updateState.hasUpdate,
                                  onTap: () =>
                                      context.push('/settings/updates'),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_about'),
                                  pixelIcon: DesignerArt.questionMark,
                                  title: tr(context,
                                      en: 'About JuanDerQuest & team',
                                      tl: 'Tungkol sa JuanDerQuest'),
                                  onTap: () => context.push('/about'),
                                ),
                                // Plan 133 WP-2: policy links open the website.
                                _SettingsTile(
                                  key: const ValueKey('settings_privacy'),
                                  pixelIcon: DesignerArt.questionMark,
                                  title: tr(context,
                                      en: 'Privacy notice',
                                      tl: 'Abiso sa Privacy'),
                                  onTap: () => launchSafeHttpsUrl(kPrivacyUrl),
                                ),
                                _SettingsTile(
                                  key: const ValueKey('settings_terms'),
                                  pixelIcon: DesignerArt.questionMark,
                                  title: tr(context,
                                      en: 'Terms of Service',
                                      tl: 'Mga Tuntunin'),
                                  onTap: () => launchSafeHttpsUrl(kTermsUrl),
                                ),
                                // Plan 133 WP-3: not in the Play build.
                                if (kDevToolsEnabled)
                                  _SettingsTile(
                                    key: const ValueKey('settings_developer'),
                                    pixelIcon: DesignerArt.navSettings,
                                    title: tr(context,
                                        en: 'Developer tools',
                                        tl: 'Developer Tools'),
                                    onTap: () =>
                                        context.push('/settings/developer'),
                                  ),
                              ]),
                          SizedBox(height: grid.px(4)),
                          PixelButton(
                            key: const ValueKey('settings_logout'),
                            label: tr(context,
                                en: 'Log Out of Account', tl: 'Mag-log Out'),
                            variant: PixelButtonVariant.danger,
                            expand: true,
                            onPressed: () async {
                              // Stop this phone receiving the account's notifications first,
                              // while the session can still authenticate the request.
                              await ref
                                  .read(pushServiceProvider)
                                  .unregisterDevice();
                              ref.read(authProvider.notifier).logout();
                              if (context.mounted) context.go('/');
                            },
                          ),
                          // Plan 133 WP-2: Play Store account deletion.
                          if (user != null) ...[
                            SizedBox(height: grid.px(3)),
                            PixelButton(
                              key: const ValueKey('settings_delete_account'),
                              label: tr(context,
                                  en: 'Delete account', tl: 'Burahin ang account'),
                              variant: PixelButtonVariant.ghost,
                              textColor: PixelPalette.red,
                              expand: true,
                              onPressed: () =>
                                  showDeleteAccountDialog(context, ref),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Plan 131 B.2: the identity card opens Edit Profile (the Dressing Room).
  Widget _identity(BuildContext context, PixelGrid grid, dynamic user) {
    final explorerTitle = (user?.explorer?.title as String?)?.trim() ?? '';
    return Semantics(
      button: true,
      label: tr(context, en: 'Edit profile', tl: 'Baguhin ang profile'),
      child: GestureDetector(
        key: const ValueKey('settings_identity'),
        behavior: HitTestBehavior.opaque,
        // Not '/profile/edit': pushing a profile-shell route from Settings
        // (a root route) rendered a blank screen (beta #11).
        onTap: () => context.push('/settings/appearance?tab=info'),
        child: PixelPanel(
          style: PixelBoxStyle.parchment,
          child: Row(
            children: [
              CosmeticAvatar(
                name: user?.displayName ?? 'Traveler',
                imageUrl: user?.avatarUrl,
                size: 44,
                frame: user?.cosmetics?['frame']?['asset']
                    as Map<String, dynamic>?,
              ),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? 'Juan Dela Cruz',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.title(context),
                    ),
                    Text(
                      explorerTitle.isEmpty ? 'Explorer' : explorerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.small(
                        context,
                        color: PixelPalette.greenDark,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: grid.px(1)),
              Text(
                tr(context, en: 'Edit ›', tl: 'Baguhin ›'),
                style: PixelType.title(context, color: PixelPalette.woodMid),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context, WidgetRef ref) {
    final current = ref.read(pixelSettingsProvider).language;
    showPixelDialog(
      context: context,
      title: tr(context, en: 'Language', tl: 'Wika'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in AppLanguage.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: PixelButton(
                key: ValueKey('settings_language_${option.name}'),
                label: option == current ? '* ${option.label}' : option.label,
                variant: option == current
                    ? PixelButtonVariant.primary
                    : PixelButtonVariant.secondary,
                expand: true,
                onPressed: () {
                  ref.read(pixelSettingsProvider.notifier).setLanguage(option);
                  Navigator.of(context, rootNavigator: true).pop();
                },
              ),
            ),
        ],
      ),
      actions: [
        PixelButton(
          label: tr(context, en: 'Close', tl: 'Isara'),
          variant: PixelButtonVariant.secondary,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ],
    );
  }

  void _showTextSizeDialog(BuildContext context, WidgetRef ref) {
    final current = ref.read(pixelSettingsProvider).textSize;
    showPixelDialog(
      context: context,
      title: 'Text size',
      message:
          'Choose how text scales across the app. Follow phone adapts automatically to your system font setting.',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in PixelTextSize.values) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: PixelButton(
                key: ValueKey('settings_text_size_${option.name}'),
                label: option == current ? '* ${option.label}' : option.label,
                variant: option == current
                    ? PixelButtonVariant.primary
                    : PixelButtonVariant.secondary,
                expand: true,
                onPressed: () {
                  ref.read(pixelSettingsProvider.notifier).setTextSize(option);
                  Navigator.of(context, rootNavigator: true).pop();
                },
              ),
            ),
          ],
        ],
      ),
      actions: [
        PixelButton(
          label: 'Close',
          variant: PixelButtonVariant.secondary,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
      ],
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.tiles});

  final String title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return Padding(
      padding: EdgeInsets.only(top: grid.px(3)),
      child: PixelPanel(
        style: PixelBoxStyle.parchment,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PixelSectionTitle(title),
            SizedBox(height: grid.px(1)),
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0)
                Container(height: grid.unit, color: PixelPalette.paperDim),
              tiles[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    super.key,
    required this.pixelIcon,
    required this.title,
    this.value,
    required this.onTap,
    this.highlight = false,
  });

  final PixelArt pixelIcon;
  final String title;

  /// Plan 93b WP-8: one line per row; only status rows show a short value.
  final String? value;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _SettingsRow(
        pixelIcon: pixelIcon,
        title: title,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null) ...[
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: PixelType.small(
                      context,
                      color: highlight
                          ? PixelPalette.greenDark
                          : PixelPalette.slate,
                    ),
                  ),
                ),
              ),
              SizedBox(width: grid.px(1)),
            ],
            Text(
              '>',
              style: PixelType.title(context, color: PixelPalette.woodMid),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plan 131 B.2: an on/off setting with a real switch (the row toggles too).
class _SettingsToggle extends StatelessWidget {
  const _SettingsToggle({
    super.key,
    required this.pixelIcon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final PixelArt pixelIcon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: _SettingsRow(
        pixelIcon: pixelIcon,
        title: title,
        trailing: PixelSwitch(
          value: value,
          semanticLabel: title,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Shared row geometry: 48 dp tall, 24 dp icon box so titles line up.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.pixelIcon,
    required this.title,
    required this.trailing,
  });

  final PixelArt pixelIcon;
  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: grid.px(1)),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 24,
              child: Center(child: PixelIconFit(pixelIcon, box: 20)),
            ),
            SizedBox(width: grid.px(2)),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PixelType.title(context),
              ),
            ),
            SizedBox(width: grid.px(1)),
            Flexible(child: trailing),
          ],
        ),
      ),
    );
  }
}
