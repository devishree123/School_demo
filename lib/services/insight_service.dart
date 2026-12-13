import 'progress_service.dart';

/// One study tip. [kind] picks the icon and colour in the app.
class Insight {
  const Insight(this.kind, this.title, this.text);
  final String kind; // weak | strong | up | down | attendance | homework | exam | focus | start
  final String title;
  final String text;
}

/// An upcoming exam, as the insights need it.
typedef UpcomingExam = ({String title, String subject, DateTime date});

/// Study tips worked out on the device from the student's real marks, attendance, homework,
/// upcoming exams and focus time. Plain rules, no AI service: the same data always gives the same tips.
class InsightService {
  static String _pct(double v) => '${v.round()}%';

  static List<Insight> build({
    required Progress progress,
    required Map<String, int> focusMinutes,
    required List<UpcomingExam> exams,
    required int overdueHomework,
    required int pendingHomework,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final out = <Insight>[];
    final subjects = progress.subjects.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final weakest = subjects.isEmpty ? null : subjects.first;
    final strongest = subjects.length < 2 ? null : subjects.last;
    final focusTotal = focusMinutes.values.fold<int>(0, (a, b) => a + b);

    // 1. The nearest exam in the next two weeks.
    final soon = [
      for (final e in exams)
        if (!e.date.isBefore(day) && e.date.difference(day).inDays <= 14) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (soon.isNotEmpty) {
      final e = soon.first;
      final days = e.date.difference(day).inDays;
      final when = days == 0 ? 'today' : days == 1 ? 'tomorrow' : 'in $days days';
      final score = progress.subjects[e.subject];
      final weakHere = score != null && score < 75;
      out.add(Insight(
        'exam',
        '${e.title} is $when',
        e.subject.isEmpty
            ? 'Make a short revision plan now and do a little every day.'
            : weakHere
                ? 'You have ${_pct(score)} in ${e.subject} so far. Plan ${days <= 3 ? 'a 25-minute focus session every day' : 'three focus sessions a week'} on it until the exam.'
                : 'Revise ${e.subject} a little each day. ${days <= 3 ? 'Go over your notes and past tests.' : 'Start with the chapters you find hardest.'}',
      ));
    }

    // 2. Overdue homework.
    if (overdueHomework > 0) {
      out.add(Insight(
        'homework',
        '$overdueHomework homework${overdueHomework == 1 ? ' is' : 's are'} past the due date',
        'Finish ${overdueHomework == 1 ? 'it' : 'these'} first, then tick ${overdueHomework == 1 ? 'it' : 'them'} as done on the Homework page.',
      ));
    } else if (progress.homeworkPct != null && progress.homeworkPct! < 70) {
      out.add(Insight(
        'homework',
        'Homework done: ${_pct(progress.homeworkPct!)}',
        'Try to finish homework on the day it is set. A fixed homework time each evening helps.',
      ));
    }

    // 3. Weakest subject.
    if (weakest != null && weakest.value < 75) {
      final mins = focusMinutes[weakest.key] ?? 0;
      out.add(Insight(
        'weak',
        'Give more time to ${weakest.key} (${_pct(weakest.value)})',
        mins > 0
            ? 'Good start: $mins focus minutes on ${weakest.key} this week. Keep going, and ask your teacher about anything unclear.'
            : 'Try two 25-minute focus sessions on ${weakest.key} this week, and note down questions to ask your teacher.',
      ));
    }

    // 4. Marks trend between the last two terms.
    if (progress.terms.length >= 2) {
      final names = progress.terms.keys.toList();
      final a = progress.terms[names[names.length - 2]]!, b = progress.terms[names.last]!;
      if (b - a >= 5) {
        out.add(Insight('up', 'Marks going up: ${_pct(a)} to ${_pct(b)}', 'What you changed is working. Keep the same routine.'));
      } else if (a - b >= 5) {
        out.add(Insight('down', 'Marks went down: ${_pct(a)} to ${_pct(b)}',
            'Look at the tests where you lost marks and revise those chapters again.'));
      }
    }

    // 5. Attendance.
    final att = progress.attendancePct;
    if (att != null && progress.attendanceDays >= 5) {
      if (att < 75) {
        out.add(Insight('attendance', 'Attendance is ${_pct(att)}',
            'This is below 75%. Missing class makes it harder to keep up. Ask a friend for notes from the days you missed.'));
      } else if (att < 90) {
        out.add(Insight('attendance', 'Attendance is ${_pct(att)}', 'Every day counts. Aim for 90% or more this month.'));
      } else if (att >= 95) {
        out.add(Insight('attendance', 'Great attendance: ${_pct(att)}', 'Being in class every day really helps. Keep it up!'));
      }
    }

    // 6. Strongest subject.
    if (strongest != null && strongest.value >= 80) {
      out.add(Insight('strong', 'You are strong in ${strongest.key} (${_pct(strongest.value)})',
          'Explaining it to a classmate is a great way to remember it even better.'));
    }

    // 7. Focus time this week.
    if (focusTotal == 0) {
      out.add(const Insight('focus', 'No focus sessions this week',
          'Open Focus & badges and start a 25-minute session. Short, regular study beats long late nights.'));
    } else if (focusTotal >= 60) {
      out.add(Insight('focus', '$focusTotal focus minutes this week', 'Well done. Take short breaks between sessions.'));
    }

    if (progress.marksPct == null && att == null && pendingHomework == 0 && soon.isEmpty) {
      out.insert(0, const Insight('start', 'Your tips will appear here',
          'Once your teachers mark attendance, post homework and publish marks, you will get tips made from your own results.'));
    }
    return out;
  }
}
