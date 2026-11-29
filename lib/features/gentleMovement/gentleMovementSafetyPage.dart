import 'package:flutter/material.dart';

import '../../core/theme/textStyles.dart';
import '../../l10n/app_localizations.dart';
import 'gentleMovementCatalog.dart';
import 'gentleTheme.dart';

/// One-time safety check. Pops with the resulting [SafetyLevel], or null if closed.
class GentleMovementSafetyPage extends StatefulWidget {
  const GentleMovementSafetyPage({super.key});

  @override
  State<GentleMovementSafetyPage> createState() => _GentleMovementSafetyPageState();
}

class _GentleMovementSafetyPageState extends State<GentleMovementSafetyPage> {
  // 0 yes, 1 no, 2 not sure; nothing pre-selected.
  final List<int?> _answers = List.filled(6, null);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final questions = [l.gmQ1, l.gmQ2, l.gmQ3, l.gmQ4, l.gmQ5, l.gmQ6];
    final options = [l.gmYes, l.gmNo, l.gmNotSure];
    final done = !_answers.contains(null);
    final level = done ? safetyLevelFor(_answers) : null;

    return gmTheme(context, Scaffold(
      backgroundColor: GmColors.cotton,
      appBar: AppBar(
        backgroundColor: GmColors.cotton,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(l.gmSafetyTitle, style: AppTextStyles.semiBold(locale).copyWith(fontSize: 20)),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(l.gmSafetyIntro, style: const TextStyle(fontSize: 15, height: 1.6, color: GmColors.muted)),
            const SizedBox(height: 16),
            for (var i = 0; i < questions.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: GmColors.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: GmColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(questions[i], style: const TextStyle(fontSize: 16, height: 1.5, color: GmColors.walnut)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var o = 0; o < options.length; o++)
                          ChoiceChip(
                            label: Text(options[o]),
                            selected: _answers[i] == o,
                            showCheckmark: false,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            selectedColor: GmColors.rosewater,
                            backgroundColor: Colors.white,
                            side: BorderSide(color: _answers[i] == o ? GmColors.plum : GmColors.border),
                            labelStyle: const TextStyle(color: GmColors.walnut, fontSize: 15),
                            onSelected: (_) => setState(() => _answers[i] = o),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (level != null && level != SafetyLevel.clear)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: GmColors.saffronSoft, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  level == SafetyLevel.doctorFirst ? l.gmSafetyDoctorFirst : l.gmSafetySeatedFirst,
                  style: const TextStyle(fontSize: 15, height: 1.6, color: GmColors.walnut),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: GmColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: GmColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.gmEveryTime, style: AppTextStyles.semiBold(locale)),
                  const SizedBox(height: 6),
                  Text(l.gmEveryTimeText, style: const TextStyle(fontSize: 15, height: 1.6, color: GmColors.walnut)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            GmButton(
              label: l.gmUnderstand,
              onPressed: level == null
                  ? null
                  : () async {
                      await saveSafetyLevel(level);
                      if (context.mounted) Navigator.of(context).pop(level);
                    },
            ),
          ],
        ),
      ),
    ));
  }
}
