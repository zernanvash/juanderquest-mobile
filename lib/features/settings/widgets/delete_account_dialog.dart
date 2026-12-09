import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_language.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../../core/services/push_service.dart';
import '../../auth/providers/auth_provider.dart';

/// Plan 133 WP-2: asks the traveler to type DELETE, then deletes the account
/// (`DELETE /me`), signs out and returns to the login page.
Future<void> showDeleteAccountDialog(BuildContext context, WidgetRef ref) {
  return showPixelDialog<void>(
    context: context,
    title: tr(context, en: 'Delete account?', tl: 'Burahin ang account?'),
    content: const DeleteAccountBody(),
    actions: const [],
    showClose: true,
  );
}

/// The dialog body (public for tests).
class DeleteAccountBody extends ConsumerStatefulWidget {
  const DeleteAccountBody({super.key});

  @override
  ConsumerState<DeleteAccountBody> createState() => _DeleteAccountBodyState();
}

class _DeleteAccountBodyState extends ConsumerState<DeleteAccountBody> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  bool get _confirmed => _input.text.trim() == 'DELETE';

  Future<void> _delete() async {
    if (!_confirmed || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // Stop push notifications while the session can still authenticate.
    try {
      await ref.read(pushServiceProvider).unregisterDevice();
    } catch (_) {}
    final error = await ref.read(authProvider.notifier).deleteAccount();
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context, rootNavigator: true).pop();
    if (messenger != null) {
      showPixelToastOn(messenger, 'Your account was deleted.');
    }
    router.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(context,
              en: 'This permanently removes your profile, sign-in methods and '
                  'linked wallet. Your name is removed from posts and '
                  'comments. Points records stay anonymous for audits. '
                  'This cannot be undone.',
              tl: 'Permanenteng mabubura ang iyong profile, mga paraan ng '
                  'pag-sign in at wallet. Hindi na ito maibabalik.'),
          style: PixelType.body(context, color: PixelPalette.wood),
        ),
        const SizedBox(height: 12),
        PixelTextField(
          key: const ValueKey('delete_account_input'),
          controller: _input,
          label: tr(context,
              en: 'Type DELETE to confirm', tl: 'I-type ang DELETE'),
          hint: 'DELETE',
          textCapitalization: TextCapitalization.characters,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!,
              style: PixelType.small(context, color: PixelPalette.red)),
        ],
        const SizedBox(height: 12),
        PixelButton(
          key: const ValueKey('delete_account_confirm'),
          label: _busy
              ? tr(context, en: 'Deleting...', tl: 'Binubura...')
              : tr(context,
                  en: 'Delete my account', tl: 'Burahin ang account ko'),
          variant: PixelButtonVariant.danger,
          expand: true,
          onPressed: _confirmed && !_busy ? _delete : null,
        ),
      ],
    );
  }
}
