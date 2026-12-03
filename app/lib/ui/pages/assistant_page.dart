import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/assistant_chat_service.dart';
import '../../core/health_theme.dart';
import '../../core/offline_voice_service.dart';
import '../../core/otc_pharmacy_links.dart';
import '../../core/pillbox_controller.dart';
import '../glass.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, required this.controller});
  final PillboxController controller;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _tts = FlutterTts();
  final _chat = AssistantChatService();
  List<ChatMessage> get _messages => widget.controller.assistantMessages;
  bool _isLoading = false;
  bool _isSpeaking = false;
  bool _voiceEnabled = true;

  String get _language => widget.controller.language;
  String _text(String key) => widget.controller.text(key);

  @override
  void initState() {
    super.initState();
    if (_messages.isEmpty) {
      _messages.add(ChatMessage(role: 'assistant', text: _text('liaGreeting')));
    }
    _configureVoice();
    unawaited(OfflineVoiceService.instance.initialize());
    _tts.setStartHandler(() {
      if (mounted) setState(() => _isSpeaking = true);
    });
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setCancelHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setErrorHandler((_) {
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _configureVoice() async {
    try {
      await _tts.setLanguage(_language == 'en' ? 'en-US' : 'es-ES');
      await _tts.setSpeechRate(.46);
      await _tts.setPitch(1.0);
      await _tts.setVolume(.9);
    } catch (_) {
      // Chat remains usable if the device has no configured speech engine.
    }
  }

  @override
  void didUpdateWidget(covariant AssistantPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.language != widget.controller.language) {
      unawaited(_configureVoice());
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    unawaited(OfflineVoiceService.instance.stop());
    unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _send([String? suggested]) async {
    final text = (suggested ?? _input.text).trim();
    if (text.isEmpty || _isLoading) return;
    final sentAt = DateTime.now();
    final windowEnd = sentAt.add(const Duration(hours: 24));
    final upcomingDoses = widget.controller.dosesBetween(sentAt, windowEnd);
    final scheduleWindow = <String, Object?>{
      'fromUtc': sentAt.toUtc().toIso8601String(),
      'throughUtc': windowEnd.toUtc().toIso8601String(),
      'fromLocal': _localDateTime(sentAt),
      'throughLocal': _localDateTime(windowEnd),
      'timeZoneOffsetMinutes': sentAt.timeZoneOffset.inMinutes,
      'doses': [
        for (final dose in upcomingDoses)
          {
            'name': dose.$1.name,
            'strength': dose.$1.strength,
            'section': dose.$1.slot,
            'dose': dose.$1.doseLabelFor(_language),
            'scheduledAtUtc': dose.$2.toUtc().toIso8601String(),
            'scheduledAtLocal': _localDateTime(dose.$2),
          },
      ],
    };
    _input.clear();
    setState(() {
      _messages.add(ChatMessage(role: 'user', text: text));
      _isLoading = true;
    });
    _scrollToBottom();
    try {
      final history = _messages
          .where((entry) => !entry.isError)
          .toList()
          .reversed
          .take(10)
          .toList()
          .reversed
          .map((entry) => {'role': entry.role, 'content': entry.text})
          .toList();
      final requestHistory = _asksAboutSchedule(text)
          ? [history.last]
          : history;
      final reply = await _chat.send(
        history: requestHistory,
        language: _language,
        scheduleWindow: scheduleWindow,
      );
      if (!mounted) return;
      final parsed = parseOtcReply(reply);
      final groups = await resolveRealOtcLinks(parsed.medicationNames);
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((entry) => entry.isError);
        _messages.add(
          ChatMessage(
            role: 'assistant',
            text: parsed.cleanText,
            pharmacyGroups: groups,
          ),
        );
        _isLoading = false;
      });
      _scrollToBottom();
      if (_voiceEnabled) unawaited(_speak(parsed.cleanText));
    } on AssistantChatException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _messages.add(
          ChatMessage(role: 'assistant', text: _text(error.code), isError: true),
        );
      });
      _scrollToBottom();
    } catch (error) {
      debugPrint('Lia chat failed before a reply: ${error.runtimeType}');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _messages.add(
          ChatMessage(
            role: 'assistant',
            text: _text('assistantBadResponse'),
            isError: true,
          ),
        );
      });
      _scrollToBottom();
    }
  }

  bool _asksAboutSchedule(String message) => RegExp(
    r'\b(pastill(as|a)?|medicinas?|medicamentos?|dosis|tomas?|toca(n)?|corresponde(n)?|rutinas?|secciones?|horas?|horarios?|hoy|mañana|ayer|pasado mañana|tomorrow|yesterday|today|schedule|pills?|medication|dose|section|first|second|primera|primero|segunda|segundo|siguiente|próxima|proximo|next|what time|which one)\b',
    caseSensitive: false,
  ).hasMatch(message);

  String _localDateTime(DateTime value) {
    final local = value.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  Future<void> _speak(String text) async {
    final spokenText = _withoutEmoji(text).trim();
    if (spokenText.isEmpty) return;

    if (_language == 'es') {
      final usedNeural = await OfflineVoiceService.instance.speak(
        spokenText,
        onStart: () {
          if (mounted) setState(() => _isSpeaking = true);
        },
        onDone: () {
          if (mounted) setState(() => _isSpeaking = false);
        },
      );
      if (usedNeural) return;
    }

    await _configureVoice();
    try {
      await _tts.speak(spokenText);
    } catch (_) {
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  String _withoutEmoji(String value) =>
      String.fromCharCodes(value.runes.where((rune) => !_isEmojiRune(rune)));

  bool _isEmojiRune(int rune) =>
      (rune >= 0x1f000 && rune <= 0x1faff) ||
      (rune >= 0x1fc00 && rune <= 0x1fffd) ||
      (rune >= 0x2600 && rune <= 0x27bf) ||
      (rune >= 0x2300 && rune <= 0x23ff) ||
      (rune >= 0x1f1e6 && rune <= 0x1f1ff) ||
      (rune >= 0xfe00 && rune <= 0xfe0f) ||
      (rune >= 0xe0020 && rune <= 0xe007f) ||
      rune == 0x200d ||
      rune == 0x20e3;

  Future<void> _toggleVoice() async {
    setState(() => _voiceEnabled = !_voiceEnabled);
    if (!_voiceEnabled) {
      await OfflineVoiceService.instance.stop();
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(child: ScreenTitle(_text('assistant'))),
            IconButton.filledTonal(
              tooltip: _text(_voiceEnabled ? 'voiceOn' : 'voiceOff'),
              onPressed: _toggleVoice,
              icon: Icon(
                _voiceEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            children: [
              _LiaFace(isSpeaking: _isSpeaking, isThinking: _isLoading),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _text('liaName'),
                      style: const TextStyle(
                        color: HealthTheme.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _text(
                        _isSpeaking
                            ? 'liaSpeaking'
                            : _isLoading
                            ? 'liaThinking'
                            : 'liaReady',
                      ),
                      style: const TextStyle(
                        color: HealthTheme.inkSoft,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                _isLoading ? Icons.more_horiz_rounded : Icons.auto_awesome,
                color: HealthTheme.inkSoft,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _messages.length + (_isLoading ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isLoading && index == _messages.length) {
                return _TypingBubble(label: _text('liaThinking'));
              }
              final entry = _messages[index];
              return _MessageBubble(entry: entry, name: _text('liaName'));
            },
          ),
        ),
        if (_messages.length == 1 && !_isLoading)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  _Suggestion(text: _text('liaSuggestHello'), onTap: _send),
                  _Suggestion(text: _text('liaSuggestHelp'), onTap: _send),
                ],
              ),
            ),
          ),
        _buildComposer(),
      ],
    ),
  );

  Widget _buildComposer() => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: TextField(
          controller: _input,
          minLines: 1,
          maxLines: 4,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: _text('liaWrite'),
            prefixIcon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        ),
      ),
      const SizedBox(width: 9),
      SizedBox(
        height: 54,
        width: 54,
        child: IconButton.filled(
          onPressed: _isLoading ? null : () => _send(),
          icon: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.arrow_upward_rounded),
          style: IconButton.styleFrom(
            backgroundColor: HealthTheme.ink,
            foregroundColor: Colors.white,
          ),
        ),
      ),
    ],
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.entry, required this.name});
  final ChatMessage entry;
  final String name;

  @override
  Widget build(BuildContext context) {
    final fromAssistant = entry.role == 'assistant';
    return Align(
      alignment: fromAssistant ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: fromAssistant
              ? (entry.isError
                    ? const Color(0xffffeee6)
                    : Colors.white.withValues(alpha: .86))
              : HealthTheme.sage,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(fromAssistant ? 5 : 20),
            bottomRight: Radius.circular(fromAssistant ? 20 : 5),
          ),
          border: Border.all(color: Colors.white.withValues(alpha: .8)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fromAssistant)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  name,
                  style: const TextStyle(
                    color: HealthTheme.inkSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            Text(
              entry.text,
              style: const TextStyle(
                color: HealthTheme.ink,
                fontSize: 14,
                height: 1.35,
              ),
            ),
            if (fromAssistant && entry.pharmacyGroups.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final group in entry.pharmacyGroups)
                _PharmacyButtonsGroup(group: group),
            ],
          ],
        ),
      ),
    );
  }
}

