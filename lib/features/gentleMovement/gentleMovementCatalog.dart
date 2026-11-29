import '../../l10n/app_localizations.dart';

typedef LocText = String Function(AppLocalizations loc);

enum GentleCategory { grounding, mobility, release, strength }

/// 0 = no flags, 1 = seated options first, 2 = check with a doctor first (seated only).
enum SafetyLevel { clear, seatedFirst, doctorFirst }

/// Answers: 0 yes, 1 no, 2 not sure ("not sure" counts as yes).
/// Questions 1-2 (heart, chest pain) -> doctor first; 3-6 -> seated first.
SafetyLevel safetyLevelFor(List<int?> answers) {
  bool flagged(int i) => answers[i] == 0 || answers[i] == 2;
  if (flagged(0) || flagged(1)) return SafetyLevel.doctorFirst;
  if ([2, 3, 4, 5].any(flagged)) return SafetyLevel.seatedFirst;
  return SafetyLevel.clear;
}

class GentleStep {
  final LocText title;
  final LocText text;
  final int seconds;

  /// Looping illustration clip; null shows a calm text card instead.
  final String? video;

  const GentleStep({
    required this.title,
    required this.text,
    required this.seconds,
    this.video,
  });
}

class GentleMove {
  final String key;
  final GentleCategory category;
  final LocText name;
  final LocText summary;
  final LocText description;
  final LocText caution;
  final LocText minutes;
  final List<GentleStep>? seated;
  final List<GentleStep>? standing;

  /// Needs standing up even in its only version (Sit-to-Stand).
  final bool needsStanding;

  const GentleMove({
    required this.key,
    required this.category,
    required this.name,
    required this.summary,
    required this.description,
    required this.caution,
    required this.minutes,
    this.seated,
    this.standing,
    this.needsStanding = false,
  });

  List<GentleStep> steps({required bool seated}) =>
      (seated ? this.seated : standing) ?? (this.seated ?? standing)!;
}

const _stand = 'assets/videos/gm-stand.mp4';
const _reach = 'assets/videos/gm-reach.mp4';
const _hips = 'assets/videos/gm-hips.mp4';
const _sit = 'assets/videos/gm-sit.mp4';
const _sitReach = 'assets/videos/gm-sit-reach.mp4';
const _sitStand = 'assets/videos/gm-sit-stand.mp4';

