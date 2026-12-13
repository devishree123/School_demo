import 'attendance_service.dart';
import 'homework_service.dart';
import 'marks_service.dart';

/// An earned badge. [kind] picks the icon and colour in the app.
class ProgressBadge {
  const ProgressBadge(this.kind, this.text);
  final String kind; // attendance | homework | marks | subject | improving
  final String text;
}

/// A child's progress, worked out from attendance, homework and published marks.
class Progress {
  const Progress({
    required this.attendancePct,
    required this.attendanceDays,
    required this.homeworkDone,
    required this.homeworkTotal,
    required this.marksPct,
    required this.subjects,
    required this.terms,
    required this.badges,
  });

  /// null when nothing is marked/assigned/published yet.
  final double? attendancePct;
  final int attendanceDays;
  final int homeworkDone;
  final int homeworkTotal;
  final double? marksPct;

  /// Subject -> percent over all published tests.
  final Map<String, double> subjects;

  /// Term -> overall percent, in term order.
  final Map<String, double> terms;
  final List<ProgressBadge> badges;

  double? get homeworkPct => homeworkTotal == 0 ? null : homeworkDone * 100 / homeworkTotal;
}

/// Works out progress and badges on the device from data the parent may already read
/// (studentAttendance, homework + homeworkStatus, published marks). Nothing extra is stored,
/// so badges can't be faked by writing to the database and always match the latest data.
class ProgressService {
  static const _counted = {'Present', 'Absent', 'Leave'};

  /// Loads the last [months] months of attendance, the class homework, and published marks, then computes.
  static Future<Progress> load(String schoolId, String studentUid, String classId, {int months = 3}) async {
    final now = DateTime.now();
    final monthDays = await Future.wait([
      for (var i = 0; i < months; i++) AttendanceService.studentMonth(schoolId, studentUid, DateTime(now.year, now.month - i)),
    ]);
    final homework = classId.isEmpty ? const <Homework>[] : await HomeworkService.watchClass(schoolId, classId).first;
    final done = await HomeworkService.watchDone(schoolId, studentUid).first;
    final marks = await MarksService.watchStudentMarks(schoolId, studentUid).first;
    return compute(
      thisMonth: monthDays.first,
      allMonths: monthDays,
      homeworkIds: [for (final h in homework) h.id],
      done: done,
      marks: marks,
    );
  }

  static Progress compute({
    required Map<int, String> thisMonth,
    required List<Map<int, String>> allMonths,
    required List<String> homeworkIds,
    required Map<String, bool> done,
    required List<Mark> marks,
  }) {
    // Attendance over all the months loaded.
    var marked = 0, present = 0;
    for (final m in allMonths) {
      for (final s in m.values) {
        if (!_counted.contains(s)) continue;
        marked++;
        if (s == 'Present') present++;
      }
    }
    final monthMarked = thisMonth.values.where(_counted.contains).length;
    final monthPresent = thisMonth.values.where((s) => s == 'Present').length;

    // Homework.
    final hwDone = homeworkIds.where((id) => done[id] == true).length;

    // Marks.
    num got = 0, max = 0;
    final bySubject = <String, (num, num)>{};
    final byTerm = <String, (num, num)>{};
    for (final m in marks) {
      if (m.absent || m.marks == null || m.maxMarks <= 0) continue;
      got += m.marks!;
      max += m.maxMarks;
      final s = bySubject[m.subject] ?? (0, 0);
      bySubject[m.subject] = (s.$1 + m.marks!, s.$2 + m.maxMarks);
      final t = byTerm[m.term] ?? (0, 0);
      byTerm[m.term] = (t.$1 + m.marks!, t.$2 + m.maxMarks);
    }
    final subjects = {
      for (final e in (bySubject.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) e.key: e.value.$1 * 100 / e.value.$2,
    };
    final termNames = byTerm.keys.toList()
      ..sort((a, b) {
        final ia = MarksService.terms.indexOf(a), ib = MarksService.terms.indexOf(b);
        return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
      });
    final terms = {for (final t in termNames) t: byTerm[t]!.$1 * 100 / byTerm[t]!.$2};

    final attendancePct = marked == 0 ? null : present * 100 / marked;
    final marksPct = max == 0 ? null : got * 100 / max;

    // Badges.
    final badges = <ProgressBadge>[];
    if (monthMarked >= 5 && monthPresent == monthMarked) {
      badges.add(const ProgressBadge('attendance', 'Full attendance this month'));
    } else if (marked >= 10 && attendancePct! >= 90) {
      badges.add(const ProgressBadge('attendance', 'Regular attender (90%+)'));
    }
    if (homeworkIds.length >= 3 && hwDone == homeworkIds.length) {
      badges.add(const ProgressBadge('homework', 'All homework done'));
    } else if (homeworkIds.length >= 3 && hwDone * 100 / homeworkIds.length >= 80) {
      badges.add(const ProgressBadge('homework', 'Homework on track (80%+)'));
    }
    if (marksPct != null && marksPct >= 90) {
      badges.add(const ProgressBadge('marks', 'Star scorer (90%+)'));
    }
    for (final e in subjects.entries) {
      if (e.value >= 91) badges.add(ProgressBadge('subject', 'A1 in ${e.key}'));
    }
    if (terms.length >= 2) {
      final vals = terms.values.toList();
      if (vals.last - vals[vals.length - 2] >= 5) badges.add(const ProgressBadge('improving', 'Improving marks'));
    }

    return Progress(
      attendancePct: attendancePct,
      attendanceDays: marked,
      homeworkDone: hwDone,
      homeworkTotal: homeworkIds.length,
      marksPct: marksPct,
      subjects: subjects,
      terms: terms,
      badges: badges,
    );
  }
}
