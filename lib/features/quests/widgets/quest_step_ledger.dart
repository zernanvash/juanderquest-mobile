part of '../screens/quest_detail_screen.dart';

// Plan 131 C.3: split out of quest_detail_screen.dart.
extension _QuestStepLedger on _DetailContentState {
  Widget _tasks(
    BuildContext context,
    PixelGrid grid,
    List<QuestStepModel> steps,
  ) {
    final shown = steps.isEmpty
        ? const [
            QuestStepModel(
              order: 1,
              title: 'Destination check-in',
              description: 'Submit location proof for independent review.',
              checkpointType: 'location',
              required: true,
              status: 'ready',
            ),
          ]
        : steps;
    final done = shown.where((step) => step.isVerified).length;
    final orderMode = _attempt?.stepOrderMode ?? widget.quest.stepOrderMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Plan 131 C.3: pixel section title with the progress count.
        PixelSectionTitle(
          'Your tasks',
          key: const ValueKey('quest_tasks_title'),
          icon: DesignerArt.questMarker,
          value: '$done / ${shown.length} done',
          valueColor: PixelPalette.greenDark,
        ),
        SizedBox(height: grid.px(1)),
        Text(
          orderMode == 'sequential' ? 'Do them in order.' : 'Any order.',
          style: PixelType.small(context, color: PixelPalette.slate),
        ),
        SizedBox(height: grid.px(2)),
        for (var i = 0; i < shown.length; i++) ...[
          _taskCard(context, grid, shown[i]),
          if (i < shown.length - 1)
            _stepConnector(shown[i])
          else
            SizedBox(height: grid.px(2)),
        ],
      ],
    );
  }

  /// A short vertical rail joining one step to the next, centred under the
  /// step slots; solid once the step above is verified.
  Widget _stepConnector(QuestStepModel above) {
    return Padding(
      key: ValueKey('quest_task_connector_${above.order}'),
      // Card border + 2 px padding + half the 40 dp slot, minus half the rail.
      padding: const EdgeInsets.only(left: 28),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: 4,
          height: 12,
          color: above.isVerified ? PixelPalette.green : PixelPalette.stone,
        ),
      ),
    );
  }

  Widget _taskCard(BuildContext context, PixelGrid grid, QuestStepModel step) {
    final hasAttempt = _attempt != null;
    final isVerified = step.isVerified;
    final isPendingReview = step.isPendingReview;
    final isNeedsChanges = step.isNeedsChanges;
    final isReady = step.isReady;
    final isLocked = step.isLocked;
    final readyStyle = PixelBoxStyle.quiet.copyWith(
      outline: PixelPalette.sun,
    );
    final style = isReady
        ? readyStyle
        : isLocked
            ? PixelBoxStyle.slot.copyWith(bevel: false, shadowPx: 0)
            : PixelBoxStyle.quiet;
    final actionVisible = hasAttempt &&
        (isReady || isNeedsChanges) &&
        !_completed &&
        !(_attempt?.isSubmitted ?? false);
    final lockedLook = isLocked && !isVerified;
    return PixelPanel(
      key: ValueKey('quest_task_${step.order}'),
      style: style,
      textured: false,
      padding: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Plan 131 C.3: a sunken item slot; locked steps show the
              // task art as a silhouette with a padlock badge.
              PixelItemSlot(
                icon: QuestTaskIcons.forCheckpoint(step.checkpointType),
                size: 40,
                iconBox: 24,
                filled: !lockedLook,
                style: lockedLook
                    ? PixelItemSlotStyle.stone
                    : PixelItemSlotStyle.wood,
                overlay: lockedLook
                    ? Positioned(
                        right: 2,
                        bottom: 2,
                        child: PixelIconFit(
                          QuestTaskIcons.lock,
                          key: ValueKey('quest_task_lock_${step.order}'),
                          box: 14,
                        ),
                      )
                    : null,
              ),
              SizedBox(width: grid.px(2)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: grid.px(2),
                      runSpacing: grid.px(1),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Step ${step.order} · ${_DetailContentState._gameOf(step) != null ? 'AR game' : _DetailContentState._taskTypeLabel(step.checkpointType)}',
                          style: PixelType.small(
                            context,
                            color: PixelPalette.slate,
                          ),
                        ),
                        _taskStateChip(
                          isVerified: isVerified,
                          isPendingReview: isPendingReview,
                          isNeedsChanges: isNeedsChanges,
                          isReady: isReady,
                        ),
                      ],
                    ),
                    SizedBox(height: grid.px(1)),
                    Text(
                      step.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.body(context)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: grid.px(1)),
                    PixelText.rich(
                      step.description,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: PixelType.small(
                        context,
                        color: PixelPalette.slate,
                      ),
                    ),
                    if (_DetailContentState._gameOf(step) != null &&
                        step.key != null)
                      LaroPlaceBoard(
                          questId: widget.quest.id, taskKey: step.key!),
                    if (step.rejectionReason != null &&
                        step.rejectionReason!.isNotEmpty) ...[
                      SizedBox(height: grid.px(1)),
                      PixelStatRow(
                        'Feedback',
                        step.rejectionReason!,
                        labelColor: PixelPalette.alert,
                        valueColor: PixelPalette.alert,
                        style: PixelType.small(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (actionVisible) ...[
            SizedBox(height: grid.px(2)),
            PixelButton(
              key: ValueKey('quest_task_action_${step.order}'),
              label: _taskActionLabel(step),
              expand: true,
              onPressed: _stepSubmitting ? null : () => _taskAction(step),
            ),
          ],
        ],
      ),
    );
  }

  static const _readyChipStyle = PixelBoxStyle(
    fill: PixelPalette.sunLight,
    highlight: PixelPalette.cream,
    shade: PixelPalette.sun,
    outline: PixelPalette.sun,
    corner: 2,
    shadowPx: 0,
  );

  Widget _taskStateChip({
    required bool isVerified,
    required bool isPendingReview,
    required bool isNeedsChanges,
    required bool isReady,
  }) {
    if (isVerified) {
      return const PixelTag(
        'Verified',
        style: PixelBoxStyle.green,
        textColor: PixelPalette.white,
        maxWidth: 140,
      );
    }
    if (isPendingReview) {
      return const PixelTag(
        'Pending review',
        style: PixelBoxStyle.gold,
        textColor: PixelPalette.ink,
        maxWidth: 140,
      );
    }
    if (isNeedsChanges) {
      return const PixelTag(
        'Needs changes',
        style: PixelBoxStyle.red,
        textColor: PixelPalette.white,
        maxWidth: 140,
      );
    }
    if (isReady) {
      return const PixelTag(
        'Ready',
        style: _readyChipStyle,
        textColor: PixelPalette.goldDeep,
        maxWidth: 140,
      );
    }
    return const PixelTag(
      'Locked',
      style: PixelBoxStyle.stone,
      textColor: PixelPalette.white,
      maxWidth: 140,
    );
  }
}
