import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../models/optimized_route.dart';
import '../../../models/place.dart';
import '../../../services/android_test_diagnostics.dart';
import '../../../services/offline_travel_assistant.dart';
import '../../../theme/app_text_styles.dart';

Future<void> showOfflineAssistant(
  BuildContext context, {
  required String cityId,
  required String cityName,
  String? placeId,
  String? placeName,
  Set<PlaceCategory> preferences = const {},
  OptimizedRoute? itinerary,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => OfflineAssistantSheet(
    cityId: cityId,
    cityName: cityName,
    placeId: placeId,
    placeName: placeName,
    preferences: preferences,
    itinerary: itinerary,
  ),
);

class OfflineAssistantSheet extends StatefulWidget {
  const OfflineAssistantSheet({
    super.key,
    required this.cityId,
    required this.cityName,
    this.placeId,
    this.placeName,
    this.preferences = const {},
    this.itinerary,
    this.assistant,
  });

  final String cityId;
  final String cityName;
  final String? placeId;
  final String? placeName;
  final Set<PlaceCategory> preferences;
  final OptimizedRoute? itinerary;
  final OfflineTravelAssistant? assistant;

  @override
  State<OfflineAssistantSheet> createState() => _OfflineAssistantSheetState();
}

class _OfflineAssistantSheetState extends State<OfflineAssistantSheet> {
  final _question = TextEditingController();
  late final _assistant = OfflineTravelAssistant();
  OfflineTravelAnswer? _answer;
  int _request = 0;
  bool _loading = false;

  Future<void> _ask(String question) async {
    if (_loading || question.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    final request = ++_request;
    setState(() {
      _answer = null;
      _loading = true;
    });
    OfflineTravelAnswer answer;
    try {
      answer = await (widget.assistant ?? _assistant).answer(
        cityId: widget.cityId,
        placeId: widget.placeId,
        question: question,
        preferences: widget.preferences,
        itinerary: widget.itinerary,
      );
    } on Object {
      androidAcceptanceEvent('assistant_failed');
      answer = const OfflineTravelAnswer(
        'The city pack couldn’t be read. Try opening the assistant again.',
      );
    }
    if (!mounted || request != _request) return;
    setState(() {
      _answer = answer;
      _loading = false;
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
        widget.assistant == oldWidget.assistant &&
        setEquals(widget.preferences, oldWidget.preferences)) {
      return;
    }
    _request++;
    _loading = false;
    _answer = null;
    _question.clear();
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final example = widget.placeId == null
        ? 'What can I visit in ${widget.cityName}?'
        : 'Why should I visit this place?';
    final answer = _answer;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ask about ${widget.placeName ?? widget.cityName}',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: 8),
            const Text(
              'Answers use the city pack on this device.',
              style: AppTextStyles.bodyMuted,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _loading
                    ? null
                    : () {
                        _question.text = example;
                        _ask(example);
                      },
                child: Text(example),
              ),
            ),
            TextField(
              controller: _question,
              enabled: !_loading,
              maxLength: OfflineTravelAssistant.maxQuestionLength,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Your question'),
              textInputAction: TextInputAction.send,
              onSubmitted: _ask,
            ),
            const SizedBox(height: 8),
            if (_loading) ...[
              const LinearProgressIndicator(
                semanticsLabel: 'Looking up places',
              ),
              TextButton(onPressed: _cancel, child: const Text('Cancel')),
            ] else
              FilledButton(
                onPressed: () => _ask(_question.text),
                child: const Text('Ask'),
              ),
            if (answer != null) ...[
              const SizedBox(height: 16),
              Semantics(liveRegion: true, child: SelectableText(answer.text)),
              if (answer.source case final source?) ...[
                const SizedBox(height: 8),
                Text('Reviewed ${answer.reviewedOn}'),
                if (answer.attribution case final attribution?)
                  Text(attribution),
                SelectableText(source, style: AppTextStyles.bodyMuted),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
