import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pixel/pixel_feedback.dart';
import '../../../core/pixel/pixel_text_3d.dart';
import '../../../core/pixel/generated/pixel_palette.g.dart';
import '../../../core/pixel/pixel_ink.dart';
import '../../../core/pixel/pixel_box.dart';
import '../../../core/pixel/pixel_controls.dart';
import '../../../core/pixel/pixel_grid.dart';
import '../../../core/pixel/pixel_input.dart';
import '../../../core/pixel/pixel_text.dart';
import '../../auth/providers/auth_provider.dart';
import '../theater/theater_panel.dart';

/// One field log ("comment") on a destination, as returned by
/// `GET /spots/:id/comments`.
class SpotComment {
  final String id;
  final String authorName;
  final String? authorBadge;
  final String tag;
  final String content;
  final int helpfulCount;
  final DateTime? createdAt;
  final bool verifiedVisit;

  /// v0.3.1: the author's id (to offer Edit/Delete) and whether it was edited.
  final String? userId;
  final bool edited;

  const SpotComment({
    required this.id,
    required this.authorName,
    this.authorBadge,
    required this.tag,
    required this.content,
    required this.helpfulCount,
    this.createdAt,
    this.verifiedVisit = false,
    this.userId,
    this.edited = false,
  });

  factory SpotComment.fromJson(Map<String, dynamic> j) => SpotComment(
        id: '${j['id']}',
        authorName: (j['author_name'] as String?)?.trim().isNotEmpty == true
            ? j['author_name'] as String
            : 'Explorer',
        authorBadge: j['author_badge'] as String?,
        tag: j['tag'] as String? ?? 'general',
        content: j['content'] as String? ?? '',
        helpfulCount: (j['helpful_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse('${j['created_at']}'),
        verifiedVisit: j['is_verified_visit'] == true,
        userId: j['user_id'] as String?,
        edited: j['edited_at'] != null,
      );

  SpotComment copyWith({int? helpfulCount, String? content, bool? edited}) =>
      SpotComment(
        id: id,
        authorName: authorName,
        authorBadge: authorBadge,
        tag: tag,
        content: content ?? this.content,
        helpfulCount: helpfulCount ?? this.helpfulCount,
        createdAt: createdAt,
        verifiedVisit: verifiedVisit,
        userId: userId,
        edited: edited ?? this.edited,
      );
}

/// Comment tags offered by the API (`createFieldLogSchema`).
const spotCommentTags = <String, String>{
  'general': 'General',
  'local_tip': 'Local tip',
  'food_find': 'Food find',
  'heritage': 'Heritage',
  'tide_condition': 'Tide / sea',
  'gear_alert': 'What to bring',
  'eco_watch': 'Eco watch',
};

/// v0.3.1: note report reasons (`reportNoteSchema`).
const noteReportReasons = <String, String>{
  'spam': 'Spam',
  'offensive': 'Offensive',
  'false_info': 'False information',
  'other': 'Something else',
};

/// Report reasons offered by the API (`createReportSchema`).
const spotReportReasons = <String, String>{
  'inaccurate_location': 'The location is wrong',
  'site_closed_or_hazard': 'Closed or unsafe',
  'misleading_photo': 'Misleading photo',
  'spam_or_scam': 'Spam or scam',
  'environmental_concern': 'Environmental concern',
  'other': 'Something else',
};

String _relative(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

String _errorText(Object e, String fallback) {
  if (e is DioException) {
    final body = e.response?.data;
    if (body is Map && body['error'] is Map) {
      final m = (body['error'] as Map)['message'];
      if (m is String && m.isNotEmpty) return m;
    }
  }
  return fallback;
}

/// Likes, comments ("explorer notes") and problem reports for a destination —
/// restyled for the pixel theater layout.
class SpotCommunitySection extends ConsumerStatefulWidget {
  final String spotId;
  final String spotName;

  const SpotCommunitySection({
    super.key,
    required this.spotId,
    required this.spotName,
  });

  @override
  ConsumerState<SpotCommunitySection> createState() =>
      _SpotCommunitySectionState();
}

class _SpotCommunitySectionState extends ConsumerState<SpotCommunitySection> {
  final _composer = TextEditingController();
  List<SpotComment> _comments = const [];
  final Set<String> _helpfulVoted = {};
  bool _loading = true;
  String? _loadError;
  bool _posting = false;
  String _tag = 'general';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  Dio get _dio => ref.read(apiClientProvider).dio;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final res = await _dio.get('/spots/${widget.spotId}/comments');
      final data = res.data is Map ? res.data['data'] : null;
      final list = data is List ? data : const [];
      if (!mounted) return;
      setState(() {
        _comments = [
          for (final c in list)
            if (c is Map) SpotComment.fromJson(Map<String, dynamic>.from(c)),
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Notes could not load.';
      });
    }
  }

  Future<void> _post() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _posting) return;
    setState(() => _posting = true);
    try {
      final res = await _dio.post(
        '/spots/${widget.spotId}/comments',
        data: {'content': text, 'tag': _tag},
      );
      final data = res.data is Map ? res.data['data'] : null;
      if (!mounted) return;
      _composer.clear();
      setState(() {
        if (data is Map) {
          _comments = [
            SpotComment.fromJson(Map<String, dynamic>.from(data)),
            ..._comments,
          ];
        }
        _tag = 'general';
      });
      FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) _snack(_errorText(e, 'Your note was not posted.'));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _markHelpful(SpotComment c) async {
    final me = ref.read(authProvider).user?.id;
    if (me != null && c.userId == me) return;
    if (_helpfulVoted.contains(c.id)) return;
    setState(() => _helpfulVoted.add(c.id));
    try {
      final res =
          await _dio.post('/spots/${widget.spotId}/comments/${c.id}/helpful');
      final data = res.data is Map ? res.data['data'] : null;
      final count =
          data is Map ? (data['helpful_count'] as num?)?.toInt() : null;
      if (!mounted) return;
      setState(() {
        _comments = [
          for (final x in _comments)
            x.id == c.id
                ? x.copyWith(helpfulCount: count ?? x.helpfulCount + 1)
                : x,
        ];
      });
    } catch (e) {
      if (mounted) {
        setState(() => _helpfulVoted.remove(c.id));
        _snack(_errorText(e, 'Could not mark as helpful.'));
      }
    }
  }

  /// v0.3.1: the "..." menu on a note. Authors edit or delete; others report.
  Future<void> _noteMenu(SpotComment c) async {
    final me = ref.read(authProvider).user?.id;
    if (me == null) {
      _snack('Sign in to edit or report notes.');
      return;
    }
    final mine = c.userId == me;
    final choice = await showPixelSheet<String>(
      context: context,
      title: mine ? 'Your note' : 'Report note',
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mine) ...[
            PixelButton(
              key: const ValueKey('note_edit'),
              label: 'Edit note',
              variant: PixelButtonVariant.secondary,
              onPressed: () => Navigator.of(sheet).pop('edit'),
            ),
            const SizedBox(height: 8),
            PixelButton(
              key: const ValueKey('note_delete'),
              label: 'Delete note',
              variant: PixelButtonVariant.danger,
              onPressed: () => Navigator.of(sheet).pop('delete'),
            ),
          ] else
            for (final r in noteReportReasons.entries) ...[
              PixelButton(
                key: ValueKey('note_report_${r.key}'),
                label: 'Report: ${r.value}',
                variant: PixelButtonVariant.secondary,
                onPressed: () => Navigator.of(sheet).pop('report:${r.key}'),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'edit') return _editNote(c);
    if (choice == 'delete') return _deleteNote(c);
    if (choice.startsWith('report:')) {
      return _reportNote(c, choice.substring(7));
    }
  }

  Future<void> _editNote(SpotComment c) async {
    final controller = TextEditingController(text: c.content);
    final text = await showPixelDialog<String>(
      context: context,
      title: 'Edit note',
      content: PixelTextField(
        key: const ValueKey('note_edit_field'),
        controller: controller,
        maxLines: 4,
        autofocus: true,
        helperText: 'Up to 1000 characters.',
      ),
      actions: [
        PixelButton(
          key: const ValueKey('note_edit_save'),
          label: 'Save',
          onPressed: () {
            final text = controller.text.trim();
            if (text.length > 1000) {
              showPixelToast(context, 'Notes are up to 1000 characters.');
              return;
            }
            Navigator.of(context, rootNavigator: true).pop(text);
          },
        ),
      ],
    );
    controller.dispose();
    if (text == null || text.isEmpty || text == c.content || !mounted) return;
    try {
      await _dio.patch('/spots/${widget.spotId}/comments/${c.id}',
          data: {'content': text});
      if (!mounted) return;
      setState(() => _comments = [
            for (final x in _comments)
              x.id == c.id ? x.copyWith(content: text, edited: true) : x,
          ]);
    } catch (e) {
      if (mounted) _snack(_errorText(e, 'Your note was not saved.'));
    }
  }

  Future<void> _deleteNote(SpotComment c) async {
    final ok = await showPixelDialog<bool>(
      context: context,
      title: 'Delete this note?',
      message: 'It is removed for everyone.',
      actions: [
        PixelButton(
          key: const ValueKey('note_delete_confirm'),
          label: 'Delete',
          variant: PixelButtonVariant.danger,
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (ok != true || !mounted) return;
    try {
      await _dio.delete('/spots/${widget.spotId}/comments/${c.id}');
      if (!mounted) return;
      setState(() => _comments = _comments.where((x) => x.id != c.id).toList());
    } catch (e) {
      if (mounted) _snack(_errorText(e, 'The note was not deleted.'));
    }
  }

  Future<void> _reportNote(SpotComment c, String reason) async {
    try {
      final res = await _dio.post(
          '/spots/${widget.spotId}/comments/${c.id}/report',
          data: {'reason': reason});
      final data = res.data is Map ? res.data['data'] : null;
      if (!mounted) return;
      if (data is Map && data['hidden'] == true) {
        setState(
            () => _comments = _comments.where((x) => x.id != c.id).toList());
      }
      _snack('Thanks. The note was reported.');
    } catch (e) {
      if (mounted) _snack(_errorText(e, 'The report was not sent.'));
    }
  }

  void _snack(String text) => showPixelToast(context, text);

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);

    return TheaterPanel(
      child: Column(
        key: const ValueKey('spot_community'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          const PixelSectionTitle(
            'NOTES',
            colors: PixelText3DColors.cream,
          ),
          SizedBox(height: grid.px(1)),
          Text(
            'Tips and updates from people who visited.',
            style: PixelType.body(context, color: PixelPalette.mist),
          ),
          SizedBox(height: grid.px(2)),

          // Note Composer
          _buildComposer(grid),

          SizedBox(height: grid.px(3)),

          // Notes List / State
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: PixelLoader(label: 'Loading notes'),
              ),
            )
          else if (_loadError != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _loadError!,
                    style: PixelType.small(context, color: PixelPalette.red),
                  ),
                ),
                PixelButton(
                  label: 'RETRY',
                  variant: PixelButtonVariant.ghost,
                  onPressed: _load,
                ),
              ],
            )
          else if (_comments.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: grid.px(2)),
              child: Center(
                child: Text(
                  'No notes yet. Be the first to share a tip.',
                  textAlign: TextAlign.center,
                  style: PixelType.body(context, color: PixelPalette.mist),
                ),
              ),
            )
          else
            for (final c in _comments) ...[
              _buildCommentItem(c, grid),
              if (c != _comments.last)
                Container(
                  height: grid.unit,
                  color: PixelPalette.paper.withValues(alpha: 0.18),
                ),
            ],
        ],
      ),
    );
  }

  Widget _buildComposer(PixelGrid grid) {
    return PixelPanel(
      style: PixelBoxStyle.inkDialogue.copyWith(
        fill: PixelPalette.ink,
        outline: PixelPalette.paper,
        corner: 2,
        shadowPx: 0,
      ),
      padding: 1,
      child: Padding(
        padding: EdgeInsets.all(grid.px(2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('spot_comment_input'),
              controller: _composer,
              minLines: 2,
              maxLines: 4,
              maxLength: 1000,
              style: PixelType.body(context, color: PixelPalette.paper),
              decoration: InputDecoration(
                filled: true,
                fillColor: PixelPalette.ink,
                contentPadding: EdgeInsets.all(grid.px(1.5)),
                hintText: 'Share a tip for other explorers…',
                hintStyle: PixelType.body(context, color: PixelInk.muted),
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: PixelPalette.stone, width: 2),
                ),
                enabledBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: PixelPalette.stone, width: 2),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                  borderSide: BorderSide(color: PixelPalette.gold, width: 2),
                ),
                counterText: '',
              ),
            ),
            SizedBox(height: grid.px(1)),
            Wrap(
              key: const ValueKey('spot_comment_tag'),
              spacing: grid.px(1),
              runSpacing: grid.px(1),
              children: [
                for (final e in spotCommentTags.entries)
                  GestureDetector(
                    key: ValueKey('spot_comment_tag_${e.key}'),
                    onTap: () => setState(() => _tag = e.key),
                    child: PixelChip(
                      e.value.toUpperCase(),
                      style: _tag == e.key
                          ? PixelBoxStyle.gold
                          : PixelBoxStyle.slot,
                      // Plan 101: readable on the pale chip.
                      textColor: PixelPalette.ink,
                    ),
                  ),
              ],
            ),
            SizedBox(height: grid.px(1)),
            Align(
              alignment: Alignment.centerRight,
              child: PixelButton(
                key: const ValueKey('spot_comment_post'),
                label: _posting ? 'POSTING…' : 'POST NOTE',
                variant: PixelButtonVariant.primary,
                onPressed: _posting ? null : _post,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentItem(SpotComment c, PixelGrid grid) {
    final voted = _helpfulVoted.contains(c.id);

    // Plan 101: one panel per section; each note is a plain row.
    return Padding(
      padding: EdgeInsets.symmetric(vertical: grid.px(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  c.authorName.toUpperCase(),
                  style: PixelType.label(context, color: PixelPalette.paper)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (c.verifiedVisit) ...[
                SizedBox(width: grid.px(1)),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PixelChip(
                    'VERIFIED VISIT',
                    style: PixelBoxStyle.green,
                    textColor: PixelPalette.white,
                  ),
                ),
              ],
              // v0.3.1: edit / delete (author) or report (everyone else).
              Semantics(
                button: true,
                label: 'Note options',
                child: InkWell(
                  key: ValueKey('note_more_${c.id}'),
                  onTap: () => _noteMenu(c),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.more_horiz, color: PixelPalette.paper),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: grid.px(0.5)),
          Text(
            '${spotCommentTags[c.tag]?.toUpperCase() ?? 'GENERAL'} · ${_relative(c.createdAt).toUpperCase()}${c.edited ? ' · EDITED' : ''}',
            style: PixelType.labelSmall(context, color: PixelPalette.mist),
          ),
          SizedBox(height: grid.px(1)),
          Text(
            c.content,
            style: PixelType.body(context, color: PixelPalette.paperDim),
          ),
          SizedBox(height: grid.px(1)),
          Builder(
            builder: (context) {
              final me = ref.watch(authProvider).user?.id;
              final isMine = me != null && c.userId == me;
              if (isMine) {
                if (c.helpfulCount <= 0) return const SizedBox.shrink();
                return Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: grid.px(1),
                      vertical: grid.px(0.5),
                    ),
                    child: Text(
                      'HELPFUL (${c.helpfulCount})',
                      style: PixelType.small(context, color: PixelPalette.mist),
                    ),
                  ),
                );
              }
              return Align(
                alignment: Alignment.centerRight,
                child: Semantics(
                  button: true,
                  label: 'Mark note helpful (${c.helpfulCount})',
                  child: InkWell(
                    key: ValueKey('note_helpful_${c.id}'),
                    onTap: voted ? null : () => _markHelpful(c),
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      alignment: Alignment.center,
                      child: PixelPanel(
                        style: voted
                            ? PixelBoxStyle.gold
                                .copyWith(corner: 2, shadowPx: 0)
                            : PixelBoxStyle.inkDialogue.copyWith(
                                fill: PixelPalette.slate,
                                outline: PixelPalette.mist,
                                corner: 2,
                                shadowPx: 0,
                              ),
                        padding: 1,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: grid.px(2),
                            vertical: grid.px(1),
                          ),
                          child: Text(
                            'HELPFUL (${c.helpfulCount})',
                            style: PixelType.small(
                              context,
                              color:
                                  voted ? PixelPalette.ink : PixelPalette.paper,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet to report a problem with a destination. Pops `true` on send.
class SpotReportSheet extends StatefulWidget {
  final String spotName;
  final Future<void> Function(String reason, String details) onSubmit;

  const SpotReportSheet({
    super.key,
    required this.spotName,
    required this.onSubmit,
  });

  @override
  State<SpotReportSheet> createState() => _SpotReportSheetState();
}

class _SpotReportSheetState extends State<SpotReportSheet> {
  final _details = TextEditingController();
  String? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.onSubmit(reason, _details.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = _errorText(e, 'The report was not sent. Try again.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final grid = PixelGrid.of(context);

    return Material(
      color: PixelPalette.ink,
      child: Padding(
        padding: EdgeInsets.only(
          left: grid.px(3),
          right: grid.px(3),
          top: grid.px(3),
          bottom: MediaQuery.viewInsetsOf(context).bottom + grid.px(3),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'REPORT A PROBLEM',
                        style:
                            PixelType.title(context, color: PixelPalette.paper),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(false),
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      alignment: Alignment.center,
                      child: Text(
                        '✕',
                        style:
                            PixelType.title(context, color: PixelPalette.paper),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: grid.px(1)),
              Text(
                widget.spotName.toUpperCase(),
                style: PixelType.small(context, color: PixelPalette.mist),
              ),
              SizedBox(height: grid.px(2)),
              Column(
                children: [
                  for (final e in spotReportReasons.entries)
                    RadioListTile<String>(
                      key: ValueKey('report_${e.key}'),
                      value: e.key,
                      groupValue: _reason,
                      activeColor: PixelPalette.sun,
                      onChanged: (v) => setState(() => _reason = v),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        e.value,
                        style:
                            PixelType.small(context, color: PixelPalette.paper),
                      ),
                    ),
                ],
              ),
              SizedBox(height: grid.px(2)),
              PixelPanel(
                style: PixelBoxStyle.inkDialogue.copyWith(
                  fill: PixelPalette.ink,
                  outline: PixelPalette.slate,
                  corner: 2,
                  shadowPx: 0,
                ),
                padding: 1,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: grid.px(2)),
                  child: TextField(
                    controller: _details,
                    maxLength: 500,
                    maxLines: 3,
                    style: PixelType.body(context, color: PixelPalette.paper),
                    decoration: InputDecoration(
                      labelText: 'DETAILS (OPTIONAL)',
                      labelStyle:
                          PixelType.small(context, color: PixelPalette.mist),
                      border: InputBorder.none,
                      counterStyle:
                          PixelType.small(context, color: PixelInk.muted),
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                SizedBox(height: grid.px(1)),
                Text(
                  _error!,
                  style: PixelType.small(context, color: PixelPalette.red),
                ),
              ],
              SizedBox(height: grid.px(2)),
              PixelButton(
                key: const ValueKey('report_send'),
                label: _sending ? 'SENDING…' : 'SEND REPORT',
                variant: PixelButtonVariant.primary,
                onPressed: _reason == null || _sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