final List<GentleMove> gentleMoves = [
  GentleMove(
    key: 'standing_tall',
    category: GentleCategory.grounding,
    name: (l) => l.gmStandingTall,
    summary: (l) => l.gmStandingTallSummary,
    description: (l) => l.gmStandingTallDesc,
    caution: (l) => l.gmStandingTallCaution,
    minutes: (l) => l.gmMin1,
    seated: [
      GentleStep(title: (l) => l.gmStSitTall, text: (l) => l.gmStSitTallText, seconds: 20, video: _sit),
      GentleStep(title: (l) => l.gmStReach, text: (l) => l.gmStReachText, seconds: 20, video: _sitReach),
      GentleStep(title: (l) => l.gmStRest, text: (l) => l.gmStRestText, seconds: 20, video: _sit),
    ],
    standing: [
      GentleStep(title: (l) => l.gmStStandTall, text: (l) => l.gmStStandTallText, seconds: 20, video: _stand),
      GentleStep(title: (l) => l.gmStReach, text: (l) => l.gmStReachText, seconds: 20, video: _reach),
      GentleStep(title: (l) => l.gmStRest, text: (l) => l.gmStRestText, seconds: 20, video: _stand),
    ],
  ),
  GentleMove(
    key: 'shoulder_rolls',
    category: GentleCategory.mobility,
    name: (l) => l.gmShoulderRolls,
    summary: (l) => l.gmShoulderRollsSummary,
    description: (l) => l.gmShoulderRollsDesc,
    caution: (l) => l.gmShoulderRollsCaution,
    minutes: (l) => l.gmMin1,
    // shortcut: no shoulder-roll clip yet, the still sitting/standing pose stands in; add a real clip in the same art style.
    seated: [
      GentleStep(title: (l) => l.gmSrReady, text: (l) => l.gmSrReadyText, seconds: 15, video: _sit),
      GentleStep(title: (l) => l.gmSrBack, text: (l) => l.gmSrBackText, seconds: 25, video: _sit),
      GentleStep(title: (l) => l.gmSrForward, text: (l) => l.gmSrForwardText, seconds: 20, video: _sit),
    ],
    standing: [
      GentleStep(title: (l) => l.gmSrReady, text: (l) => l.gmSrReadyText, seconds: 15, video: _stand),
      GentleStep(title: (l) => l.gmSrBack, text: (l) => l.gmSrBackText, seconds: 25, video: _stand),
      GentleStep(title: (l) => l.gmSrForward, text: (l) => l.gmSrForwardText, seconds: 20, video: _stand),
    ],
  ),
  GentleMove(
    key: 'upper_body_twist',
    category: GentleCategory.release,
    name: (l) => l.gmTwist,
    summary: (l) => l.gmTwistSummary,
    description: (l) => l.gmTwistDesc,
    caution: (l) => l.gmTwistCaution,
    minutes: (l) => l.gmMin1to2,
    seated: [
      GentleStep(title: (l) => l.gmTwReady, text: (l) => l.gmTwReadySeatedText, seconds: 15, video: _sit),
      GentleStep(title: (l) => l.gmTwLeft, text: (l) => l.gmTwLeftText, seconds: 25, video: _sit),
      GentleStep(title: (l) => l.gmTwRight, text: (l) => l.gmTwRightText, seconds: 25, video: _sit),
      GentleStep(title: (l) => l.gmTwCentre, text: (l) => l.gmTwCentreText, seconds: 15, video: _sit),
    ],
    standing: [
      GentleStep(title: (l) => l.gmTwReady, text: (l) => l.gmTwReadyStandingText, seconds: 15, video: _hips),
      GentleStep(title: (l) => l.gmTwLeft, text: (l) => l.gmTwLeftText, seconds: 25, video: _hips),
      GentleStep(title: (l) => l.gmTwRight, text: (l) => l.gmTwRightText, seconds: 25, video: _hips),
      GentleStep(title: (l) => l.gmTwCentre, text: (l) => l.gmTwCentreText, seconds: 15, video: _hips),
    ],
  ),
  GentleMove(
    key: 'sit_to_stand',
    category: GentleCategory.strength,
    name: (l) => l.gmSitToStand,
    summary: (l) => l.gmSitToStandSummary,
    description: (l) => l.gmSitToStandDesc,
    caution: (l) => l.gmSitToStandCaution,
    minutes: (l) => l.gmMin1to2,
    needsStanding: true,
    seated: [
      GentleStep(title: (l) => l.gmSsReady, text: (l) => l.gmSsReadyText, seconds: 20, video: _sit),
      GentleStep(title: (l) => l.gmSsStand, text: (l) => l.gmSsStandText, seconds: 45, video: _sitStand),
      GentleStep(title: (l) => l.gmSsRest, text: (l) => l.gmSsRestText, seconds: 20, video: _sit),
    ],
  ),
];

/// Rule-based "Today's suggestion": morning loosens, midday releases, evening grounds.
GentleMove suggestionFor(DateTime now) {
  final h = now.hour;
  final key = h < 11
      ? 'shoulder_rolls'
      : h < 17
          ? 'upper_body_twist'
          : 'standing_tall';
  return gentleMoves.firstWhere((m) => m.key == key);
}

LocText categoryName(GentleCategory c) => switch (c) {
      GentleCategory.grounding => (l) => l.gmCatGrounding,
      GentleCategory.mobility => (l) => l.gmCatMobility,
      GentleCategory.release => (l) => l.gmCatRelease,
      GentleCategory.strength => (l) => l.gmCatStrength,
    };

/// Mood x energy grid, reusing Mood Calibration's labels.
/// mood: 0 unpleasant, 1 neutral, 2 pleasant; energy: 0 low, 1 medium, 2 high.
String moodLabel(AppLocalizations l, int mood, int energy) => [
      [l.moodCalibrationTired, l.moodCalibrationSad, l.moodCalibrationTense],
      [l.moodCalibrationQuiet, l.moodCalibrationOkay, l.moodCalibrationAlert],
      [l.moodCalibrationCalm, l.moodCalibrationHappy, l.moodCalibrationExcited],
    ][mood][energy];
