import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../models/optimized_route.dart';
import '../../../models/place.dart';
import '../../../models/auth_controller.dart';
import '../../../services/android_test_diagnostics.dart';
import '../../../services/offline_travel_assistant.dart';
import '../../../services/offline_trip_context.dart';
import '../../../services/hybrid_city_repository.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/yc_motion.dart';

Future<void> showOfflineAssistant(
  BuildContext context, {
  required String cityId,
  required String cityName,
  String? placeId,
  String? placeName,
  String? tripId,
  Set<PlaceCategory> preferences = const {},
  OptimizedRoute? itinerary,
  OfflineTripContext trip = const OfflineTripContext(),
  Future<void> Function()? reviewReplan,
  Future<void> Function(OfflineTripChange)? reviewChange,
}) async {
  final review = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: YCMotion.navigation,
            reverseDuration: YCMotion.component,
          ),
    builder: (sheetContext) => OfflineAssistantSheet(
      cityId: cityId,
      cityName: cityName,
      placeId: placeId,
      placeName: placeName,
      tripId: tripId,
      persistHistory: true,
      preferences: preferences,
      itinerary: itinerary,
      trip: trip,
      onClose: () => Navigator.of(sheetContext).pop(),
      onReviewReplan: reviewReplan == null
          ? null
          : () => Navigator.of(sheetContext).pop(true),
      onReviewChange: reviewChange == null
          ? null
          : (change) => Navigator.of(sheetContext).pop(change),
    ),
  );
  if (review == true && context.mounted && reviewReplan != null) {
    await reviewReplan();
  }
  if (review is OfflineTripChange && context.mounted && reviewChange != null) {
    await reviewChange(review);
  }
}

class OfflineAssistantSheet extends StatefulWidget {
  const OfflineAssistantSheet({
    super.key,
    required this.cityId,
    required this.cityName,
    this.placeId,
    this.placeName,
    this.tripId,
    this.persistHistory = false,
    this.preferences = const {},
    this.itinerary,
    this.trip = const OfflineTripContext(),
    this.onClose,
    this.onReviewReplan,
    this.onReviewChange,
    this.assistant,
  });

  final String cityId;
  final String cityName;
  final String? placeId;
  final String? placeName;
  final String? tripId;
  final bool persistHistory;
  final Set<PlaceCategory> preferences;
  final OptimizedRoute? itinerary;
  final OfflineTripContext trip;
  final VoidCallback? onClose;
  final VoidCallback? onReviewReplan;
  final ValueChanged<OfflineTripChange>? onReviewChange;
  final OfflineTravelAssistant? assistant;

  @override
  State<OfflineAssistantSheet> createState() => _OfflineAssistantSheetState();
}

class _OfflineAssistantSheetState extends State<OfflineAssistantSheet> {
  final _question = TextEditingController();
  final _answerHeading = GlobalKey();
  final _scroll = ScrollController();
  late final _assistant = OfflineTravelAssistant();
  OfflineTravelAnswer? _answer;
  String? _lastQuestion;
  List<Map<String, dynamic>> _history = [];
  int _request = 0;
  bool _loading = false;

  String get _thread =>
      '${AuthController.instance.session?.user.id ?? 'guest'}:${widget.cityId}:${widget.tripId ?? 'city'}:${widget.placeId ?? 'all'}';

  @override
  void initState() {
    super.initState();
    if (widget.persistHistory) _restoreHistory();
  }

  Future<void> _restoreHistory() async {
    final thread = _thread;
    try {
      final rows = await (widget.assistant ?? _assistant).packs
          .assistantHistory(thread);
      if (mounted && thread == _thread && _request == 0) {
        setState(() => _history = rows);
      }
    } on Object {
      // A history read failure must not prevent questions.
    }
  }