class _PharmacyButtonsGroup extends StatelessWidget {
  const _PharmacyButtonsGroup({required this.group});
  final OtcPharmacyGroup group;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Buscar ${group.medicationName} en Perú:',
          style: const TextStyle(
            color: HealthTheme.inkSoft,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final link in group.links)
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 30),
                color: HealthTheme.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                onPressed: () => launchUrl(
                  Uri.parse(link.url),
                  mode: LaunchMode.externalApplication,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_pharmacy_outlined,
                      size: 13,
                      color: HealthTheme.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      link.pharmacyName,
                      style: const TextStyle(
                        color: HealthTheme.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.open_in_new_rounded,
                      size: 12,
                      color: HealthTheme.accent,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 13,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: HealthTheme.inkSoft.withValues(alpha: .7),
            ),
          ),
          const SizedBox(width: 9),
          Text(label, style: const TextStyle(color: HealthTheme.inkSoft)),
        ],
      ),
    ),
  );
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.text, required this.onTap});
  final String text;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
    label: Text(text),
    onPressed: () => onTap(text),
    backgroundColor: HealthTheme.sage.withValues(alpha: .7),
    side: BorderSide.none,
    labelStyle: const TextStyle(color: HealthTheme.ink, fontSize: 12),
  );
}

class _LiaFace extends StatefulWidget {
  const _LiaFace({required this.isSpeaking, required this.isThinking});
  final bool isSpeaking;
  final bool isThinking;

