import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wellmate/core/seed/defaultActivities.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementCatalog.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementSessionPage.dart';

void main() {
  group('safetyLevelFor', () {
    test('all no -> clear', () => expect(safetyLevelFor([1, 1, 1, 1, 1, 1]), SafetyLevel.clear));
    test('heart or chest pain yes -> doctor first', () {
      expect(safetyLevelFor([0, 1, 1, 1, 1, 1]), SafetyLevel.doctorFirst);
      expect(safetyLevelFor([1, 0, 1, 1, 1, 1]), SafetyLevel.doctorFirst);
    });
    test('not sure counts as yes', () {
      expect(safetyLevelFor([2, 1, 1, 1, 1, 1]), SafetyLevel.doctorFirst);
      expect(safetyLevelFor([1, 1, 1, 1, 1, 2]), SafetyLevel.seatedFirst);
    });
    test('questions 3-6 -> seated first', () {
      for (var i = 2; i < 6; i++) {
        final a = List<int?>.filled(6, 1)..[i] = 0;
        expect(safetyLevelFor(a), SafetyLevel.seatedFirst);
      }
    });
  });

  test('catalog: 4 MVP moves, no Tai Chi, valid steps and bundled clips', () {
    expect(gentleMoves.map((m) => m.key),
        ['standing_tall', 'shoulder_rolls', 'upper_body_twist', 'sit_to_stand']);
    for (final m in gentleMoves) {
      expect(m.seated, isNotNull, reason: '${m.key} needs a seated version');
      for (final seated in [true, false]) {
        for (final s in m.steps(seated: seated)) {
          expect(s.seconds, greaterThan(0));
          if (s.video != null) expect(File(s.video!).existsSync(), isTrue, reason: s.video);
        }
      }
    }
  });

  test('suggestion never picks a move that needs standing', () {
    for (var h = 0; h < 24; h++) {
      expect(suggestionFor(DateTime(2026, 1, 1, h)).needsStanding, isFalse);
    }
  });

  test('daily activities row exists for the session log id', () {
    final row = defaultActivities.firstWhere((a) => a.id == gentleMovementActivityId);
    expect(row.route, '/gentle-movement');
  });
}
