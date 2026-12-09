import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_release.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_background.dart';
import '../../../core/pixel/pixel_texture.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/update_classification.dart';
import '../providers/app_update_provider.dart';
import '../providers/startup_update_controller.dart';
import 'app_announcement_banner.dart';
import '../../../core/config/distribution.dart';

class StartupUpdateGate extends ConsumerWidget {
  final Widget child;

  const StartupUpdateGate({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gateState = ref.watch(startupUpdateControllerProvider);
    final updateState = ref.watch(appUpdateProvider);

    final updateLatest = updateState.latestVersion;
    if (gateState.isReady &&
        updateLatest != null &&
        updateLatest.effectiveMinSupportedBuild >
            updateState.installedVersionCode) {
      return Theme(
        data: AppTheme.pixel,
        child: _BaseRequiredView(
          state: gateState.copyWith(
            phase: GatePhase.baseRequired,
            latestVersion: updateLatest,
            installedVersionCode: updateState.installedVersionCode,
            isMandatory: true,
          ),
        ),
      );
    }

    // If gate is ready, render main application wrapped with announcement host.
    if (gateState.isReady) {
      return AppAnnouncementHost(child: child);
    }

    return Theme(
      data: AppTheme.pixel,
      child: gateState.phase == GatePhase.baseRequired
          ? _BaseRequiredView(state: gateState)
          : _StartupLoadingView(state: gateState),
    );
  }
}

class _StartupLoadingView extends StatelessWidget {
  final StartupGateState state;

  const _StartupLoadingView({required this.state});

  @override
  Widget build(BuildContext context) {
    return JdqSplash(
      message: state.statusMessage,
      indicator: state.phase == GatePhase.downloading
          ? SizedBox(
              width: 220,
              child: PixelProgressBar(
                value:
                    (state.progress > 0 ? state.progress : 0.0).clamp(0.0, 1.0),
                color: PixelPalette.sun,
              ),
            )
          : null,
      footer: PixelPanel(
        style: PixelBoxStyle.slot,
        sunken: true,
        padding: 1,
        child: Text(
          '${versionLabel(state.installedVersionName)} (Build ${state.installedVersionCode})',
          style: PixelType.small(context, color: PixelPalette.ink),
        ),
      ),
    );
  }
}

/// The one loading screen (owner 2026-11-17: the app showed two different
/// loading screens, the old then the new). The startup gate and the router's
/// "restoring your account" step both use it, so only the message changes.
class JdqSplash extends StatelessWidget {
  const JdqSplash({
    super.key,
    required this.message,
    this.indicator,
    this.footer,
  });

  final String message;

  /// Replaces the pixel loader (the download bar while updating).
  final Widget? indicator;

  /// Pinned to the bottom so the centre never moves when it is absent.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PixelPalette.ink,
      body: DitherBackground(
        top: PixelPalette.ink,
        bottom: PixelPalette.slate,
        // Owner 2026-11-17: the loading screen keeps the classic bands.
        style: PixelTextureStyle.classic,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // The real logo (owner 2026-11-04: "the logo is not visible").
                      Image.asset(
                        'assets/images/logo.png',
                        width: 200,
                        filterQuality: FilterQuality.medium,
                        semanticLabel: 'JuanDerQuest',
                      ),
                      const SizedBox(height: 24),
                      ShadowText(
                        'JUANDERQUEST',
                        textAlign: TextAlign.center,
                        style:
                            PixelType.title(context, color: PixelPalette.sun),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Community-Powered Travel & Discovery',
                        textAlign: TextAlign.center,
                        style: PixelType.body(context,
                            color: PixelPalette.paperDim),
                      ),
                      const SizedBox(height: 36),
                      indicator ?? const PixelLoader(),
                      const SizedBox(height: 16),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style:
                            PixelType.body(context, color: PixelPalette.white),
                      ),
                    ],
                  ),
                ),
              ),
              if (footer != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(child: footer),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BaseRequiredView extends StatelessWidget {
  final StartupGateState state;

  const _BaseRequiredView({required this.state});

  Future<void> _openDownloadUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        showPixelToast(context, 'Could not open download link: $url');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Plan 133 WP-3: Play builds update from the Play Store, never an APK link.
    final downloadUrl = kPlayDistribution
        ? kPlayStoreUrl
        : state.latestVersion?.downloadUrl ??
            'https://github.com/zernanvash/juanderquest-mobile/releases/latest/download/juanderquest-latest.apk';
    final minBuild = state.latestVersion?.effectiveMinSupportedBuild ?? 1;

    return Scaffold(
      backgroundColor: PixelPalette.ink,
      body: DitherBackground(
        top: PixelPalette.ink,
        bottom: PixelPalette.slate,
        // Owner 2026-11-17: the loading screen keeps the classic bands.
        style: PixelTextureStyle.classic,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const PixelPanel(
                    style: PixelBoxStyle.red,
                    padding: 3,
                    child: Icon(
                      Icons.system_update_rounded,
                      size: 40,
                      color: PixelPalette.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ShadowText(
                    'PLATFORM UPDATE REQUIRED',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: PixelType.title(context, color: PixelPalette.white),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'A new base platform version of JuanDerQuest (v${state.latestVersion?.versionName ?? 'latest'}) is required for updated native plugins and system security.',
                    textAlign: TextAlign.center,
                    style:
                        PixelType.body(context, color: PixelPalette.paperDim),
                  ),
                  if (minBuild > state.installedVersionCode) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Minimum required: Build $minBuild · Installed: Build ${state.installedVersionCode}',
                      textAlign: TextAlign.center,
                      style: PixelType.small(context, color: PixelPalette.gold),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (state.latestVersion?.changelog != null &&
                      state.latestVersion!.changelog.isNotEmpty) ...[
                    PixelPanel(
                      style: PixelBoxStyle.slot,
                      sunken: true,
                      padding: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            "WHAT'S NEW:",
                            style: PixelType.small(
                              context,
                              color: PixelPalette.gold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.latestVersion!.changelog,
                            style: PixelType.body(
                              context,
                              color: PixelPalette.paper,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  PixelButton(
                    expand: true,
                    onPressed: () => _openDownloadUrl(context, downloadUrl),
                    label: 'DOWNLOAD BASE APK',
                    variant: PixelButtonVariant.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
