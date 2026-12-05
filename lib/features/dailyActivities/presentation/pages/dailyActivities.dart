import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:wellmate/core/theme/colors.dart';
import 'package:wellmate/core/theme/textStyles.dart';
import 'package:wellmate/core/utils/getIcon.dart';
import 'package:wellmate/core/utils/getProperText.dart';
import 'package:wellmate/core/utils/timeUtils.dart';

import 'package:wellmate/features/home/presentation/providers/homeProvider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/activity.dart';
import '../providers/activityProvider.dart';
import '../../../shell/presentation/navigationProvider.dart';

// Approved design: "WellMate Daily Activities redesign" canvas (journey card on top deferred).
const _paper = Color(0xFFFBF7F0);
const _page = Color(0xFFF5EFE3);
const _line = Color(0xFFE7DDCF);
const _ring = Color(0xFFD9C6C2);
const _muted = Color(0xFF6B5F5D);
const _plum = AppColors.appGreen;
const _doneBg = Color(0xFFF3E6E3);
const _maxGlasses = 8;

enum _Cat { calm, move, reflect, care }

enum _Slot { morning, anytime, evening }

// (tile, ink, dot) from the brand book; each ink passes 4.5:1 on its tile.
const _catColors = {
  _Cat.calm: (Color(0xFFEBD7D6), Color(0xFF6E4A55), Color(0xFFC17A82)),
  _Cat.move: (Color(0xFFF3DDD2), Color(0xFF9A5240), Color(0xFFA85A44)),
  _Cat.reflect: (Color(0xFFF5E6CF), Color(0xFF7F5320), Color(0xFFC8893A)),
  _Cat.care: (Color(0xFFE9E2D4), Color(0xFF5C4A3C), Color(0xFF8C7A68)),
};

// Keyed by the seeded activity title; unknown titles fall back to Calm / Any time.
const _meta = {
  'activity_breathing': (_Cat.calm, _Slot.anytime),
  'activity_body_scan': (_Cat.calm, _Slot.anytime),
  'activity_movement': (_Cat.move, _Slot.anytime),
  'stretch': (_Cat.move, _Slot.anytime),
  'gentle_movement': (_Cat.move, _Slot.anytime),
  'activity_hydration': (_Cat.care, _Slot.anytime),
  'activity_mood_calibration': (_Cat.reflect, _Slot.morning),
  'morning_intentions': (_Cat.reflect, _Slot.morning),
  'evening_close': (_Cat.reflect, _Slot.evening),
};

_Cat _catOf(Activity a) => _meta[a.title]?.$1 ?? _Cat.calm;
_Slot _slotOf(Activity a) => _meta[a.title]?.$2 ?? _Slot.anytime;
bool _isWater(Activity a) => a.title == 'activity_hydration';
bool _isDone(Activity a) => !a.isActive;

class DailyActivitiesPage extends ConsumerStatefulWidget {
  const DailyActivitiesPage({super.key});

  @override
  ConsumerState<DailyActivitiesPage> createState() => _DailyActivitiesPageState();
}