  @override
  State<_LiaFace> createState() => _LiaFaceState();
}

class _LiaFaceState extends State<_LiaFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, _) => Container(
      width: 116,
      height: 88,
      decoration: BoxDecoration(
        color: HealthTheme.ink,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: .68)),
      ),
      child: CustomPaint(
        painter: _LiaFacePainter(
          gaze: math.sin(_motion.value * math.pi * 2) * 7,
          mouthOpen: widget.isSpeaking
              ? 4 + (math.sin(_motion.value * math.pi * 10).abs() * 6)
              : 0,
          isThinking: widget.isThinking,
        ),
      ),
    ),
  );
}

class _LiaFacePainter extends CustomPainter {
  const _LiaFacePainter({
    required this.gaze,
    required this.mouthOpen,
    required this.isThinking,
  });
  final double gaze;
  final double mouthOpen;
  final bool isThinking;

  @override
  void paint(Canvas canvas, Size size) {
    final eyePaint = Paint()..color = const Color(0xfff4fff9);
    final mouthPaint = Paint()
      ..color = const Color(0xfff4fff9)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    const eyeWidth = 32.0;
    const eyeHeight = 28.0;
    final left = Rect.fromLTWH(18 + gaze, 14, eyeWidth, eyeHeight);
    final right = Rect.fromLTWH(66 + gaze, 14, eyeWidth, eyeHeight);
    canvas.drawRRect(
      RRect.fromRectAndRadius(left, const Radius.circular(6)),
      eyePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(right, const Radius.circular(6)),
      eyePaint,
    );
    final centerX = size.width / 2;
    final mouthY = isThinking ? 66.0 : 68.0;
    if (mouthOpen > 0) {
      final mouthRect = Rect.fromCenter(
        center: Offset(centerX, mouthY),
        width: 17,
        height: mouthOpen,
      );
      canvas.drawRect(mouthRect, mouthPaint);
    } else {
      canvas.drawLine(
        Offset(centerX - 10, mouthY),
        Offset(centerX + 10, mouthY),
        mouthPaint,
      );
    }
    if (isThinking) {
      final dotPaint = Paint()..color = HealthTheme.cyan;
      final pulse = .5 + (math.sin(_motionlessPulse()) * .5);
      canvas.drawCircle(Offset(size.width - 13, 12), 2.2 * pulse, dotPaint);
    }
  }

  double _motionlessPulse() => DateTime.now().millisecondsSinceEpoch / 220;

  @override
  bool shouldRepaint(covariant _LiaFacePainter oldDelegate) =>
      oldDelegate.gaze != gaze ||
      oldDelegate.mouthOpen != mouthOpen ||
      oldDelegate.isThinking != isThinking;
}
