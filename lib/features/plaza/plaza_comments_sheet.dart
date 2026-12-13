import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_language.dart';
import '../auth/providers/auth_provider.dart';
import '../../core/pixel/generated/pixel_palette.g.dart';
import '../../core/pixel/pixel_box.dart';
import '../../core/pixel/pixel_controls.dart';
import '../../core/pixel/pixel_feedback.dart';
import '../../core/pixel/pixel_grid.dart';
import '../../core/pixel/pixel_input.dart';
import '../../core/pixel/pixel_text.dart';
import '../cosmetics/widgets/cosmetic_avatar.dart';
import '../profile/providers/profile_hub_provider.dart';
import '../profile/widgets/avatar_report.dart';
import '../safety/user_blocks.dart';

class PlazaComment {
  const PlazaComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorHandle,
    this.authorAvatar,
    required this.body,
    this.canDelete = false,
    this.canReport = false,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorHandle;
  final String? authorAvatar;
  final String body;
  final bool canDelete;
  final bool canReport;

  factory PlazaComment.fromJson(Map<String, dynamic> json) {
    final author = json['author'] is Map
        ? Map<String, dynamic>.from(json['author'] as Map)
        : const <String, dynamic>{};
    return PlazaComment(
      id: '${json['id'] ?? ''}',
      authorId: '${author['user_id'] ?? ''}',
      authorName: author['display_name'] as String? ?? 'Explorer',
      authorHandle: author['handle'] as String?,
      authorAvatar: author['avatar_url'] as String?,
      body: json['body'] as String? ?? '',
      canDelete: json['can_delete'] == true,
      canReport: json['can_report'] == true,
    );
  }
}

