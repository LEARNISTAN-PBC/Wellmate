import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/textStyles.dart';
import '../../l10n/app_localizations.dart';
import '../dailyActivities/presentation/providers/activityProvider.dart';
import 'gentleMovementCatalog.dart';
import 'gentleTheme.dart';

/// Daily Activities row id for Gentle Movement (see defaultActivities).
const gentleMovementActivityId = 9;

enum _Phase { intro, player, complete }

/// Intro -> guided player -> completion, for one move.
/// Pops 'done' or 'another' after a finished session, null if ended early.
class GentleMovementSessionPage extends StatefulWidget {
  final GentleMove move;
  final SafetyLevel level;
  const GentleMovementSessionPage({super.key, required this.move, required this.level});

  @override
  State<GentleMovementSessionPage> createState() => _GentleMovementSessionPageState();
}

class _GentleMovementSessionPageState extends State<GentleMovementSessionPage>
    with WidgetsBindingObserver {
  _Phase _phase = _Phase.intro;
  late bool _seated;
  int? _moodBefore, _energyBefore, _moodAfter, _energyAfter;

  int _step = 0;
  int _remaining = 0;
  int _elapsed = 0;
  bool _paused = false;
  bool _finishing = false;
  Timer? _timer;
  VideoPlayerController? _video;
  String? _videoAsset;

  GentleMove get _move => widget.move;
  List<GentleStep> get _steps => _move.steps(seated: _seated);
  bool get _canChooseWay =>
      _move.seated != null && _move.standing != null && widget.level != SafetyLevel.doctorFirst;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Seated first whenever the safety check flagged anything.
    _seated = _move.standing == null || widget.level != SafetyLevel.clear;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _phase == _Phase.player) _pause(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _video?.dispose();
    _keepAwake(false);
    super.dispose();
  }

  /// Hands-free sessions: keep the screen on only while the player is showing.
  void _keepAwake(bool on) {
    // ignore: discarded_futures
    (on ? WakelockPlus.enable() : WakelockPlus.disable()).catchError((_) {});
  }

  String _wayLabel(AppLocalizations l) =>
      _move.needsStanding ? l.gmWithChair : _seated ? l.gmSeated : l.gmStanding;

  // ---------- player logic ----------

  void _start() {
    setState(() {
      _phase = _Phase.player;
      _step = 0;
      _elapsed = 0;
    });
    _keepAwake(true);
    _enterStep();
  }

  void _enterStep() {
    final step = _steps[_step];
    setState(() {
      _remaining = step.seconds;
      _paused = false;
    });
    _loadVideo(step.video);
    _tick();
  }

  void _tick() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_paused || !mounted) return;
      setState(() {
        _remaining--;
        _elapsed++;
      });
      if (_remaining <= 0) _next();
    });
  }

  Future<void> _loadVideo(String? asset) async {
    if (asset == _videoAsset) {
      unawaited(_video?.play());
      return;
    }
    final old = _video;
    _video = null;
    _videoAsset = asset;
    await old?.dispose();
    if (asset == null) {
      if (mounted) setState(() {});
      return;
    }
    final c = VideoPlayerController.asset(asset);
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted || _videoAsset != asset) {
        await c.dispose();
        return;
      }
      setState(() => _video = c);
      if (!_paused) await c.play();
    } catch (_) {
      await c.dispose(); // falls back to the text card
    }
  }

  void _goTo(int index) {
    HapticFeedback.selectionClick();
    setState(() => _step = index);
    _enterStep();
  }

  void _next() {
    if (_step < _steps.length - 1) {
      _goTo(_step + 1);
    } else {
      _finish();
    }
  }

  void _pause(bool value) {
    if (_paused == value) return;
    setState(() => _paused = value);
    value ? _video?.pause() : _video?.play();
  }

  Future<void> _finish() async {
    // A second tap on Next (or the timer) must not finish twice and pop the hub too.
    if (_finishing || _phase != _Phase.player) return;
    _finishing = true;
    _timer?.cancel();
    _keepAwake(false);
    await _video?.pause();
    if (!mounted) return;
    // Apple HIG: discard sessions that end within seconds.
    if (_elapsed < 10) {
      final l = AppLocalizations.of(context)!;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.gmTooShort)));
      Navigator.of(context).pop();
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _phase = _Phase.complete);
    await _saveLog();
  }

  Future<void> _saveLog() => context.read<ActivityProvider>().saveActivityLog(
        activityId: gentleMovementActivityId,
        value: jsonEncode({
          'move': _move.key,
          'way': _seated ? 'seated' : 'standing',
          'seconds': _elapsed,
          if (_moodBefore != null) 'before': {'mood': _moodBefore, 'energy': _energyBefore},
          if (_moodAfter != null) 'after': {'mood': _moodAfter, 'energy': _energyAfter},
        }),
      );

  Future<void> _close(String result) async {
    if (_moodAfter != null) await _saveLog();
    if (mounted) Navigator.of(context).pop(result);
  }

  Future<void> _openRest() async {
    final wasPaused = _paused;
    _pause(true);
    final l = AppLocalizations.of(context)!;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: GmColors.cotton,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => gmTheme(ctx, SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                gmDigits(ctx, l.gmPausedStep(_step + 1, _steps.length)),
                style: const TextStyle(fontSize: 13, color: GmColors.terracotta, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(l.gmRestTitle, style: AppTextStyles.semiBold(Localizations.localeOf(ctx)).copyWith(fontSize: 24)),
              const SizedBox(height: 8),
              Text(l.gmRestText, style: const TextStyle(fontSize: 15, height: 1.6, color: GmColors.walnut)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: GmColors.saffronSoft, borderRadius: BorderRadius.circular(14)),
                child: Text(l.gmRestHelp, style: const TextStyle(fontSize: 14, height: 1.6, color: GmColors.walnut)),
              ),
              const SizedBox(height: 10),
              Text(l.gmRestFeelings, style: const TextStyle(fontSize: 14, height: 1.6, color: GmColors.muted)),
              const SizedBox(height: 18),
              GmButton(label: l.resume, onPressed: () => Navigator.pop(ctx, 'resume')),
              if (!_seated && _move.seated != null) ...[
                const SizedBox(height: 10),
                GmButton(label: l.gmContinueSeated, outlined: true, onPressed: () => Navigator.pop(ctx, 'seated')),
              ],
              const SizedBox(height: 10),
              GmButton(label: l.gmEndForToday, outlined: true, onPressed: () => Navigator.pop(ctx, 'end')),
              const SizedBox(height: 10),
              Text(l.gmEndNote, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: GmColors.muted)),
            ],
          ),
        ),
      )),
    );
    if (!mounted) return;
    switch (choice) {
      case 'end':
        Navigator.of(context).pop();
      case 'seated':
        setState(() => _seated = true);
        _goTo(_step.clamp(0, _steps.length - 1));
      default:
        _pause(wasPaused);
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    return gmTheme(context, PopScope(
      canPop: _phase == _Phase.intro,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _phase == _Phase.player ? _openRest() : _close('done');
      },
      child: Scaffold(
        backgroundColor: GmColors.cotton,
        appBar: AppBar(
          backgroundColor: GmColors.cotton,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: _phase == _Phase.player ? l.gmStopAndRest : MaterialLocalizations.of(context).closeButtonTooltip,
            icon: const Icon(Icons.close, color: GmColors.walnut),
            onPressed: () => switch (_phase) {
              _Phase.intro => Navigator.of(context).pop(),
              _Phase.player => _openRest(),
              _Phase.complete => _close('done'),
            },
          ),
          title: _phase == _Phase.player
              ? Text(
                  gmDigits(context, '${l.gmStepOf(_step + 1, _steps.length)} · ${_wayLabel(l)}'),
                  style: AppTextStyles.semiBold(locale),
                )
              : null,
        ),
        body: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: GmMotion.standard,
            child: switch (_phase) {
              _Phase.intro => _intro(l, locale),
              _Phase.player => _player(l, locale),
              _Phase.complete => _complete(l, locale),
            },
          ),
        ),
      ),
    ));
  }

  Widget _intro(AppLocalizations l, Locale locale) {
    final steps = _steps;
    return ListView(
      key: const ValueKey('intro'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          categoryName(_move.category)(l).toUpperCase(),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 1, color: GmColors.terracotta),
        ),
        const SizedBox(height: 6),
        Text(_move.name(l), style: AppTextStyles.semiBold(locale).copyWith(fontSize: 28)),
        const SizedBox(height: 6),
        Text(
          gmDigits(context, '${_move.minutes(l)} · ${l.gmStepsCount(steps.length)} · ${l.gmChair}'),
          style: const TextStyle(fontSize: 14, color: GmColors.muted),
        ),
        const SizedBox(height: 12),
        Text(_move.description(l), style: const TextStyle(fontSize: 16, height: 1.6, color: GmColors.walnut)),
        if (_canChooseWay) ...[
          const SizedBox(height: 18),
          Text(l.gmChooseWay, style: AppTextStyles.semiBold(locale)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _wayTile(l.gmSeated, l.gmEasier, true)),
              const SizedBox(width: 10),
              Expanded(child: _wayTile(l.gmStanding, l.gmStandard, false)),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: GmColors.saffronSoft, borderRadius: BorderRadius.circular(16)),
          child: Text(_move.caution(l), style: const TextStyle(fontSize: 14, height: 1.6, color: GmColors.walnut)),
        ),
        const SizedBox(height: 18),
        _moodCheck(
          l,
          locale,
          title: l.gmBeforeStart,
          mood: _moodBefore,
          energy: _energyBefore,
          onMood: (v) => setState(() => _moodBefore = v),
          onEnergy: (v) => setState(() => _energyBefore = v),
        ),
        const SizedBox(height: 22),
        GmButton(label: l.gmStart, onPressed: _start),
      ],
    );
  }

  Widget _wayTile(String title, String sub, bool seated) {
    final selected = _seated == seated;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _seated = seated),
        child: AnimatedContainer(
          duration: GmMotion.quick,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? GmColors.rosewater : GmColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? GmColors.plum : GmColors.border, width: selected ? 1.5 : 1),
          ),
          child: Column(
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: GmColors.walnut)),
              Text(sub, style: const TextStyle(fontSize: 13, color: GmColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moodCheck(
    AppLocalizations l,
    Locale locale, {
    required String title,
    required int? mood,
    required int? energy,
    required ValueChanged<int> onMood,
    required ValueChanged<int> onEnergy,
  }) {
    Widget row(String q, List<String> labels, int? value, ValueChanged<int> onTap) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q, style: const TextStyle(fontSize: 15, color: GmColors.walnut)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: SizedBox(width: double.infinity, child: Text(labels[i], textAlign: TextAlign.center)),
                      selected: value == i,
                      showCheckmark: false,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      selectedColor: GmColors.rosewater,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: value == i ? GmColors.plum : GmColors.border),
                      labelStyle: const TextStyle(fontSize: 14, color: GmColors.walnut),
                      onSelected: (_) => onTap(i),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: GmColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GmColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$title ${l.gmOptional}', style: AppTextStyles.semiBold(locale)),
          const SizedBox(height: 12),
          row(l.gmMoodQuestion,
              [l.moodCalibrationUnpleasant, l.moodCalibrationNeutral, l.moodCalibrationPleasant], mood, onMood),
          const SizedBox(height: 12),
          row(l.gmEnergyQuestion, [l.gmLow, l.gmMedium, l.gmHigh], energy, onEnergy),
          if (mood != null && energy != null) ...[
            const SizedBox(height: 10),
            Text('${l.gmYouFeel} ${moodLabel(l, mood, energy)}',
                style: const TextStyle(fontSize: 14, color: GmColors.plum, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _player(AppLocalizations l, Locale locale) {
    final step = _steps[_step];
    final calm = MediaQuery.disableAnimationsOf(context);
    final m = (_remaining ~/ 60).toString();
    final s = (_remaining % 60).toString().padLeft(2, '0');

    return Column(
      key: const ValueKey('player'),
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            children: [
              Semantics(
                label: gmDigits(context, l.gmStepOf(_step + 1, _steps.length)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _steps.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: i == _step && !calm && !_paused
                            ? _Glow(child: const Seed(color: GmColors.rose, size: 16))
                            : Seed(color: i < _step ? GmColors.plum : i == _step ? GmColors.rose : GmColors.rosewater, size: 16),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: _video != null && _video!.value.isInitialized
                      ? FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _video!.value.size.width,
                            height: _video!.value.size.height,
                            child: Semantics(label: step.title(l), image: true, child: VideoPlayer(_video!)),
                          ),
                        )
                      : Container(
                          color: GmColors.rosewater,
                          alignment: Alignment.center,
                          child: _Float(
                            enabled: !calm && !_paused,
                            child: Icon(
                              _seated ? Icons.chair_alt_outlined : Icons.accessibility_new,
                              size: 96,
                              color: GmColors.plum,
                              semanticLabel: step.title(l),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: 1 - _remaining / step.seconds,
                          strokeWidth: 5,
                          backgroundColor: GmColors.rosewater,
                          color: GmColors.plum,
                        ),
                        Text(gmDigits(context, '$m:$s'),
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GmColors.walnut)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(step.title(l), style: AppTextStyles.semiBold(locale).copyWith(fontSize: 22)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(step.text(l), style: const TextStyle(fontSize: 17, height: 1.6, color: GmColors.walnut)),
              const SizedBox(height: 10),
              Text(l.gmBreathCue, style: const TextStyle(fontSize: 14, height: 1.5, color: GmColors.muted)),
              if (_step < _steps.length - 1) ...[
                const SizedBox(height: 12),
                Text('${l.gmUpNext} ${_steps[_step + 1].title(l)}',
                    style: const TextStyle(fontSize: 14, color: GmColors.terracotta)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.outlined(
                tooltip: l.previous,
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                onPressed: _step == 0 ? null : () => _goTo(_step - 1),
                icon: const Icon(Icons.arrow_back_rounded), // mirrors in RTL
              ),
              IconButton.filled(
                tooltip: _paused ? l.resume : l.pause,
                iconSize: 36,
                constraints: const BoxConstraints(minWidth: 72, minHeight: 72),
                style: IconButton.styleFrom(backgroundColor: GmColors.plum),
                onPressed: () => _pause(!_paused),
                icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
              ),
              IconButton.outlined(
                tooltip: _step == _steps.length - 1 ? l.finish : l.next,
                iconSize: 28,
                constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                onPressed: _next,
                icon: const Icon(Icons.arrow_forward_rounded), // mirrors in RTL
              ),
            ],
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: GmColors.terracotta),
          onPressed: _openRest,
          child: Text(l.gmNotFeelingWell),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _complete(AppLocalizations l, Locale locale) {
    return ListView(
      key: const ValueKey('complete'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Seed(color: GmColors.plum, size: 22),
            SizedBox(width: 8),
            Seed(color: GmColors.rose, size: 22),
            SizedBox(width: 8),
            Seed(color: GmColors.saffron, size: 22),
          ],
        ),
        const SizedBox(height: 16),
        Text(l.gmWellDone, textAlign: TextAlign.center, style: AppTextStyles.semiBold(locale).copyWith(fontSize: 30)),
        const SizedBox(height: 6),
        Text(l.gmCalmMinute, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: GmColors.walnut)),
        const SizedBox(height: 4),
        Text('${_move.name(l)} · ${_wayLabel(l)}',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: GmColors.muted)),
        const SizedBox(height: 20),
        _moodCheck(
          l,
          locale,
          title: l.gmHowNow,
          mood: _moodAfter,
          energy: _energyAfter,
          onMood: (v) => setState(() => _moodAfter = v),
          onEnergy: (v) => setState(() => _energyAfter = v),
        ),
        if (_moodBefore != null && _energyBefore != null && _moodAfter != null && _energyAfter != null) ...[
          const SizedBox(height: 10),
          Text(
            l.gmBeforeNow(moodLabel(l, _moodBefore!, _energyBefore!), moodLabel(l, _moodAfter!, _energyAfter!)),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: GmColors.plum, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 14),
        Text(_seated ? l.gmSavedNoteSeated : l.gmSavedNote, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, height: 1.6, color: GmColors.muted)),
        const SizedBox(height: 20),
        GmButton(label: l.gmDone, onPressed: () => _close('done')),
        const SizedBox(height: 10),
        GmButton(label: l.gmTryAnother, outlined: true, onPressed: () => _close('another')),
      ],
    );
  }
}

/// Figure floats 4 px like slow breathing (4 s loop).
class _Float extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const _Float({required this.child, required this.enabled});

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: GmMotion.breath);

  @override
  Widget build(BuildContext context) {
    widget.enabled ? (_c.isAnimating ? null : _c.repeat()) : _c.stop();
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -4 * Curves.easeInOut.transform(1 - (2 * _c.value - 1).abs())),
        child: child,
      ),
      child: widget.child,
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}

/// Current-step seed glow (2.4 s loop).
class _Glow extends StatefulWidget {
  final Widget child;
  const _Glow({required this.child});

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: GmMotion.seed)..repeat(reverse: true);

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.55, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
          child: widget.child,
        ),
      );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }
}