  Future<void> _ask(String question) async {
    if (_loading || question.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    final request = ++_request;
    final thread = _thread;
    final cleanQuestion = question.trim();
    setState(() {
      _answer = null;
      _loading = true;
    });
    OfflineTravelAnswer answer;
    try {
      final assistant = widget.assistant;
      answer = assistant == null
          ? await _assistant.answerWithRuntime(
              cityId: widget.cityId,
              placeId: widget.placeId,
              question: question,
              preferences: widget.preferences,
              itinerary: widget.itinerary,
              trip: widget.trip,
              hybrid: HybridCityRepository.shared,
              allowNetwork:
                  HybridCityRepository.shared.status.value[widget.cityId] !=
                  CitySyncState.unreachable,
            )
          : await assistant.answer(
              cityId: widget.cityId,
              placeId: widget.placeId,
              question: question,
              preferences: widget.preferences,
              itinerary: widget.itinerary,
              trip: widget.trip,
            );
    } on Object {
      androidAcceptanceEvent('assistant_failed');
      answer = const OfflineTravelAnswer(
        'The city pack couldn’t be read. Try opening the assistant again.',
      );
    }
    if (!mounted || request != _request) return;
    final turn = <String, dynamic>{
      'question': cleanQuestion,
      'answer': answer.text,
      if (answer.source != null) 'source': answer.source,
    };
    setState(() {
      _history = [..._history, turn];
      if (_history.length > 12) _history.removeAt(0);
      _lastQuestion = cleanQuestion;
      _answer = answer;
      _loading = false;
    });
    if (widget.persistHistory) {
      try {
        await (widget.assistant ?? _assistant).packs.saveAssistantTurn(
          thread,
          turn,
        );
      } on Object {
        androidAcceptanceEvent('assistant_history_write_failed');
      }
    }
    if (!mounted || request != _request) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final heading = _answerHeading.currentContext;
      if (!mounted || request != _request || heading == null) return;
      Scrollable.ensureVisible(
        heading,
        alignment: .72,
        duration: YCMotion.duration(context, YCMotion.component),
        curve: YCMotion.standard,
      );
    });
  }

  void _cancel() {
    _request++;
    setState(() => _loading = false);
  }

  @override
  void didUpdateWidget(covariant OfflineAssistantSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cityId == oldWidget.cityId &&
        widget.placeId == oldWidget.placeId &&
        widget.itinerary == oldWidget.itinerary &&
        listEquals(widget.trip.days, oldWidget.trip.days) &&
        listEquals(widget.trip.selections, oldWidget.trip.selections) &&
        widget.assistant == oldWidget.assistant &&
        setEquals(widget.preferences, oldWidget.preferences)) {
      return;
    }
    _request++;
    _loading = false;
    _answer = null;
    _lastQuestion = null;
    _history = [];
    _question.clear();
    final request = _request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && request == _request && _scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    _question.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final example = widget.placeId == null
        ? 'What can I visit in ${widget.cityName}?'
        : 'Why should I visit this place?';
    final (suggestion, prompt) = switch ((widget.itinerary, widget.placeId)) {
      (final OptimizedRoute _, _) => (
        'Find room in my trip',
        'What else can fit into my trip?',
      ),
      (_, final String _) => (
        'Find similar places',
        'Which attractions are similar to this one?',
      ),
      _ => ('Compare places', 'Which two attractions should I compare?'),
    };
    final answer = _answer;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(
                      Icons.explore_outlined,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'Ask about ${widget.placeName ?? widget.cityName}',
                          style: AppTextStyles.sectionTitle.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'City pack answers work offline. Some place details can be checked online.',
                        style: AppTextStyles.bodyMuted.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onClose != null)
                  IconButton(
                    tooltip: 'Close assistant',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                _promptButton(example, example),
                _promptButton(suggestion, prompt),
              ],
            ),
            for (final turn in _history.take(
              _answer == null ? _history.length : _history.length - 1,
            ))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      turn['question'] as String,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    SelectableText(turn['answer'] as String),
                    if (turn['source'] case final String source)
                      Text(
                        source,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _question,
              enabled: !_loading,
              maxLength: OfflineTravelAssistant.maxQuestionLength,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Your question',
                hintText: 'Places, interests or your itinerary',
              ),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: _ask,
            ),
            const SizedBox(height: 6),
            if (_loading) ...[
              YCContentEntrance(
                key: const ValueKey('assistant-loading'),
                child: Column(
                  children: [
                    if (!MediaQuery.disableAnimationsOf(context))
                      LinearProgressIndicator(
                        borderRadius: BorderRadius.circular(8),
                        semanticsLabel: 'Looking up places',
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              'Checking the city pack…',
                              style: AppTextStyles.bodyMuted.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _cancel,
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _question,
                builder: (context, value, _) => FilledButton.icon(
                  onPressed: value.text.trim().isEmpty
                      ? null
                      : () => _ask(value.text),
                  icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                  label: const Text('Ask'),
                ),
              ),
            if (answer != null) ...[
              const SizedBox(height: 14),
              YCContentEntrance(
                key: ValueKey(_request),
                initialOpacity: .5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_lastQuestion case final question?)
                      Text(
                        question,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    const SizedBox(height: 4),
                    _buildAnswer(answer, colors),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _promptButton(String label, String prompt) {
    final colors = Theme.of(context).colorScheme;
    return TextButton(
      onPressed: _loading
          ? null
          : () {
              _question.text = prompt;
              _ask(prompt);
            },
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        disabledBackgroundColor: colors.surfaceContainerHighest,
        minimumSize: const Size(0, 40),
      ),
      child: Text(label),
    );
  }

  Widget _buildAnswer(OfflineTravelAnswer answer, ColorScheme colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              key: _answerHeading,
              header: true,
              child: Text(
                answer.onlineEvidence
                    ? 'Online source'
                    : answer.proposal == null
                    ? 'Offline answer'
                    : 'Trip proposal',
                style: AppTextStyles.label.copyWith(color: colors.primary),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: SelectableText(
                answer.text,
                style: AppTextStyles.body.copyWith(color: colors.onSurface),
              ),
            ),
            if (answer.proposal == OfflineTripProposal.replan &&
                widget.onReviewReplan != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: widget.onReviewReplan,
                icon: const Icon(Icons.route_outlined, size: 19),
                label: const Text('Review proposed replan'),
              ),
            ],
            if (answer.change case final change?
                when widget.onReviewChange != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => widget.onReviewChange!(change),
                icon: const Icon(Icons.route_outlined, size: 19),
                label: const Text('Review itinerary change'),
              ),
            ],
            if (answer.source case final source?) ...[
              const Divider(height: 24),
              Text(
                answer.reviewedOn == null
                    ? 'Source'
                    : 'Reviewed ${answer.reviewedOn}',
                style: AppTextStyles.label.copyWith(color: colors.onSurface),
              ),
              if (answer.attribution case final attribution?)
                Text(
                  attribution,
                  style: AppTextStyles.bodyMuted.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              SelectableText(
                source,
                style: AppTextStyles.bodyMuted.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