/// Owner 2026-11-18 (Plaza "Comments back"). Calls [onCountChanged] with the
/// new number of comments after an add or delete.
Future<void> showPlazaComments(
  BuildContext context, {
  required String activityId,
  required ValueChanged<int> onCountChanged,
}) {
  // Plan 131 C.2: the shared pixel sheet (header, 48 dp close, keyboard
  // lift, safe area).
  return showPixelSheet<void>(
    context: context,
    title: tr(context, en: 'Comments', tl: 'Mga komento'),
    size: PixelSheetSize.tall,
    minHeightFactor: 0.5,
    scrollBody: false,
    builder: (_) =>
        _CommentsSheet(activityId: activityId, onCountChanged: onCountChanged),
  );
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet(
      {required this.activityId, required this.onCountChanged});

  final String activityId;
  final ValueChanged<int> onCountChanged;

  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _input = TextEditingController();
  List<PlazaComment>? _comments;
  String? _error;
  // Beta #38: SnackBars draw behind this modal sheet, so send/report results
  // are shown inside it.
  String? _notice;
  bool _needsPublicProfile = false;
  bool _sending = false;

  Dio get _dio => ref.read(apiClientProvider).dio;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await _dio.get(
          '/plaza/activities/${widget.activityId}/comments',
          queryParameters: {'limit': 50});
      final items = (res.data?['data']?['items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => PlazaComment.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (mounted) setState(() => _comments = items);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load comments.');
      }
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _notice = null;
      _needsPublicProfile = false;
    });
    try {
      final res = await _dio.post(
        '/plaza/activities/${widget.activityId}/comments',
        data: {'body': body, 'idempotency_key': const Uuid().v4()},
      );
      final data = res.data?['data'];
      if (data is Map) {
        final comment = PlazaComment.fromJson(Map<String, dynamic>.from(data));
        _input.clear();
        setState(() => _comments = [...?_comments, comment]);
        widget.onCountChanged(_comments!.length);
      }
    } on DioException catch (e) {
      if (mounted) {
        final error =
            e.response?.data is Map ? e.response!.data['error'] : null;
        final message = error is Map ? error['message'] as String? : null;
        setState(() {
          _notice = message ?? 'Could not post your comment.';
          _needsPublicProfile =
              error is Map && error['code'] == 'PUBLIC_PROFILE_REQUIRED';
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _makePublicAndSend() async {
    try {
      await setMyProfilePublic(ref, true);
    } catch (_) {
      if (mounted) setState(() => _notice = 'Could not save. Try again.');
      return;
    }
    if (mounted) await _send();
  }

  Future<void> _delete(PlazaComment comment) async {
    // Plan 131 C.2: deleting asks first.
    final confirmed = await showPixelDialog<bool>(
      context: context,
      title: tr(context, en: 'Delete comment?', tl: 'Burahin ang komento?'),
      message: tr(context,
          en: 'This cannot be undone.', tl: 'Hindi na ito maibabalik.'),
      actions: [
        Builder(
          builder: (dialogContext) => PixelButton(
            label: tr(context, en: 'Cancel', tl: 'Kanselahin'),
            variant: PixelButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
        ),
        Builder(
          builder: (dialogContext) => PixelButton(
            key: const ValueKey('plaza_comment_delete_confirm'),
            label: tr(context, en: 'Delete', tl: 'Burahin'),
            variant: PixelButtonVariant.danger,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dio.delete('/plaza/comments/${comment.id}');
      setState(() =>
          _comments = _comments?.where((c) => c.id != comment.id).toList());
      widget.onCountChanged(_comments?.length ?? 0);
    } catch (_) {
      if (mounted) setState(() => _notice = 'Could not delete the comment.');
    }
  }

  Future<void> _report(PlazaComment comment) async {
    try {
      await _dio.post('/plaza/comments/${comment.id}/report',
          data: {'reason': 'other'});
      if (mounted) {
        showPixelToast(
            context,
            tr(context,
                en: 'Thanks. A moderator will review it.',
                tl: 'Salamat. Susuriin ito ng moderator.'));
      }
    } catch (_) {
      if (mounted) setState(() => _notice = 'Could not send the report.');
    }
  }

  void _moreMenu(PlazaComment c) {
    final me = ref.read(authProvider).user?.id;
    final canBlock = me != null && c.authorId.isNotEmpty && c.authorId != me;
    void close() => Navigator.of(context, rootNavigator: true).pop();
    showPixelDialog<void>(
      context: context,
      title: tr(context, en: 'Comment', tl: 'Komento'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PixelButton(
            key: const ValueKey('plaza_comment_report'),
            label: tr(context, en: 'Report comment', tl: 'I-report'),
            variant: PixelButtonVariant.secondary,
            expand: true,
            onPressed: () {
              close();
              _report(c);
            },
          ),
          if (canBlock) ...[
            const SizedBox(height: 8),
            PixelButton(
              key: const ValueKey('plaza_comment_block'),
              label: tr(context,
                  en: 'Block ${c.authorName}', tl: 'I-block si ${c.authorName}'),
              variant: PixelButtonVariant.danger,
              expand: true,
              onPressed: () {
                close();
                confirmBlockUser(context, ref,
                    userId: c.authorId,
                    displayName: c.authorName,
                    handle: c.authorHandle);
              },
            ),
          ],
        ],
      ),
      actions: const [],
      showClose: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);
    // Plan 133 WP-2: comments by explorers you blocked stay hidden.
    final blocked = ref.watch(blockedUserIdsProvider);
    final comments = _comments
        ?.where((c) => !blocked.contains(c.authorId))
        .toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: _error != null
              ? Text(_error!,
                  style: PixelType.body(context, color: PixelPalette.red))
              : comments == null
                  ? const Center(child: PixelLoader(label: 'Loading'))
                  : comments.isEmpty
                      ? Text(
                          tr(context,
                              en: 'No comments yet. Say something nice!',
                              tl: 'Wala pang komento.'),
                          key: const ValueKey('plaza_comments_empty'),
                          style: PixelType.body(context,
                              color: PixelPalette.slate),
                        )
                      : ListView(
                          shrinkWrap: true,
                          children: [
                            for (final c in comments) _row(context, c),
                          ],
                        ),
        ),
        SizedBox(height: grid.px(2)),
        if (_notice != null) ...[
          Text(_notice!,
              key: const ValueKey('plaza_comment_notice'),
              style: PixelType.body(context, color: PixelPalette.red)),
          if (_needsPublicProfile)
            Align(
              alignment: Alignment.centerLeft,
              child: PixelButton(
                key: const ValueKey('plaza_comment_make_public'),
                label: tr(context,
                    en: 'Make my profile public',
                    tl: 'Gawing publiko ang profile'),
                variant: PixelButtonVariant.secondary,
                compact: true,
                onPressed: _makePublicAndSend,
              ),
            ),
          SizedBox(height: grid.px(1)),
        ],
        Row(
          children: [
            Expanded(
              child: PixelTextField(
                key: const ValueKey('plaza_comment_input'),
                controller: _input,
                hint: tr(context,
                    en: 'Add a comment', tl: 'Magdagdag ng komento'),
                textInputAction: TextInputAction.send,
              ),
            ),
            SizedBox(width: grid.px(2)),
            PixelButton(
              key: const ValueKey('plaza_comment_send'),
              label: tr(context, en: 'Send', tl: 'Ipadala'),
              onPressed: _sending ? null : _send,
            ),
          ],
        ),
        SizedBox(height: grid.px(2)),
      ],
    );
  }

  Widget _row(BuildContext context, PlazaComment c) {
    final grid = PixelGrid.of(context);
    return Padding(
      key: ValueKey('plaza_comment_${c.id}'),
      padding: EdgeInsets.symmetric(vertical: grid.px(1)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: c.authorId.isEmpty
                ? null
                : () => context.push(
                    '/profile/${Uri.encodeComponent(c.authorHandle ?? c.authorId)}'),
            child: CosmeticAvatar(
                name: c.authorName,
                imageUrl: c.authorAvatar,
                size: grid.px(10)),
          ),
          SizedBox(width: grid.px(2)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.authorName,
                    style: PixelType.small(context, color: PixelPalette.ink)),
                Text(c.body,
                    style: PixelType.body(context, color: PixelPalette.wood)),
              ],
            ),
          ),
          if (c.canDelete)
            PixelChip(
              tr(context, en: 'Delete', tl: 'Burahin'),
              style: PixelBoxStyle.parchment,
              textColor: PixelPalette.red,
              onTap: () => _delete(c),
            )
          else if (c.canReport)
            // Plan 133 WP-2: Report or Block, behind one small button.
            PixelIconButton(
              key: ValueKey('plaza_comment_more_${c.id}'),
              icon: profileMoreIcon,
              semanticLabel: 'More',
              iconHeight: 12,
              onPressed: () => _moreMenu(c),
            ),
        ],
      ),
    );
  }
}
