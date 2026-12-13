import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/services/marks_service.dart';
import 'package:school_app/services/progress_service.dart';

Mark _m(String subject, String term, num marks, {bool absent = false}) => Mark(
      studentUid: 's',
      assessmentId: '$subject$term$marks',
      subject: subject,
      name: 'Test',
      term: term,
      marks: absent ? null : marks,
      maxMarks: 100,
      absent: absent,
      remark: '',
    );

void main() {
  test('empty data gives no scores and no badges', () {
    final p = ProgressService.compute(thisMonth: const {}, allMonths: const [{}], homeworkIds: const [], done: const {}, marks: const []);
    expect(p.attendancePct, isNull);
    expect(p.homeworkPct, isNull);
    expect(p.marksPct, isNull);
    expect(p.badges, isEmpty);
  });

  test('works out percents and badges', () {
    final month = {for (var d = 1; d <= 6; d++) d: 'Present'};
    final p = ProgressService.compute(
      thisMonth: month,
      allMonths: [month, {1: 'Present', 2: 'Absent'}],
      homeworkIds: const ['a', 'b', 'c'],
      done: const {'a': true, 'b': true, 'c': true},
      marks: [_m('Maths', 'Term 1', 80), _m('Maths', 'Term 2', 95), _m('Science', 'Term 2', 90), _m('English', 'Term 2', 0, absent: true)],
    );
    expect(p.attendancePct!.round(), 88); // 7 of 8
    expect(p.homeworkPct, 100);
    expect(p.subjects.keys, ['Maths', 'Science']);
    expect(p.terms.keys, ['Term 1', 'Term 2']);
    final names = p.badges.map((b) => b.text).toList();
    expect(names, contains('Full attendance this month'));
    expect(names, contains('All homework done'));
    expect(names, isNot(contains('A1 in Maths'))); // 87.5%
    expect(names, contains('Improving marks'));
  });
}
