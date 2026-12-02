// Sample data for the first build. Replace with the real backend (Firebase or NestJS API) before launch.

class SchoolRecord {
  SchoolRecord({
    required this.name,
    required this.city,
    required this.plan,
    required this.students,
    this.active = true,
  });

  String name;
  String city;
  String plan;
  int students;
  bool active;
}

class ReviewItem {
  ReviewItem({
    required this.target,
    required this.targetType,
    required this.rating,
    required this.comment,
    this.approved = false,
  });

  final String target;
  final String targetType; // Teacher, Staff, School admin
  final int rating;
  final String comment;
  bool approved;
}

class LeaveRequest {
  LeaveRequest({required this.name, required this.days, required this.reason, this.status = 'Pending'});

  final String name;
  final int days;
  final String reason;
  String status;
}

// ----- Global in-memory state for the demo -----
final List<SchoolRecord> schools = [
  SchoolRecord(name: 'Demo School', city: 'Chennai', plan: 'Growth', students: 1200),
];

final List<ReviewItem> reviews = [
  ReviewItem(target: 'Mr. Ravi (Maths)', targetType: 'Teacher', rating: 4, comment: 'Explains steps clearly. Always available after class.', approved: true),
  ReviewItem(target: 'Mr. Ravi (Maths)', targetType: 'Teacher', rating: 5, comment: 'Worked examples on the board make the hard chapters easy.', approved: true),
  ReviewItem(target: 'Mr. Ravi (Maths)', targetType: 'Teacher', rating: 3, comment: 'Would like more practice questions before the tests.'),
  ReviewItem(target: 'Front office', targetType: 'Staff', rating: 3, comment: 'Forms take long, but the staff are polite.'),
];

final List<LeaveRequest> leaveRequests = [
  LeaveRequest(name: 'Ms. Anita (English)', days: 2, reason: 'Family function'),
  LeaveRequest(name: 'Mr. Kumar (Science)', days: 1, reason: 'Medical appointment'),
];

// ----- Parent view: one linked child (sample) -----
const childName = 'Sample Student';
const childClass = 'Class 8 B';

const attendanceLast10 = [
  'Present', 'Present', 'Present', 'Absent', 'Present',
  'Present', 'Late', 'Present', 'Present', 'Present',
];

final List<Map<String, Object>> homework = [
  {'subject': 'Maths', 'task': 'Chapter 4: exercises 4.1 to 4.3', 'due': 'Tomorrow', 'done': false},
  {'subject': 'Science', 'task': 'Draw and label a plant cell', 'due': 'Friday', 'done': true},
  {'subject': 'English', 'task': 'Write a 150-word story', 'due': 'Monday', 'done': false},
];

const reportCard = [
  ['Maths', '84', 'A'],
  ['Science', '78', 'B+'],
  ['English', '88', 'A'],
  ['Social Studies', '74', 'B'],
  ['Computer', '92', 'A+'],
];

const teachers = [
  ['Mr. Ravi', 'Maths'],
  ['Ms. Anita', 'English'],
  ['Mr. Kumar', 'Science'],
  ['Ms. Priya', 'Social Studies'],
];

const events = [
  ['Annual sports day', '12 Dec 2026'],
  ['Parent-teacher meeting', '18 Dec 2026'],
  ['Science fair', '22 Dec 2026'],
];

const examPlanner = [
  ['Unit test 1: Maths', '5 Dec 2026', '09:30'],
  ['Unit test 1: Science', '7 Dec 2026', '09:30'],
  ['Half-yearly: all subjects', '15 Dec 2026', '09:00'],
];

final List<Map<String, Object>> fees = [
  {'item': 'Term 2 tuition fee', 'amount': 12500, 'paid': false},
  {'item': 'Transport (Nov)', 'amount': 1800, 'paid': true},
];

const notifications = [
  'Attendance marked: present today',
  'Homework posted: Maths, due tomorrow',
  'Parent-teacher meeting on 18 Dec',
];

// ----- Student view -----
const courses = [
  ['Maths 8', 'Google Classroom', 'Chapter 4 video and quiz'],
  ['Science 8', 'Google Classroom', 'Plant cell worksheet'],
  ['English 8', 'LMS', 'Reading: short story unit'],
];

const aiInsights = [
  'Maths: strong on fractions, practise word problems twice this week.',
  'Science: good diagrams. Revise the plant cell terms before Friday.',
  'English: writing is improving. Try one paragraph a day.',
];

const attitudeQuestions = [
  ['When a task is hard, what do you do first?', 'Ask for help', 'Try again on my own', 'Give up', 'Try again on my own'],
  ['How do you handle feedback from a teacher?', 'Accept and act on it', 'Ignore it', 'Argue', 'Accept and act on it'],
  ['How do you treat classmates who are struggling?', 'Help them', 'Ignore them', 'Tease them', 'Help them'],
];

const logicQuestions = [
  ['2, 4, 8, 16, ?', '24', '32', '30', '32'],
  ['If all roses are flowers and some flowers fade, can a rose fade?', 'Yes, possibly', 'No, never', 'Always', 'Yes, possibly'],
  ['Which does not belong: square, circle, triangle, banana?', 'Square', 'Circle', 'Banana', 'Banana'],
];

const cambridgePrograms = [
  ['IELTS', 'English test for study and work abroad. Listening, reading, writing, speaking.'],
  ['Cambridge English: First (B2)', 'Upper-intermediate English exam recognised by many schools and employers.'],
  ['Cambridge English: Key (A2)', 'Starter English exam for younger students building basic skills.'],
];
