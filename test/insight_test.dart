import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/insight_service.dart';
import 'package:school_app/services/progress_service.dart';

Progress _p({double? att, int days = 20, Map<String, double> subjects = const {}, Map<String, double> terms = const {}, int hwDone = 0, int hwTotal = 0}) =>
    Progress(
      attendancePct: att,
      attendanceDays: days,
      homeworkDone: hwDone,
      homeworkTotal: hwTotal,
      marksPct: subjects.isEmpty ? null : subjects.values.reduce((a, b) => a + b) / subjects.length,
      subjects: subjects,
      terms: terms,
      badges: const [],
    );

void main() {
  final today = DateTime(2026, 12, 13);

  test('no data gives the starter tip', () {
    final l = InsightService.build(progress: _p(), focusMinutes: const {}, exams: const [], overdueHomework: 0, pendingHomework: 0, today: today);
    expect(l.first.kind, 'start');
  });

  test('tips come from real results', () {
    final l = InsightService.build(
      progress: _p(att: 70, subjects: {'Maths': 55, 'English': 92}, terms: {'Term 1': 80, 'Term 2': 70}, hwDone: 2, hwTotal: 5),
      focusMinutes: const {},
      exams: [(title: 'Maths unit test', subject: 'Maths', date: DateTime(2026, 12, 16))],
      overdueHomework: 2,
      pendingHomework: 3,
      today: today,
    );
    final kinds = [for (final i in l) i.kind];
    expect(kinds.first, 'exam');
    expect(l.first.title, contains('in 3 days'));
    expect(l.first.text, contains('55%'));
    expect(kinds, containsAll(['homework', 'weak', 'down', 'attendance', 'strong', 'focus']));
    expect(kinds, isNot(contains('start')));
  });

  test('past and far exams are ignored', () {
    final l = InsightService.build(
      progress: _p(att: 96),
      focusMinutes: const {'Maths': 75},
      exams: [
        (title: 'Old', subject: 'Maths', date: DateTime(2026, 12, 1)),
        (title: 'Far', subject: 'Maths', date: DateTime(2027, 2, 1)),
      ],
      overdueHomework: 0,
      pendingHomework: 0,
      today: today,
    );
    expect(l.where((i) => i.kind == 'exam'), isEmpty);
    expect(l.map((i) => i.title), contains('75 focus minutes this week'));
  });
}
