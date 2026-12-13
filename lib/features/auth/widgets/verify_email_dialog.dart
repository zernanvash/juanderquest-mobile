import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_text.dart';
import '../providers/auth_provider.dart';

/// Beta #1/#2: lets a signed-in traveler whose email is still unverified get
/// a new code and verify, e.g. when a stamp claim answers
/// ACCOUNT_NOT_VERIFIED. Returns true once the email is verified.
Future<bool> showVerifyEmailDialog(BuildContext context, String email) async {
  final ok = await showPixelDialog<bool>(
    context: context,
    title: 'Verify your email',
    showClose: true,
    content: _VerifyEmailBody(email: email),
  );
  return ok == true;
}

class _VerifyEmailBody extends ConsumerStatefulWidget {
  const _VerifyEmailBody({required this.email});

  final String email;

  @override
  ConsumerState<_VerifyEmailBody> createState() => _VerifyEmailBodyState();
}

class _VerifyEmailBodyState extends ConsumerState<_VerifyEmailBody> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    final message =
        await ref.read(authProvider.notifier).resendSignupCode(widget.email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _isError = false;
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _message = 'Enter the 6-digit code from your email.';
        _isError = true;
      });
      return;
    }
    setState(() => _busy = true);
    final error = await ref
        .read(authProvider.notifier)
        .verifySignedInEmail(widget.email, code);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context, rootNavigator: true).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _message = error;
      _isError = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Stamp rewards need a verified email. We send a 6-digit code to '
          '${widget.email}.',
          style: PixelType.body(context, color: PixelPalette.ink),
        ),
        const SizedBox(height: 12),
        PixelTextField(
          plainFont: true,
          key: const ValueKey('verify_email_code'),
          controller: _code,
          label: '6-digit email code',
          hint: '123456',
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            _message!,
            key: const ValueKey('verify_email_message'),
            style: PixelType.small(context,
                color: _isError ? PixelPalette.red : PixelPalette.slate),
          ),
        ],
        const SizedBox(height: 12),
        PixelButton(
          key: const ValueKey('verify_email_submit'),
          expand: true,
          label: 'Verify',
          loading: _busy,
          onPressed: _busy ? null : _verify,
        ),
        const SizedBox(height: 8),
        PixelButton(
          key: const ValueKey('verify_email_send'),
          expand: true,
          variant: PixelButtonVariant.secondary,
          label: 'Send me a code',
          onPressed: _busy ? null : _send,
        ),
      ],
    );
  }
}
