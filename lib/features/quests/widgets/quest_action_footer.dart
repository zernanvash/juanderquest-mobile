part of '../screens/quest_detail_screen.dart';

// Plan 131 C.3: split out of quest_detail_screen.dart.
extension _QuestActionFooter on _DetailContentState {
  /// Team review 2026-11-19: the author never sees "Accept quest" on their
  /// own quest (the server refuses self-attempts: CREATOR_SELF_ATTEMPT);
  /// their primary actions are Edit, Funding and the QR sheet.
  Widget _authorBar(BuildContext context, PixelGrid grid) {
    return Container(
      key: const ValueKey('quest_author_bar'),
      color: PixelPalette.ink,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            grid.px(3),
            grid.px(2),
            grid.px(3),
            grid.px(2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(context,
                    en: "You made this quest. Authors can't play their own quest for rewards.",
                    tl: 'Ikaw ang gumawa ng quest na ito. Hindi ito malalaro ng may-akda para sa gantimpala.'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PixelType.small(context, color: PixelPalette.paperDim),
              ),
              SizedBox(height: grid.px(2)),
              Wrap(
                spacing: grid.px(2),
                runSpacing: grid.px(1),
                children: [
                  PixelButton(
                    key: const ValueKey('quest_edit_btn'),
                    label: tr(context, en: 'Edit', tl: 'I-edit'),
                    onPressed: () =>
                        context.push('/quests/${widget.quest.id}/edit'),
                  ),
                  PixelButton(
                    key: const ValueKey('quest_funding_btn'),
                    label: tr(context, en: 'Funding', tl: 'Pondo'),
                    variant: PixelButtonVariant.secondary,
                    style: PixelBoxStyle.quietPaper,
                    textColor: PixelPalette.greenDark,
                    onPressed: () =>
                        context.push('/quests/${widget.quest.id}/funding'),
                  ),
                  PixelButton(
                    key: const ValueKey('quest_qr_sheet_btn'),
                    label: 'QR sheet',
                    variant: PixelButtonVariant.secondary,
                    style: PixelBoxStyle.quietPaper,
                    textColor: PixelPalette.greenDark,
                    onPressed: () =>
                        context.push('/quests/${widget.quest.id}/qr-sheet'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Start within 2d 4h" / "Next step within 18h" (null when not timed).
  String? _idleLabel(BuildContext context) {
    final attempt = _attempt;
    final expires = attempt?.idleExpiresAt;
    if (attempt == null || !attempt.isInProgress || expires == null) {
      return null;
    }
    final left = expires.difference(DateTime.now());
    final span = left.isNegative
        ? '0m'
        : left.inHours >= 24
            ? '${left.inDays}d ${left.inHours % 24}h'
            : left.inHours >= 1
                ? '${left.inHours}h'
                : '${left.inMinutes.clamp(1, 59)}m';
    final started =
        attempt.steps.any((step) => step.isVerified || step.isPendingReview);
    return started
        ? tr(context,
            en: 'Next step within $span',
            tl: 'Susunod na hakbang sa loob ng $span')
        : tr(context, en: 'Start within $span', tl: 'Simulan sa loob ng $span');
  }

  Widget _bottomBar(
    BuildContext context,
    PixelGrid grid,
    List<QuestStepModel> displaySteps,
  ) {
    final signedIn = ref.watch(authProvider).isAuthenticated;
    final hasAttempt = _attempt != null;
    final isSubmitted = _attempt?.isSubmitted ?? false;
    final canSubmitReview = hasAttempt &&
        _attempt!.isInProgress &&
        _attempt!.steps.isNotEmpty &&
        _attempt!.steps
            .where((step) => step.required)
            .every((step) => step.isVerified || step.isPendingReview);
    final done = displaySteps
        .where((step) => step.isVerified || step.isPendingReview)
        .length;
    final total = displaySteps.length;
    final idleLabel = _idleLabel(context);
    final status = _completed
        ? 'Quest completed and reviewed. Your reward is recorded in your account.'
        : isSubmitted
            ? 'Proof submitted. Waiting for independent review; no reward has been granted yet.'
            : hasAttempt
                ? 'Quest accepted. ${_attempt!.verifiedSteps} of ${_attempt!.requiredSteps} required tasks done. Finish them all, then tap Finish quest.'
                : _lastExpiredAt != null
                    ? tr(context,
                        en: 'Your last acceptance expired after no activity. Accept again for a fresh time window.',
                        tl: 'Nag-expire ang huli mong pagtanggap dahil walang aktibidad. Tanggapin muli para sa bagong oras.')
                    : null;
    // Plan 131 C.3: status and errors sit in a light banner above a slim
    // dark action bar (count + one button).
    final hasBanner = status != null || _error != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasBanner)
          DecoratedBox(
            key: const ValueKey('quest_status_banner'),
            decoration: const BoxDecoration(
              color: PixelPalette.parchment,
              border: Border(
                top: BorderSide(color: PixelPalette.woodDeep, width: 2),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                grid.px(3),
                grid.px(1),
                grid.px(3),
                grid.px(1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (status != null)
                    Text(
                      status,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.small(
                        context,
                        color: PixelPalette.ink,
                      ),
                    ),
                  if (_error != null) ...[
                    if (status != null) SizedBox(height: grid.px(1)),
                    Text(
                      _error!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.small(
                        context,
                        color: PixelPalette.redDeep,
                      ),
                    ),
                    SizedBox(height: grid.px(1)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: PixelButton(
                        key: const ValueKey('quest_retry_progress_btn'),
                        label: 'Retry progress',
                        variant: PixelButtonVariant.secondary,
                        style: PixelBoxStyle.quietPaper,
                        textColor: PixelPalette.greenDark,
                        compact: true,
                        onPressed: _loading ? null : _loadProgress,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Container(
          color: PixelPalette.ink,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                grid.px(3),
                grid.px(1),
                grid.px(3),
                grid.px(1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$done / $total tasks done',
                          style: PixelType.small(
                            context,
                            color: PixelPalette.paperDim,
                          ),
                        ),
                      ),
                      if (idleLabel != null)
                        Flexible(
                          child: PixelTag(
                            idleLabel,
                            key: const ValueKey('quest_idle_chip'),
                            style: PixelBoxStyle.gold,
                            textColor: PixelPalette.ink,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: grid.px(1)),
                  if (_loading)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const PixelLoader(label: 'Loading quest progress'),
                        SizedBox(width: grid.px(2)),
                        Flexible(
                          child: Text(
                            'Loading progress…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PixelType.small(
                              context,
                              color: PixelPalette.paperDim,
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (!signedIn)
                    PixelButton(
                      key: const ValueKey('quest_signin_btn'),
                      label: 'Sign in to accept',
                      expand: true,
                      // Sign-in is '/'; it returns here afterwards.
                      onPressed: () => context.go(
                          '/?redirect=${Uri.encodeComponent(GoRouterState.of(context).uri.toString())}'),
                    )
                  else if (!_completed && !hasAttempt)
                    PixelButton(
                      key: const ValueKey('quest_accept_btn'),
                      label: 'Accept quest',
                      expand: true,
                      onPressed: _error == null ? _acceptQuest : null,
                    )
                  else if (canSubmitReview)
                    PixelButton(
                      key: const ValueKey('quest_finish_btn'),
                      label: 'Finish quest',
                      expand: true,
                      onPressed: _finishQuest,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionLink(
    BuildContext context,
    String label,
    VoidCallback onTap,
  ) {
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: Text(
                '$label >',
                style: PixelType.small(
                  context,
                  color: PixelPalette.blueBright,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
