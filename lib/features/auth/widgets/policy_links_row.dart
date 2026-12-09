import 'package:flutter/material.dart';

import '../../../core/config/policy_links.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/utils/safe_url_launcher.dart';

/// Plan 133 WP-2: tappable Terms of Service and Privacy notice links.
class PolicyLinksRow extends StatelessWidget {
  const PolicyLinksRow({super.key});

  @override
  Widget build(BuildContext context) {
    Widget link(String key, String label, String url) => Semantics(
          link: true,
          button: true,
          child: InkWell(
            key: ValueKey(key),
            onTap: () => launchSafeHttpsUrl(url),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                label,
                style: PixelType.small(context, color: PixelPalette.blue)
                    .copyWith(decoration: TextDecoration.underline),
              ),
            ),
          ),
        );
    return Wrap(
      spacing: 12,
      children: [
        link('policy_terms_link', 'Terms of Service', kTermsUrl),
        link('policy_privacy_link', 'Privacy notice', kPrivacyUrl),
      ],
    );
  }
}