class _DailyActivitiesPageState extends ConsumerState<DailyActivitiesPage> {
  _Cat? _filter;
  final Set<_Slot> _expanded = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final p = Provider.of<ActivityProvider>(context, listen: false);
      p.seedIfEmpty();
      p.loadTodayHydrationGlasses();
    });
  }

  Future<void> _open(Activity item) async {
    final activityProvider = context.read<ActivityProvider>();
    final result = await context.push<Object?>(item.route);
    if (!mounted) return;
    if (_isWater(item)) await activityProvider.loadTodayHydrationGlasses();
    // Finished activities can be repeated; only the first finish of the day counts.
    if (result != "activity completed" || _isDone(item)) return;

    await activityProvider.toggleComplete(item);
    if (!mounted) return;

    final homeProvider = context.read<HomeProvider>();
    await homeProvider.loadLevel();
    final diff = TimeUtils().calculateDayDifference(homeProvider.lastDate ?? "");
    if (diff != 0 || homeProvider.level == 0) {
      await homeProvider.increaseLevel();
      ref.read(navigationIndexProvider.notifier).state = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final provider = Provider.of<ActivityProvider>(context);
    final activities = provider.activities;
    final calm = MediaQuery.disableAnimationsOf(context);

    final hour = DateTime.now().hour;
    final tod = hour >= 4 && hour < 12
        ? _Slot.morning
        : hour >= 12 && hour < 18
            ? null // afternoon
            : _Slot.evening;
    final order = switch (tod) {
      _Slot.morning => [_Slot.morning, _Slot.anytime, _Slot.evening],
      _Slot.evening => [_Slot.evening, _Slot.anytime, _Slot.morning],
      _ => [_Slot.anytime, _Slot.evening, _Slot.morning],
    };
    final todLabel = switch (tod) {
      _Slot.morning => loc.daTodMorning,
      _Slot.evening => loc.daTodEvening,
      _ => loc.daTodAfternoon,
    };

    final candidates = activities.where((a) => !_isDone(a) && !_isWater(a));
    final heroSlot = tod ?? _Slot.anytime;
    final hero = candidates.where((a) => _slotOf(a) == heroSlot).firstOrNull ?? candidates.firstOrNull;

    final head = AppTextStyles.semiBold(locale);

    final children = <Widget>[
      Text(TimeUtils.getFormattedDate(DateTime.now(), locale.languageCode),
          style: head.copyWith(fontSize: 13, fontWeight: FontWeight.w500, color: _muted)),
      const SizedBox(height: 2),
      Semantics(header: true, child: Text(loc.daToday, style: head.copyWith(fontSize: 32))),
      const SizedBox(height: 18),
      if (activities.isNotEmpty)
        hero != null
            ? _HeroCard(
                label: '${loc.daRightNow} · $todLabel',
                name: getActivityTitle(hero.title, loc),
                why: _why(hero.title, loc),
                start: '${loc.daStart} · ${hero.duration} ${loc.minute}',
                cat: _catOf(hero),
                icon: getIcon(hero.iconPath),
                locale: locale,
                onTap: () => _open(hero),
              )
            : _AllDoneCard(title: loc.daAllTitle, msg: loc.daAllMsg, locale: locale),
      const SizedBox(height: 18),
      Semantics(
        label: loc.daFilterLabel,
        container: true,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [null, ..._Cat.values].map((c) {
              final on = _filter == c;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  selected: on,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = c),
                  backgroundColor: _paper,
                  selectedColor: _plum,
                  shape: StadiumBorder(side: BorderSide(color: on ? _plum : _line)),
                  avatar: CircleAvatar(
                    radius: 4,
                    backgroundColor: c == null ? (on ? _paper : _plum) : _catColors[c]!.$3,
                  ),
                  label: Text(_catLabel(c, loc),
                      style: head.copyWith(
                          fontSize: 14, fontWeight: FontWeight.w500, color: on ? Colors.white : AppColors.textPrimary)),
                ),
              );
            }).toList(),
          ),
        ),
      ),
      for (final slot in order) ..._section(slot, activities, provider.hydrationGlasses, loc, locale, calm),
    ];

    return Scaffold(
      backgroundColor: _page,
      body: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: calm ? Duration.zero : const Duration(milliseconds: 500),
        curve: const Cubic(.2, .7, .2, 1),
        builder: (context, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
        ),
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 96), children: children),
      ),
    );
  }

  List<Widget> _section(_Slot slot, List<Activity> all, int glasses, AppLocalizations loc, Locale locale, bool calm) {
    final items = all.where((a) => _slotOf(a) == slot && (_filter == null || _catOf(a) == _filter)).toList();
    if (items.isEmpty) return const [];
    final (title, hint) = switch (slot) {
      _Slot.morning => (loc.daSecMorning, loc.daSecMorningHint),
      _Slot.anytime => (loc.daSecAnytime, loc.daSecAnytimeHint),
      _Slot.evening => (loc.daSecEvening, loc.daSecEveningHint),
    };
    final collapsed = items.every(_isDone) && !_expanded.contains(slot);
    final head = AppTextStyles.semiBold(locale);

    return [
      const SizedBox(height: 22),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Semantics(header: true, child: Text(title, style: head.copyWith(fontSize: 18))),
            const SizedBox(width: 12),
            Expanded(
              child: Text(hint,
                  textAlign: TextAlign.end,
                  style: head.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: _muted)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (collapsed)
        Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _ring),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _expanded.add(slot)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  const Icon(Icons.check_rounded, color: _plum, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(loc.daAllDoneSection(items.length),
                        style: head.copyWith(fontSize: 14, fontWeight: FontWeight.w500, color: _plum)),
                  ),
                  Text(loc.daShow, style: head.copyWith(fontSize: 14, fontWeight: FontWeight.w400, color: _muted)),
                ]),
              ),
            ),
          ),
        )
      else
        for (final a in items) _card(a, glasses, loc, locale, calm),
    ];
  }

  Widget _card(Activity a, int glasses, AppLocalizations loc, Locale locale, bool calm) {
    final done = _isDone(a);
    final water = _isWater(a);
    final (tile, ink, _) = _catColors[_catOf(a)]!;
    final filled = done && water ? _maxGlasses : glasses.clamp(0, _maxGlasses);
    final meta = water
        ? loc.daGlasses(filled)
        : done
            ? loc.daDoneToday
            : '${a.duration} ${loc.minute} · ${_catLabel(_catOf(a), loc)}';
    final name = getActivityTitle(a.title, loc);
    final head = AppTextStyles.semiBold(locale);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: '$name, $meta',
        excludeSemantics: true,
        child: Material(
          color: done ? _doneBg : _paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: done ? tile : _line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _open(a),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: done ? _paper : tile, borderRadius: BorderRadius.circular(16)),
                    child: Icon(getIcon(a.iconPath), color: ink, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: head.copyWith(fontSize: 16, height: 1.3)),
                        const SizedBox(height: 4),
                        Text(meta,
                            style: head.copyWith(
                                fontSize: 13, fontWeight: FontWeight.w400, color: done ? _plum : _muted)),
                        if (water) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: List.generate(
                              _maxGlasses,
                              // Bars shrink on narrow phones instead of overflowing.
                              (i) => Flexible(
                                child: Container(
                                  height: 6,
                                  constraints: const BoxConstraints(maxWidth: 18),
                                  margin: const EdgeInsetsDirectional.only(end: 4),
                                  decoration: BoxDecoration(
                                    color: i < filled ? const Color(0xFF5C4A3C) : const Color(0xFFE3D9CB),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  done
                      ? TweenAnimationBuilder<double>(
                          key: const ValueKey('done'),
                          tween: Tween(begin: calm ? 1 : .6, end: 1),
                          duration: calm ? Duration.zero : const Duration(milliseconds: 400),
                          curve: Curves.easeOutBack,
                          builder: (context, s, child) => Transform.scale(scale: s, child: child),
                          child: const CircleAvatar(
                            radius: 20,
                            backgroundColor: _plum,
                            child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
                          ),
                        )
                      : Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: _ring, width: 1.5),
                          ),
                          // Directional arrow flips for RTL.
                          child: const Icon(Icons.arrow_forward_rounded, color: _plum, size: 18),
                        ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _catLabel(_Cat? c, AppLocalizations loc) => switch (c) {
      null => loc.daCatAll,
      _Cat.calm => loc.daCatCalm,
      _Cat.move => loc.daCatMove,
      _Cat.reflect => loc.daCatReflect,
      _Cat.care => loc.daCatCare,
    };

String _why(String title, AppLocalizations loc) => switch (title) {
      'activity_breathing' => loc.daWhyBreathing,
      'activity_body_scan' => loc.daWhyBodyScan,
      'activity_movement' => loc.daWhyMovement,
      'stretch' => loc.daWhyStretch,
      'gentle_movement' => loc.daWhyGentle,
      'activity_hydration' => loc.daWhyHydration,
      'activity_mood_calibration' => loc.daWhyMood,
      'morning_intentions' => loc.daWhyIntentions,
      'evening_close' => loc.daWhyEveningClose,
      _ => '',
    };

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.label,
    required this.name,
    required this.why,
    required this.start,
    required this.cat,
    required this.icon,
    required this.locale,
    required this.onTap,
  });

  final String label, name, why, start;
  final _Cat cat;
  final IconData icon;
  final Locale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final head = AppTextStyles.semiBold(locale);
    const soft = Color(0xFFF3E3E1);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: _plum, borderRadius: BorderRadius.circular(24)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: head.copyWith(fontSize: 12, letterSpacing: .6, color: soft)),
                const SizedBox(height: 6),
                Text(name, style: head.copyWith(fontSize: 23, height: 1.2, color: Colors.white)),
                const SizedBox(height: 6),
                Text(why, style: head.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.45, color: soft)),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: _paper,
                    foregroundColor: _plum,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: const StadiumBorder(),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: Text(start, style: head.copyWith(fontSize: 15, color: _plum)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // shortcut: category icon stands in for the character art in the canvas; swap in the asset once it is exported.
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: _catColors[cat]!.$1, borderRadius: BorderRadius.circular(20)),
            child: Icon(icon, color: _catColors[cat]!.$2, size: 36),
          ),
        ],
      ),
    );
  }
}

class _AllDoneCard extends StatelessWidget {
  const _AllDoneCard({required this.title, required this.msg, required this.locale});

  final String title, msg;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final head = AppTextStyles.semiBold(locale);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _plum, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: head.copyWith(fontSize: 22, color: Colors.white)),
          const SizedBox(height: 6),
          Text(msg, style: head.copyWith(fontSize: 14, fontWeight: FontWeight.w400, color: const Color(0xFFF3E3E1))),
        ],
      ),
    );
  }
}
