import 'package:flutter/material.dart';

import '../../core/theme/textStyles.dart';
import '../../l10n/app_localizations.dart';
import 'gentleMovementCatalog.dart';
import 'gentleMovementSafetyPage.dart';
import 'gentleMovementSessionPage.dart';
import 'gentleTheme.dart';

/// Daily Activities entry "Gentle Movement". Pops 'activity completed' once if any session finished.
class GentleMovementHubPage extends StatefulWidget {
  const GentleMovementHubPage({super.key});

  @override
  State<GentleMovementHubPage> createState() => _GentleMovementHubPageState();
}

class _GentleMovementHubPageState extends State<GentleMovementHubPage> {
  SafetyLevel? _level;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    loadSafetyLevel().then((level) {
      if (!mounted) return;
      setState(() => _level = level);
      if (level == null) _openSafety();
    });
  }

  Future<SafetyLevel?> _openSafety() async {
    final level = await Navigator.of(context).push<SafetyLevel>(
      MaterialPageRoute(builder: (_) => const GentleMovementSafetyPage()),
    );
    if (level != null && mounted) setState(() => _level = level);
    return level;
  }

  Future<void> _open(GentleMove move) async {
    final level = _level ?? await _openSafety();
    if (level == null || !mounted) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => GentleMovementSessionPage(move: move, level: level)),
    );
    if (result == null || !mounted) return;
    setState(() => _completed = true);
    if (result == 'done') Navigator.of(context).pop('activity completed');
  }

  bool _locked(GentleMove m) => m.needsStanding && _level == SafetyLevel.doctorFirst;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final suggestion = suggestionFor(DateTime.now());

    return gmTheme(context, PopScope(
      canPop: !_completed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop('activity completed');
      },
      child: Scaffold(
        backgroundColor: GmColors.cotton,
        appBar: AppBar(
          backgroundColor: GmColors.cotton,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(l.gmTitle, style: AppTextStyles.semiBold(locale).copyWith(fontSize: 20)),
          actions: [
            IconButton(
              tooltip: l.gmSafetyTitle,
              icon: const Icon(Icons.shield_outlined, color: GmColors.plum),
              onPressed: _openSafety,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(l.gmHubIntro, style: const TextStyle(fontSize: 15, height: 1.6, color: GmColors.muted)),
              if (_level == SafetyLevel.doctorFirst) ...[
                const SizedBox(height: 14),
                _banner(l.gmSafetyDoctorFirst),
              ],
              const SizedBox(height: 18),
              _suggestionCard(l, locale, suggestion),
              for (final c in GentleCategory.values) ...[
                const SizedBox(height: 22),
                Text(
                  categoryName(c)(l).toUpperCase(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                    color: GmColors.terracotta,
                  ),
                ),
                const SizedBox(height: 10),
                for (final m in gentleMoves.where((m) => m.category == c)) _moveCard(l, locale, m),
              ],
              const SizedBox(height: 22),
              Text(l.gmDisclaimer, style: const TextStyle(fontSize: 13, height: 1.6, color: GmColors.muted)),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _banner(String text) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: GmColors.saffronSoft, borderRadius: BorderRadius.circular(16)),
        child: Text(text, style: const TextStyle(fontSize: 14, height: 1.6, color: GmColors.walnut)),
      );

  Widget _suggestionCard(AppLocalizations l, Locale locale, GentleMove m) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: GmColors.plum, borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.gmTodaysSuggestion.toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1, color: GmColors.rosewater),
            ),
            const SizedBox(height: 8),
            Text(m.name(l), style: AppTextStyles.semiBold(locale).copyWith(fontSize: 22, color: Colors.white)),
            const SizedBox(height: 4),
            Text(
              '${m.minutes(l)} · ${_badge(l, m)} · ${m.summary(l)}',
              style: const TextStyle(fontSize: 14, height: 1.5, color: GmColors.rosewater),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => _open(m),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: GmColors.plum,
                minimumSize: const Size(120, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(l.gmStart),
            ),
          ],
        ),
      );

  String _badge(AppLocalizations l, GentleMove m) => m.needsStanding
      ? l.gmWithChair
      : m.standing != null && m.seated != null
          ? l.gmSeatedOrStanding
          : l.gmSeated;

  Widget _moveCard(AppLocalizations l, Locale locale, GentleMove m) {
    final locked = _locked(m);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: GmColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GmColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: locked ? null : () => _open(m),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name(l), style: AppTextStyles.semiBold(locale).copyWith(fontSize: 17)),
                      const SizedBox(height: 4),
                      Text(
                        locked ? l.gmAskDoctorFirst : '${m.minutes(l)} · ${m.summary(l)}',
                        style: const TextStyle(fontSize: 14, height: 1.5, color: GmColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: GmColors.rosewater, borderRadius: BorderRadius.circular(12)),
                  child: Text(_badge(l, m), style: const TextStyle(fontSize: 12, color: GmColors.plum)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
