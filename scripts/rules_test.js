// Firestore rules tests, run on Google's hosted Rules test service (no emulator or Java needed).
//
//   node scripts/rules_test.js            tests firestore.rules in this folder
//   node scripts/rules_test.js --live     also checks the deployed rules are the same as firestore.rules
//
// Uses your gcloud login (gcloud auth print-access-token). Each case says who asks, what they do, and
// whether the rules must allow or deny it. A small made-up school is used as the database: every get(),
// exists() and getAfter() the rules make is answered from it.

const { execSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const PROJECT = 'my-school-platform-86c34';
const RULES = fs.readFileSync(process.env.RULES_FILE || path.join(__dirname, '..', 'firestore.rules'), 'utf8');
const ROOT = '/databases/(default)/documents';
const NOW = '2026-12-13T10:00:00Z';
const S = 'sch1';
const C8 = 'class-8-B';
const C9 = 'class-9-A';

// ---------------------------------------------------------------- made-up school
const db = {
  'users/owner': { role: 'superadmin' },
  'users/admin1': { role: 'schoolAdmin', schoolId: S },
  'users/admin2': { role: 'schoolAdmin', schoolId: 'sch2' },
  'users/t1': { role: 'teacher', schoolId: S, classes: [C8], classTeacherOf: C8, name: 'T1' },
  'users/t3': { role: 'teacher', schoolId: S, classes: [], classTeacherOf: C8, classTeacherOfAll: [C8, C9] },
  'users/t2': { role: 'teacher', schoolId: S, classes: [C9], classTeacherOf: C9 },
  'users/p1': { role: 'parent', schoolId: S, childUids: ['s1'], classIds: [C8] },
  'users/p2': { role: 'parent', schoolId: S, childUids: ['s2'], classIds: [C9] },
  'users/s1': { role: 'student', schoolId: S, classId: C8, parentUid: 'p1', name: 'Asha' },
  'users/x1': { role: 'student', schoolId: 'sch2', classId: C8, name: 'Outsider' },
  'users/s2': { role: 'student', schoolId: S, classId: C9, parentUid: 'p2', name: 'Ravi' },
  [`schools/${S}`]: { name: 'ABC', code: 'ABC639', plan: 'Growth', active: true },
  [`schools/${S}/staff/o1`]: { name: 'Front office', job: 'Office', phone: '' },
  [`schools/${S}/staffAttendance/2026-12-13`]: { date: '2026-12-13', present: { t1: true, o1: false }, markedBy: 'admin1' },
  [`schools/${S}/staffLeave/sl1`]: { staffUid: 't1', staffName: 'T1', from: '2026-12-20', to: '2026-12-21', days: 2, reason: 'Wedding', status: 'pending' },
  [`schools/${S}/staffLeave/sl2`]: { staffUid: 't1', staffName: 'T1', from: '2026-12-01', to: '2026-12-01', days: 1, reason: 'Fever', status: 'approved', decidedBy: 'admin1' },
  [`schools/${S}/salaries/t1`]: { name: 'T1', monthly: 40000, updatedBy: 'admin1' },
  [`schools/${S}/salaryPayments/2026-11_t1`]: { staffId: 't1', name: 'T1', month: '2026-11', amount: 40000, recordedBy: 'admin1' },
  [`schools/${S}/members/t1`]: { role: 'teacher', name: 'T1' },
  'parents/p1': { schoolId: S, email: 'p1@example.com', childUids: ['s1'] },
  [`schools/${S}/classes/${C8}`]: { classTeacherUid: 't1', studentUids: ['s1'] },
  [`schools/${S}/classes/${C9}`]: { classTeacherUid: 't2', studentUids: ['s2'] },
  [`schools/${S}/members/s1`]: { role: 'student', name: 'Asha' },
  [`schools/${S}/timetables/${C8}`]: { days: {} },
  [`schools/${S}/timetables/${C9}`]: { days: {} },
  [`schools/${S}/homework/hw1`]: { classId: C8, subject: 'Maths', task: 'Ex 1', dueDate: '', dueText: '', teacherUid: 't1', teacherName: 'T1' },
  [`schools/${S}/assessments/a1`]: { classId: C8, subject: 'Maths', name: 'UT1', term: 'Term 1', maxMarks: 100, published: true, teacherUid: 't1' },
  [`schools/${S}/assessments/a2`]: { classId: C8, subject: 'Maths', name: 'UT2', term: 'Term 1', maxMarks: 100, published: false, teacherUid: 't1' },
  [`schools/${S}/marks/a1_s1`]: { assessmentId: 'a1', studentUid: 's1', classId: C8, published: true, teacherUid: 't1', marks: 80, maxMarks: 100 },
  [`schools/${S}/marks/a2_s1`]: { assessmentId: 'a2', studentUid: 's1', classId: C8, published: false, teacherUid: 't1', marks: 70, maxMarks: 100 },
  [`schools/${S}/attendance/${C8}_2026-12-07`]: { classId: C8, date: '2026-12-07', present: { s1: true } },
  [`schools/${S}/homeworkStatus/hw1_s1`]: { homeworkId: 'hw1', studentUid: 's1', classId: C8, done: true, by: 's1', updatedAt: NOW },
  [`schools/${S}/studentAttendance/s1_2026-12`]: { studentUid: 's1', classId: C8, month: '2026-12', days: { 7: 'Present' } },
  [`schools/${S}/leaveRequests/l1`]: { studentUid: 's1', classId: C8, parentUid: 'p1', status: 'pending', from: '2026-12-20', to: '2026-12-21', days: 2, reason: 'Trip' },
  [`schools/${S}/leaveRequests/l3`]: { studentUid: 's1', classId: C8, parentUid: 'p1', status: 'approved', from: '2026-12-10', to: '2026-12-10', days: 1, reason: 'Fever', decidedBy: 't1' },
  [`schools/${S}/meetingSlots/ms1`]: { teacherUid: 't1', teacherName: 'T1', date: '2026-12-20', time: '10:00', minutes: 15, place: 'Room 1', booked: false, bookingId: '', createdAt: NOW },
  [`schools/${S}/meetingSlots/ms2`]: { teacherUid: 't1', teacherName: 'T1', date: '2026-12-20', time: '10:15', minutes: 15, place: 'Room 1', booked: true, bookingId: 'mt1', createdAt: NOW },
  [`schools/${S}/meetings/mt1`]: { slotId: 'ms2', teacherUid: 't1', teacherName: 'T1', studentUid: 's1', studentName: 'Asha', classId: C8, parentUid: 'p1', parentName: 'P1', date: '2026-12-20', time: '10:15', minutes: 15, place: 'Room 1', topic: 'Maths', status: 'pending', teacherNote: '', createdAt: NOW, updatedAt: NOW },
  [`schools/${S}/events/e1`]: { kind: 'exam', title: 'UT', date: '2026-12-20', time: '', subject: 'Science', description: '', audience: C9, createdBy: 't2', createdByName: 'T2' },
  [`schools/${S}/events/e2`]: { kind: 'event', title: 'Sports day', date: '2026-12-22', time: '', subject: '', description: '', audience: 'school', createdBy: 'admin1', createdByName: 'A' },
  [`schools/${S}/fees/f1`]: { title: 'Term 2', amount: 5000, dueDate: '2026-12-31', term: '', audience: 'school' },
  [`schools/${S}/fees/f2`]: { title: 'Lab', amount: 800, dueDate: '2026-12-31', term: '', audience: C9 },
  [`schools/${S}/feePayments/f1_s1`]: { feeId: 'f1', studentUid: 's1', classId: C8, amount: 5000, method: 'cash' },
  [`schools/${S}/feePayments/f2_s2`]: { feeId: 'f2', studentUid: 's2', classId: C9, amount: 800, method: 'online' },
  [`schools/${S}/feeOrders/o1`]: { feeId: 'f1', studentUid: 's1', parentUid: 'p1', amount: 5000 },
  [`schools/${S}/buses/b1`]: { number: 'Bus 1', attendantUid: 't1', studentUids: ['s1'] },
  [`schools/${S}/busLocations/b1`]: { lat: 13, lng: 80, active: true },
  'users/d1': { role: 'driver', schoolId: S, name: 'Driver 1' },
  'users/d2': { role: 'driver', schoolId: S, name: 'Driver 2' },
  [`schools/${S}/buses/b3`]: { number: 'Bus 3', attendantUid: 'd1', studentUids: ['s2'] },
  [`schools/${S}/busLocations/b3`]: { lat: 13, lng: 80, active: false },
  [`schools/${S}/threads/s1_t1`]: { studentUid: 's1', classId: C8, teacherUid: 't1', studentName: 'Asha', teacherName: 'T1' },
  [`schools/${S}/threads/s1_t1/messages/m0`]: { from: 't1', fromName: 'T1', fromRole: 'teacher', text: 'Hello', at: NOW },
  [`schools/${S}/notifications/n1`]: { toUid: 'p1', toClassId: '' },
  [`schools/${S}/focusSessions/fs1`]: { studentUid: 's1', subject: 'Maths', minutes: 25, at: NOW },
  [`schools/${S}/focusSessions/fs3`]: { studentUid: 's1', classId: C8, subject: 'Maths', minutes: 25, at: NOW },
  [`schools/${S}/notifications/n5`]: { toUid: 's1', toClassId: '' },
  [`schools/${S}/notifications/n4`]: { toUid: 't1', toClassId: '' },
  [`schools/${S}/notifications/n2`]: { toUid: '', toClassId: C8 },
  [`schools/${S}/notifications/n3`]: { toUid: '', toClassId: 'students-' + C8 },
  [`schools/${S}/studentReviews/r1`]: { studentUid: 's2', classId: C9, teacherUid: 't2', rating: 4, text: 'ok' },
  [`schools/${S}/activity/a1`]: { uid: 't1', action: 'x' },
  [`schools/${S}/quizzes/q1`]: { classId: C8, subject: 'Maths', title: 'Q1', questions: [{ q: '1+1', options: ['1', '2'] }], resultsOpen: true, teacherUid: 't1', teacherName: 'T1' },
  [`schools/${S}/quizzes/q2`]: { classId: C8, subject: 'Maths', title: 'Q2', questions: [{ q: '2+2', options: ['4', '5'] }], resultsOpen: false, teacherUid: 't1', teacherName: 'T1' },
  [`schools/${S}/quizzes/q3`]: { classId: C8, subject: 'Maths', title: 'Q3', questions: [{ q: '3+3', options: ['6', '7'] }, { q: '1+0', options: ['1', '0'] }], resultsOpen: true, teacherUid: 't1', teacherName: 'T1' },
  [`schools/${S}/quizKeys/q1`]: { classId: C8, teacherUid: 't1', answers: [1] },
  [`schools/${S}/quizKeys/q2`]: { classId: C8, teacherUid: 't1', answers: [0] },
  [`schools/${S}/quizKeys/q3`]: { classId: C8, teacherUid: 't1', answers: [0, 0] },
  [`schools/${S}/quizSubmissions/q1_s1`]: { quizId: 'q1', classId: C8, studentUid: 's1', studentName: 'Asha', answers: [1] },
  [`schools/${S}/teacherReviews/s1_t1`]: { teacherUid: 't1', teacherName: 'T1', subject: 'Maths', classId: C8, studentUid: 's1', studentName: 'Asha', rating: 4, text: 'Good', status: 'pending' },
  [`schools/${S}/teacherFeedback/s1_t1`]: { reviewId: 's1_t1', teacherUid: 't1', subject: 'Maths', rating: 4, text: 'Good' },
  [`schools/${S}/quizSubmissions/q2_s1`]: { quizId: 'q2', classId: C8, studentUid: 's1', studentName: 'Asha', answers: [0] },
};

// ---------------------------------------------------------------- helpers
const full = (p) => `${ROOT}/${p}`;

function mocks(after) {
  const m = [];
  const all = { ...db, ...(after || {}) };
  for (const [p, data] of Object.entries(db)) {
    m.push({ function: 'get', args: [{ exactValue: full(p) }], result: { value: { data } } });
    m.push({ function: 'exists', args: [{ exactValue: full(p) }], result: { value: true } });
  }
  for (const [p, data] of Object.entries(all)) {
    m.push({ function: 'getAfter', args: [{ exactValue: full(p) }], result: { value: { data } } });
    m.push({ function: 'existsAfter', args: [{ exactValue: full(p) }], result: { value: true } });
  }
  m.push({ function: 'existsAfter', args: [{ anyValue: {} }], result: { value: false } });
  // Anything else does not exist.
  m.push({ function: 'exists', args: [{ anyValue: {} }], result: { value: false } });
  return m;
}

const cases = [];
/** who: uid or null; op: get|create|update|delete; p: path; data: new data (writes); expect: ALLOW|DENY */
function t(name, who, op, p, expect, data, alsoWritten) {
  const existing = db[p];
  const after = data ? { [p]: data, ...(alsoWritten || {}) } : undefined;
  const request = {
    auth: who ? { uid: who } : null,
    path: full(p),
    method: op,
    time: NOW,
  };
  if (data) request.resource = { data };
  const tc = { expectation: expect, request, functionMocks: mocks(after) };
  if (existing) tc.resource = { data: existing };
  cases.push({ name, tc });
}
const merged = (p, changes) => ({ ...db[p], ...changes });

// ---------------------------------------------------------------- cases
// Profiles and login security
t('parent reads own child', 'p1', 'get', 'users/s1', 'ALLOW');
t('parent cannot read another child', 'p1', 'get', 'users/s2', 'DENY');
t('teacher reads student of own class', 't1', 'get', 'users/s1', 'ALLOW');
t('teacher cannot read student of other class', 't2', 'get', 'users/s1', 'DENY');
t('parent cannot make self admin', 'p1', 'update', 'users/p1', 'DENY', merged('users/p1', { role: 'schoolAdmin' }));
t('admin cannot make a student an admin', 'admin1', 'update', 'users/s1', 'DENY', merged('users/s1', { role: 'schoolAdmin' }));
t('admin can set student bus', 'admin1', 'update', 'users/s1', 'ALLOW', merged('users/s1', { busId: 'b1' }));
t('admin of other school cannot edit student', 'admin2', 'update', 'users/s1', 'DENY', merged('users/s1', { busId: 'b1' }));
t('no password may be stored', 'admin1', 'create', 'users/new1', 'DENY', { role: 'parent', schoolId: S, password: 'x' });
t('signed-out cannot read profiles', null, 'get', 'users/s1', 'DENY');
t('parent cannot read school members', 'p1', 'get', `schools/${S}/members/s1`, 'DENY');
t('admin reads school members', 'admin1', 'get', `schools/${S}/members/s1`, 'ALLOW');

// Classes
t('parent reads own child class', 'p1', 'get', `schools/${S}/classes/${C8}`, 'ALLOW');
t('parent cannot read other class', 'p1', 'get', `schools/${S}/classes/${C9}`, 'DENY');
t('teacher cannot change classes', 't1', 'update', `schools/${S}/classes/${C8}`, 'DENY', merged(`schools/${S}/classes/${C8}`, { classTeacherUid: 't2' }));

// Attendance
t('in-charge saves class attendance', 't1', 'create', `schools/${S}/attendance/${C8}_2026-12-13`, 'ALLOW', { classId: C8, date: '2026-12-13', present: { s1: true } });
t('other teacher cannot save attendance', 't2', 'create', `schools/${S}/attendance/${C8}_2026-12-13`, 'DENY', { classId: C8, date: '2026-12-13', present: { s1: true } });
t('parent reads own child month', 'p1', 'get', `schools/${S}/studentAttendance/s1_2026-12`, 'ALLOW');
t('parent cannot read other child month', 'p2', 'get', `schools/${S}/studentAttendance/s1_2026-12`, 'DENY');

// Homework
const hw = { classId: C8, subject: 'Maths', task: 'Ex 2', dueDate: '', dueText: '', teacherUid: 't1', teacherName: 'T1', createdAt: NOW, updatedAt: NOW };
t('teacher posts homework to own class', 't1', 'create', `schools/${S}/homework/hw2`, 'ALLOW', hw);
t('teacher cannot post to other class', 't2', 'create', `schools/${S}/homework/hw2`, 'DENY', { ...hw, teacherUid: 't2' });
t('homework with unknown field refused', 't1', 'create', `schools/${S}/homework/hw2`, 'DENY', { ...hw, hacked: true });
t('parent of class reads homework', 'p1', 'get', `schools/${S}/homework/hw1`, 'ALLOW');
t('parent of other class cannot read homework', 'p2', 'get', `schools/${S}/homework/hw1`, 'DENY');
t('other school admin cannot read homework', 'admin2', 'get', `schools/${S}/homework/hw1`, 'DENY');
const st = { homeworkId: 'hw1', studentUid: 's1', classId: C8, done: true, by: 'p1', updatedAt: NOW };
t('parent ticks own child homework', 'p1', 'create', `schools/${S}/homeworkStatus/hw1_s1`, 'ALLOW', st);
t('parent cannot tick another child', 'p2', 'create', `schools/${S}/homeworkStatus/hw1_s1`, 'DENY', { ...st, by: 'p2' });

// Marks
t('parent reads published mark', 'p1', 'get', `schools/${S}/marks/a1_s1`, 'ALLOW');
t('parent cannot read unpublished mark', 'p1', 'get', `schools/${S}/marks/a2_s1`, 'DENY');
t('parent cannot read another child mark', 'p2', 'get', `schools/${S}/marks/a1_s1`, 'DENY');
const mk = { assessmentId: 'a1', studentUid: 's1', classId: C8, subject: 'Maths', name: 'UT1', term: 'Term 1', marks: 90, maxMarks: 100, absent: false, remark: '', published: true, teacherUid: 't1', updatedAt: NOW };
t('test teacher enters a mark', 't1', 'update', `schools/${S}/marks/a1_s1`, 'ALLOW', mk);
t('mark above the maximum refused', 't1', 'update', `schools/${S}/marks/a1_s1`, 'DENY', { ...mk, marks: 150 });
t('other teacher cannot enter marks', 't2', 'update', `schools/${S}/marks/a1_s1`, 'DENY', mk);

// Leave
const lv = { studentUid: 's1', studentName: 'Asha', classId: C8, parentUid: 'p1', parentName: 'P1', from: '2026-12-20', to: '2026-12-21', days: 2, reason: 'Trip', status: 'pending', createdAt: NOW, updatedAt: NOW };
t('parent asks leave for own child', 'p1', 'create', `schools/${S}/leaveRequests/l2`, 'ALLOW', lv);
t('parent cannot ask leave for another child', 'p2', 'create', `schools/${S}/leaveRequests/l2`, 'DENY', { ...lv, parentUid: 'p2' });
const decide = merged(`schools/${S}/leaveRequests/l1`, { status: 'approved', decidedBy: 't1', decidedByName: 'T1', decidedAt: NOW, updatedAt: NOW });
t('in-charge approves leave', 't1', 'update', `schools/${S}/leaveRequests/l1`, 'ALLOW', decide);
t('other teacher cannot approve leave', 't2', 'update', `schools/${S}/leaveRequests/l1`, 'DENY', { ...decide, decidedBy: 't2' });
t('parent cannot approve own leave', 'p1', 'update', `schools/${S}/leaveRequests/l1`, 'DENY', { ...decide, decidedBy: 'p1' });

// Events
const ev = { kind: 'exam', title: 'UT 2', date: '2026-12-28', time: '09:30', subject: 'Maths', description: '', audience: C8, createdBy: 't1', createdByName: 'T1', createdAt: NOW, updatedAt: NOW };
t('teacher adds exam for own class', 't1', 'create', `schools/${S}/events/e3`, 'ALLOW', ev);
t('teacher cannot add whole-school event', 't1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, audience: 'school' });
t('teacher cannot add event for other class', 't1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, audience: C9 });
t('admin adds whole-school event', 'admin1', 'create', `schools/${S}/events/e3`, 'ALLOW', { ...ev, audience: 'school', createdBy: 'admin1' });
t('parent sees whole-school event', 'p1', 'get', `schools/${S}/events/e2`, 'ALLOW');
t('parent cannot see other class exam', 'p1', 'get', `schools/${S}/events/e1`, 'DENY');

// Fees and payments
const fee = { title: 'Bus fee', amount: 1200, dueDate: '2027-01-10', term: '', audience: 'school', createdBy: 'admin1', createdAt: NOW, updatedAt: NOW };
t('admin adds fee', 'admin1', 'create', `schools/${S}/fees/f3`, 'ALLOW', fee);
t('parent cannot add fee', 'p1', 'create', `schools/${S}/fees/f3`, 'DENY', fee);
t('parent sees whole-school fee', 'p1', 'get', `schools/${S}/fees/f1`, 'ALLOW');
t('parent cannot see other class fee', 'p1', 'get', `schools/${S}/fees/f2`, 'DENY');
const pay = { feeId: 'f2', studentUid: 's2', classId: C9, amount: 800, method: 'cash', receiptNo: 'R-1', reference: '', paidAt: NOW, recordedBy: 'admin1', recordedByName: 'A' };
t('admin records cash payment', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'ALLOW', { ...pay, studentUid: 's9' });
t('parent cannot mark fee paid', 'p2', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', recordedBy: 'p2' });
t('app cannot write online payment', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', method: 'online' });
t('payment amount must match fee', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', amount: 1 });
t('payments cannot be edited', 'admin1', 'update', `schools/${S}/feePayments/f1_s1`, 'DENY', merged(`schools/${S}/feePayments/f1_s1`, { amount: 1 }));
t('online payment cannot be deleted', 'admin1', 'delete', `schools/${S}/feePayments/f2_s2`, 'DENY');
t('parent reads own child payment', 'p1', 'get', `schools/${S}/feePayments/f1_s1`, 'ALLOW');
t('parent cannot read another child payment', 'p2', 'get', `schools/${S}/feePayments/f1_s1`, 'DENY');
t('parent cannot read payment orders', 'p1', 'get', `schools/${S}/feeOrders/o1`, 'DENY');
t('parent cannot create payment orders', 'p1', 'create', `schools/${S}/feeOrders/o2`, 'DENY', { feeId: 'f1', amount: 1 });

// Buses
t('parent of rider sees bus', 'p1', 'get', `schools/${S}/buses/b1`, 'ALLOW');
t('other parent cannot see bus', 'p2', 'get', `schools/${S}/buses/b1`, 'DENY');
t('parent of rider sees bus location', 'p1', 'get', `schools/${S}/busLocations/b1`, 'ALLOW');
t('other parent cannot see bus location', 'p2', 'get', `schools/${S}/busLocations/b1`, 'DENY');
const loc = { lat: 13.05, lng: 80.2, speedKmh: 20, active: true, by: 't1', updatedAt: NOW };
t('attendant shares bus location', 't1', 'update', `schools/${S}/busLocations/b1`, 'ALLOW', loc);
t('other teacher cannot move the bus', 't2', 'update', `schools/${S}/busLocations/b1`, 'DENY', { ...loc, by: 't2' });
t('parent cannot move the bus', 'p1', 'update', `schools/${S}/busLocations/b1`, 'DENY', { ...loc, by: 'p1' });

// Messages
t('parent reads own conversation', 'p1', 'get', `schools/${S}/threads/s1_t1`, 'ALLOW');
t('other parent cannot read conversation', 'p2', 'get', `schools/${S}/threads/s1_t1`, 'DENY');
t('other teacher cannot read conversation', 't2', 'get', `schools/${S}/threads/s1_t1`, 'DENY');
const msg = { from: 'p1', fromName: 'P1', fromRole: 'parent', text: 'Hello', at: NOW };
t('parent sends message', 'p1', 'create', `schools/${S}/threads/s1_t1/messages/m1`, 'ALLOW', msg);
t('outsider cannot send message', 'p2', 'create', `schools/${S}/threads/s1_t1/messages/m1`, 'DENY', { ...msg, from: 'p2' });
t('cannot send as someone else', 'p1', 'create', `schools/${S}/threads/s1_t1/messages/m1`, 'DENY', { ...msg, from: 't1', fromRole: 'teacher' });

// Alerts
t('parent reads own alert', 'p1', 'get', `schools/${S}/notifications/n1`, 'ALLOW');
t('others cannot read the alert', 'p2', 'get', `schools/${S}/notifications/n1`, 'DENY');
t('parent reads class alert', 'p1', 'get', `schools/${S}/notifications/n2`, 'ALLOW');
t('other class parent cannot read class alert', 'p2', 'get', `schools/${S}/notifications/n2`, 'DENY');
const stuAlert = { toUid: '', toClassId: 'students-' + C8, type: 'test', title: 'New test', body: '', section: 'Tests', fromUid: 't1', fromName: 'T1', createdAt: NOW };
t('student reads own class student alert', 's1', 'get', `schools/${S}/notifications/n3`, 'ALLOW');
t('student of other class cannot read it', 's2', 'get', `schools/${S}/notifications/n3`, 'DENY');
t('parent cannot read student alert', 'p1', 'get', `schools/${S}/notifications/n3`, 'DENY');
t('student cannot read parent class alert', 's1', 'get', `schools/${S}/notifications/n2`, 'DENY');
t('teacher alerts students of own class', 't1', 'create', `schools/${S}/notifications/n9`, 'ALLOW', stuAlert);
t('teacher cannot alert students of other class', 't2', 'create', `schools/${S}/notifications/n9`, 'DENY', { ...stuAlert, fromUid: 't2' });
t('student cannot alert the class', 's1', 'create', `schools/${S}/notifications/n9`, 'DENY', { ...stuAlert, fromUid: 's1' });

// Students (signed in as themselves)
t('student reads own profile', 's1', 'get', 'users/s1', 'ALLOW');
t('student cannot read another student', 's1', 'get', 'users/s2', 'DENY');
t('student cannot change own class', 's1', 'update', 'users/s1', 'DENY', merged('users/s1', { classId: C9 }));
t('student cannot read another member record', 's1', 'get', `schools/${S}/members/s2`, 'DENY');
t('student reads own school', 's1', 'get', `schools/${S}`, 'ALLOW');
t('student reads own class', 's1', 'get', `schools/${S}/classes/${C8}`, 'ALLOW');
t('student cannot read other class', 's1', 'get', `schools/${S}/classes/${C9}`, 'DENY');
t('student reads own timetable', 's1', 'get', `schools/${S}/timetables/${C8}`, 'ALLOW');
t('student cannot read other timetable', 's1', 'get', `schools/${S}/timetables/${C9}`, 'DENY');
t('student reads own class homework', 's1', 'get', `schools/${S}/homework/hw1`, 'ALLOW');
t('student of other class cannot read homework', 's2', 'get', `schools/${S}/homework/hw1`, 'DENY');
t('student cannot post homework', 's1', 'create', `schools/${S}/homework/hw2`, 'DENY', { ...hw, teacherUid: 's1' });
t('student ticks own homework', 's1', 'create', `schools/${S}/homeworkStatus/hw1_s1`, 'ALLOW', { ...st, by: 's1' });
t('student reads own published mark', 's1', 'get', `schools/${S}/marks/a1_s1`, 'ALLOW');
t('student cannot read unpublished mark', 's1', 'get', `schools/${S}/marks/a2_s1`, 'DENY');
t('student cannot change own mark', 's1', 'update', `schools/${S}/marks/a1_s1`, 'DENY', { ...mk, marks: 100 });
t('student reads own attendance month', 's1', 'get', `schools/${S}/studentAttendance/s1_2026-12`, 'ALLOW');
t('student cannot read another attendance month', 's2', 'get', `schools/${S}/studentAttendance/s1_2026-12`, 'DENY');
t('student cannot mark attendance', 's1', 'create', `schools/${S}/attendance/${C8}_2026-12-13`, 'DENY', { classId: C8, date: '2026-12-13', present: { s1: true } });
t('student sees whole-school event', 's1', 'get', `schools/${S}/events/e2`, 'ALLOW');
t('student cannot see other class exam', 's1', 'get', `schools/${S}/events/e1`, 'DENY');
t('student sees own bus', 's1', 'get', `schools/${S}/buses/b1`, 'ALLOW');
const focus = { studentUid: 's1', subject: 'Maths', minutes: 25, at: NOW };
t('student saves own focus session', 's1', 'create', `schools/${S}/focusSessions/fs2`, 'ALLOW', focus);
t('student cannot save focus for another', 's2', 'create', `schools/${S}/focusSessions/fs2`, 'DENY', focus);
t('focus length must be a timer length', 's1', 'create', `schools/${S}/focusSessions/fs2`, 'DENY', { ...focus, minutes: 600 });
t('teacher cannot save focus session', 't1', 'create', `schools/${S}/focusSessions/fs2`, 'DENY', { ...focus, studentUid: 't1' });
t('focus session cannot be edited', 's1', 'update', `schools/${S}/focusSessions/fs1`, 'DENY', { ...focus, minutes: 45 });
t('parent reads child focus', 'p1', 'get', `schools/${S}/focusSessions/fs1`, 'ALLOW');
t('other parent cannot read focus', 'p2', 'get', `schools/${S}/focusSessions/fs1`, 'DENY');

// Online quizzes
const Q = (id) => `schools/${S}/quizzes/${id}`;
const K = (id) => `schools/${S}/quizKeys/${id}`;
const SUB = (id) => `schools/${S}/quizSubmissions/${id}`;
const quiz = { classId: C8, subject: 'Maths', title: 'New', questions: [{ q: 'a', options: ['x', 'y'] }], resultsOpen: true, teacherUid: 't1', teacherName: 'T1', createdAt: NOW };
const qkey = { classId: C8, teacherUid: 't1', answers: [0] };
t('teacher creates quiz with its key', 't1', 'create', Q('q9'), 'ALLOW', quiz, { [K('q9')]: qkey });
t('quiz without a key refused', 't1', 'create', Q('q9'), 'DENY', quiz);
t('teacher cannot create quiz for other class', 't2', 'create', Q('q9'), 'DENY', { ...quiz, teacherUid: 't2' }, { [K('q9')]: { ...qkey, teacherUid: 't2' } });
t('student cannot create quiz', 's1', 'create', Q('q9'), 'DENY', { ...quiz, teacherUid: 's1' }, { [K('q9')]: { ...qkey, teacherUid: 's1' } });
t('teacher writes key matching quiz', 't1', 'create', K('q9'), 'ALLOW', qkey, { [Q('q9')]: quiz });
t('key with wrong answer count refused', 't1', 'create', K('q9'), 'DENY', { ...qkey, answers: [0, 1] }, { [Q('q9')]: quiz });
t('student reads quiz of own class', 's1', 'get', Q('q1'), 'ALLOW');
t('student of other class cannot read quiz', 's2', 'get', Q('q1'), 'DENY');
t('teacher opens results', 't1', 'update', Q('q2'), 'ALLOW', merged(Q('q2'), { resultsOpen: true }));
t('teacher cannot change questions after posting', 't1', 'update', Q('q2'), 'DENY', merged(Q('q2'), { questions: [{ q: 'b', options: ['1', '2'] }] }));
t('other teacher cannot change quiz', 't2', 'update', Q('q2'), 'DENY', merged(Q('q2'), { resultsOpen: true }));
t('student reads key after submitting (results open)', 's1', 'get', K('q1'), 'ALLOW');
t('student cannot read key when results closed', 's1', 'get', K('q2'), 'DENY');
t('student cannot read key before submitting', 's1', 'get', K('q3'), 'DENY');
t('teacher reads key', 't1', 'get', K('q3'), 'ALLOW');
const sub = { quizId: 'q3', classId: C8, studentUid: 's1', studentName: 'Asha', answers: [0, 1], submittedAt: NOW };
t('student submits answers', 's1', 'create', SUB('q3_s1'), 'ALLOW', sub);
t('submission with wrong answer count refused', 's1', 'create', SUB('q3_s1'), 'DENY', { ...sub, answers: [0] });
t('submission with a score field refused', 's1', 'create', SUB('q3_s1'), 'DENY', { ...sub, score: 2 });
t('student cannot submit for another', 's2', 'create', SUB('q3_s1'), 'DENY', sub);
t('student of other class cannot submit', 's2', 'create', SUB('q3_s2'), 'DENY', { ...sub, studentUid: 's2', studentName: 'Ravi' });
t('submission under wrong name refused', 's1', 'create', SUB('q3_s1'), 'DENY', { ...sub, studentName: 'Topper' });
t('submission cannot be changed', 's1', 'update', SUB('q1_s1'), 'DENY', merged(SUB('q1_s1'), { answers: [0] }));
t('student cannot delete submission', 's1', 'delete', SUB('q1_s1'), 'DENY');
t('teacher reads class submission', 't1', 'get', SUB('q1_s1'), 'ALLOW');
t('teacher of other class cannot read submission', 't2', 'get', SUB('q1_s1'), 'DENY');
t('parent reads child submission', 'p1', 'get', SUB('q1_s1'), 'ALLOW');
t('teacher deletes own quiz key', 't1', 'delete', K('q1'), 'ALLOW');

// Students' reviews of teachers
const TR = `schools/${S}/teacherReviews/s1_t1`;
const TF = `schools/${S}/teacherFeedback/s1_t1`;
const rev = { teacherUid: 't1', teacherName: 'T1', subject: 'Maths', classId: C8, studentUid: 's1', studentName: 'Asha', rating: 5, text: 'Great', status: 'pending', createdAt: NOW };
t('student reviews own class teacher', 's1', 'update', TR, 'ALLOW', rev);
t('student cannot review a teacher not of their class', 's1', 'create', `schools/${S}/teacherReviews/s1_t2`, 'DENY', { ...rev, teacherUid: 't2' });
t('student cannot approve own review', 's1', 'update', TR, 'DENY', { ...rev, status: 'approved' });
t('student cannot review as another student', 's2', 'create', TR, 'DENY', rev);
t('review rating must be 1 to 5', 's1', 'update', TR, 'DENY', { ...rev, rating: 9 });
t('teacher cannot read raw student review', 't1', 'get', TR, 'DENY');
t('other student cannot read review', 's2', 'get', TR, 'DENY');
t('admin reads review', 'admin1', 'get', TR, 'ALLOW');
t('admin approves review', 'admin1', 'update', TR, 'ALLOW', merged(TR, { status: 'approved', decidedAt: NOW }));
t('admin cannot change review text', 'admin1', 'update', TR, 'DENY', merged(TR, { text: 'Changed', status: 'approved', decidedAt: NOW }));
t('teacher cannot approve review', 't1', 'update', TR, 'DENY', merged(TR, { status: 'approved', decidedAt: NOW }));
const fb = { reviewId: 's1_t1', teacherUid: 't1', subject: 'Maths', rating: 4, text: 'Good', approvedAt: NOW };
t('admin publishes approved feedback', 'admin1', 'update', TF, 'ALLOW', fb, { [TR]: merged(TR, { status: 'approved' }) });
t('feedback needs an approved review', 'admin1', 'update', TF, 'DENY', fb);
t('feedback must match the review', 'admin1', 'update', TF, 'DENY', { ...fb, rating: 5 }, { [TR]: merged(TR, { status: 'approved' }) });
t('feedback cannot carry the student name', 'admin1', 'update', TF, 'DENY', { ...fb, studentUid: 's1' }, { [TR]: merged(TR, { status: 'approved' }) });
t('teacher reads own feedback', 't1', 'get', TF, 'ALLOW');
t('other teacher cannot read feedback', 't2', 'get', TF, 'DENY');
t('student cannot write feedback', 's1', 'update', TF, 'DENY', fb, { [TR]: merged(TR, { status: 'approved' }) });
t('student reads own conversation', 's1', 'get', `schools/${S}/threads/s1_t1`, 'ALLOW');
t('other student cannot read the conversation', 's2', 'get', `schools/${S}/threads/s1_t1`, 'DENY');
t('student reads own conversation messages', 's1', 'get', `schools/${S}/threads/s1_t1/messages/m0`, 'ALLOW');
t('other student cannot read messages', 's2', 'get', `schools/${S}/threads/s1_t1/messages/m0`, 'DENY');
const smsg = { from: 's1', fromName: 'Asha', fromRole: 'student', text: 'Can you explain Q3?', at: NOW };
t('student sends message to own teacher', 's1', 'create', `schools/${S}/threads/s1_t1/messages/m9`, 'ALLOW', smsg);
t('student cannot pretend to be a parent', 's1', 'create', `schools/${S}/threads/s1_t1/messages/m9`, 'DENY', { ...smsg, fromRole: 'parent' });
t('other student cannot write in the conversation', 's2', 'create', `schools/${S}/threads/s1_t1/messages/m9`, 'DENY', { ...smsg, from: 's2' });
const sth = { studentUid: 's1', studentName: 'Asha', classId: C8, teacherUid: 't1', teacherName: 'T1', lastText: 'Hi', lastAt: NOW, lastBy: 's1', lastRead: { s1: NOW } };
t('conversation id must match student and teacher', 's1', 'create', `schools/${S}/threads/s1_t1x`, 'DENY', sth);
t('student writes in conversation with own class teacher', 's1', 'update', `schools/${S}/threads/s1_t1`, 'ALLOW', sth);
t('student cannot start conversation with other class teacher', 's1', 'create', `schools/${S}/threads/s1_t2`, 'DENY', { ...sth, teacherUid: 't2', teacherName: 'T2' });
t('student cannot start conversation about another student', 's2', 'create', `schools/${S}/threads/s1_t2`, 'DENY', { ...sth, teacherUid: 't2', lastBy: 's2', lastRead: { s2: NOW } });
const pAlert = (to, from) => ({ toUid: to, toClassId: '', type: 'message', title: 'Message', body: '', section: 'Messages', fromUid: from, fromName: 'X', createdAt: NOW });
t('teacher alerts own student', 't1', 'create', `schools/${S}/notifications/n8`, 'ALLOW', pAlert('s1', 't1'));
t('teacher cannot alert student of other class', 't2', 'create', `schools/${S}/notifications/n8`, 'DENY', pAlert('s1', 't2'));
t('student alerts own teacher', 's1', 'create', `schools/${S}/notifications/n8`, 'ALLOW', pAlert('t1', 's1'));
t('student cannot alert teacher of other class', 's1', 'create', `schools/${S}/notifications/n8`, 'DENY', pAlert('t2', 's1'));
t('student cannot alert another student', 's1', 'create', `schools/${S}/notifications/n8`, 'DENY', pAlert('s2', 's1'));

// More student cases: what a student must never do
t('signed-out cannot read a quiz', null, 'get', Q('q1'), 'DENY');
t('student cannot change own role', 's1', 'update', 'users/s1', 'DENY', merged('users/s1', { role: 'teacher' }));
t('student cannot create a login', 's1', 'create', 'users/new1', 'DENY', { role: 'student', schoolId: S });
t('student cannot change the school', 's1', 'update', `schools/${S}`, 'DENY', { name: 'Hacked' });
t('student cannot read parent records', 's1', 'get', 'parents/p1', 'DENY');
t('student cannot read error logs', 's1', 'get', 'errorLogs/x1', 'DENY');
t('student cannot read activity feed', 's1', 'get', `schools/${S}/activity/a1`, 'DENY');
t('student logs own activity', 's1', 'create', `schools/${S}/activity/a9`, 'ALLOW', { uid: 's1', action: 'Opened Homework' });
t('student cannot log activity as someone else', 's1', 'create', `schools/${S}/activity/a9`, 'DENY', { uid: 't1', action: 'x' });
t('student cannot change the timetable', 's1', 'update', `schools/${S}/timetables/${C8}`, 'DENY', { days: { Monday: [] } });
t('student cannot change own class', 's1', 'update', `schools/${S}/classes/${C8}`, 'DENY', merged(`schools/${S}/classes/${C8}`, { studentUids: ['s1', 's2'] }));
t('student cannot tick another student homework', 's2', 'create', `schools/${S}/homeworkStatus/hw1_s1`, 'DENY', { ...st, by: 's2' });
t('student cannot tick homework of other class', 's2', 'create', `schools/${S}/homeworkStatus/hw1_s2`, 'DENY', { ...st, studentUid: 's2', by: 's2' });
t('student cannot change homework', 's1', 'update', `schools/${S}/homework/hw1`, 'DENY', merged(`schools/${S}/homework/hw1`, { task: 'none' }));
t('student cannot read another student mark', 's2', 'get', `schools/${S}/marks/a1_s1`, 'DENY');
t('student cannot publish marks', 's1', 'update', `schools/${S}/assessments/a2`, 'DENY', merged(`schools/${S}/assessments/a2`, { published: true }));
t('student cannot change attendance month', 's1', 'update', `schools/${S}/studentAttendance/s1_2026-12`, 'DENY', merged(`schools/${S}/studentAttendance/s1_2026-12`, { days: { 7: 'Present', 8: 'Present' } }));
t('student cannot add an event', 's1', 'create', `schools/${S}/events/e9`, 'DENY', { kind: 'event', title: 'Holiday', date: '2026-12-20', time: '', subject: '', description: '', audience: C8, createdBy: 's1', createdByName: 'Asha', createdAt: NOW, updatedAt: NOW });
t('student cannot delete an event', 's1', 'delete', `schools/${S}/events/e2`, 'DENY');
t('student cannot record a fee payment', 's1', 'create', `schools/${S}/feePayments/f1_s9`, 'DENY', { feeId: 'f1', studentUid: 's1', classId: C8, amount: 5000, method: 'cash' });
t('student cannot read another fee payment', 's1', 'get', `schools/${S}/feePayments/f2_s2`, 'DENY');
t('student cannot read fee orders', 's1', 'get', `schools/${S}/feeOrders/o1`, 'DENY');
t('student cannot move the bus', 's1', 'update', `schools/${S}/busLocations/b1`, 'DENY', { lat: 1, lng: 1, active: true });
t('student cannot change a bus', 's1', 'update', `schools/${S}/buses/b1`, 'DENY', merged(`schools/${S}/buses/b1`, { studentUids: [] }));
t('student cannot request leave', 's1', 'create', `schools/${S}/leaveRequests/l9`, 'DENY', { ...db[`schools/${S}/leaveRequests/l1`], parentUid: 's1' });
t('student cannot read leave requests', 's2', 'get', `schools/${S}/leaveRequests/l1`, 'DENY');
t('student cannot read another student focus', 's2', 'get', `schools/${S}/focusSessions/fs1`, 'DENY');
t('student cannot read another student quiz answers', 's2', 'get', SUB('q1_s1'), 'DENY');
t('student reads own quiz answers', 's1', 'get', SUB('q1_s1'), 'ALLOW');
t('student cannot change a quiz', 's1', 'update', Q('q2'), 'DENY', merged(Q('q2'), { resultsOpen: true }));
t('student cannot write an answer key', 's1', 'create', K('q9'), 'DENY', { classId: C8, teacherUid: 's1', answers: [0] }, { [Q('q9')]: { ...quiz, teacherUid: 's1' } });
t('student cannot read teacher feedback', 's1', 'get', TF, 'DENY');
t('student deletes own review', 's1', 'delete', TR, 'ALLOW');
t('student cannot read another person alert', 's1', 'get', `schools/${S}/notifications/n1`, 'DENY');
t('student cannot delete class alert', 's1', 'delete', `schools/${S}/notifications/n3`, 'DENY');
t('student cannot read teacher reviews of students', 's1', 'get', `schools/${S}/studentReviews/r1`, 'DENY');
t('student cannot mark another person alerts read', 's1', 'create', `schools/${S}/notificationSeen/s2`, 'DENY', { seenAt: NOW });
t('student marks own alerts read', 's1', 'create', `schools/${S}/notificationSeen/s1`, 'ALLOW', { seenAt: NOW });
t('student of other school cannot read this school', 'x1', 'get', `schools/${S}`, 'DENY');

// Parent point 6: parents read teachers' reviews of their own child, and nothing more
const SR = `schools/${S}/studentReviews/r1`;
const goodReview = { studentUid: 's2', studentName: 'Ravi', classId: C9, teacherUid: 't2', teacherName: 'T2', subject: 'Science',
  category: 'Academics', rating: 5, text: 'Very good' };
t('parent reads teacher review of own child', 'p2', 'get', SR, 'ALLOW');
t('parent cannot read review of another child', 'p1', 'get', SR, 'DENY');
t('parent cannot write a review of own child', 'p2', 'create', `schools/${S}/studentReviews/r9`, 'DENY', { ...goodReview, teacherUid: 'p2' });
t('parent cannot change a review of own child', 'p2', 'update', SR, 'DENY', goodReview);
t('parent cannot delete a review of own child', 'p2', 'delete', SR, 'DENY');
t('teacher of class writes a review', 't2', 'create', `schools/${S}/studentReviews/r9`, 'ALLOW', goodReview);
t('teacher cannot review a child not in their class', 't1', 'create', `schools/${S}/studentReviews/r9`, 'DENY', { ...goodReview, teacherUid: 't1' });
t('student reads review of self', 's2', 'get', SR, 'ALLOW');

// Parents see test scores; teachers see focus time
t('teacher reads focus time of own class', 't1', 'get', `schools/${S}/focusSessions/fs3`, 'ALLOW');
t('teacher of other class cannot read focus time', 't2', 'get', `schools/${S}/focusSessions/fs3`, 'DENY');
t('teacher cannot read focus saved without a class', 't1', 'get', `schools/${S}/focusSessions/fs1`, 'DENY');
t('student saves focus with own class', 's1', 'create', `schools/${S}/focusSessions/fs9`, 'ALLOW', { ...focus, classId: C8 });
t('student cannot save focus under another class', 's1', 'create', `schools/${S}/focusSessions/fs9`, 'DENY', { ...focus, classId: C9 });
t('parent reads quiz of child class', 'p1', 'get', Q('q1'), 'ALLOW');
t('parent of other class cannot read quiz', 'p2', 'get', Q('q1'), 'DENY');
t('parent reads key after child sent it (results open)', 'p1', 'get', K('q1'), 'ALLOW');
t('parent cannot read key when results closed', 'p1', 'get', K('q2'), 'DENY');
t('parent cannot read key before child sends it', 'p1', 'get', K('q3'), 'DENY');
t('parent of other class cannot read key', 'p2', 'get', K('q1'), 'DENY');

// Parent point 8: fees and the bus are read-only for parents
t('parent cannot change a fee', 'p1', 'update', `schools/${S}/fees/f1`, 'DENY', merged(`schools/${S}/fees/f1`, { amount: 1 }));
t('parent cannot delete a fee', 'p1', 'delete', `schools/${S}/fees/f1`, 'DENY');
t('parent cannot change own child payment', 'p1', 'update', `schools/${S}/feePayments/f1_s1`, 'DENY', merged(`schools/${S}/feePayments/f1_s1`, { amount: 1 }));
t('parent cannot delete own child payment', 'p1', 'delete', `schools/${S}/feePayments/f1_s1`, 'DENY');
t('parent cannot record a payment for own child', 'p1', 'create', `schools/${S}/feePayments/f1_s1x`, 'DENY', { ...pay, feeId: 'f1', studentUid: 's1', classId: C8, amount: 5000, recordedBy: 'p1' });
t('parent cannot change bus riders', 'p1', 'update', `schools/${S}/buses/b1`, 'DENY', merged(`schools/${S}/buses/b1`, { studentUids: ['s1', 's2'] }));
t('parent cannot delete the bus location', 'p1', 'delete', `schools/${S}/busLocations/b1`, 'DENY');

// Parent point 9: alerts
t('parent marks own alerts read', 'p1', 'create', `schools/${S}/notificationSeen/p1`, 'ALLOW', { seenAt: NOW });
t('parent cannot mark another parent alerts read', 'p1', 'create', `schools/${S}/notificationSeen/p2`, 'DENY', { seenAt: NOW });
t('parent cannot change an alert', 'p1', 'update', `schools/${S}/notifications/n1`, 'DENY', merged(`schools/${S}/notifications/n1`, { toUid: 'p2' }));
t('parent cannot delete a class alert', 'p1', 'delete', `schools/${S}/notifications/n2`, 'DENY');
t('parent cannot alert a whole class', 'p1', 'create', `schools/${S}/notifications/n9`, 'DENY', { ...stuAlert, toClassId: C8, fromUid: 'p1' });

// Parent point 7: progress, badges, test scores and focus time are read-only for parents
t('parent reads child test answers', 'p1', 'get', SUB('q1_s1'), 'ALLOW');
t('other parent cannot read child test answers', 'p2', 'get', SUB('q1_s1'), 'DENY');
t('parent cannot send a test for the child', 'p1', 'create', SUB('q3_s1'), 'DENY', sub);
t('parent cannot change child test answers', 'p1', 'update', SUB('q1_s1'), 'DENY', merged(SUB('q1_s1'), { answers: [0] }));
t('parent cannot delete child test answers', 'p1', 'delete', SUB('q1_s1'), 'DENY');
t('parent cannot add focus time for the child', 'p1', 'create', `schools/${S}/focusSessions/fs9`, 'DENY', { ...focus, classId: C8 });
t('parent cannot change child focus time', 'p1', 'update', `schools/${S}/focusSessions/fs3`, 'DENY', merged(`schools/${S}/focusSessions/fs3`, { minutes: 90 }));
t('parent cannot change child marks', 'p1', 'update', `schools/${S}/marks/a1_s1`, 'DENY', merged(`schools/${S}/marks/a1_s1`, { marks: 100 }));
t('parent cannot change child attendance', 'p1', 'update', `schools/${S}/studentAttendance/s1_2026-12`, 'DENY', merged(`schools/${S}/studentAttendance/s1_2026-12`, { days: { 7: 'Present', 8: 'Present' } }));

// A teacher who is class teacher of two classes
t('class teacher of two classes reads second class homework', 't3', 'get', `schools/${S}/homework/hw1`, 'ALLOW');
t('class teacher of two classes posts homework to second class', 't3', 'create', `schools/${S}/homework/hw2`, 'ALLOW', { ...hw, classId: C9, teacherUid: 't3' });
t('class teacher of two classes reads second class student', 't3', 'get', 'users/s2', 'ALLOW');
t('class teacher of two classes cannot post to a third class', 't3', 'create', `schools/${S}/homework/hw2`, 'DENY', { ...hw, classId: 'class-7-A', teacherUid: 't3' });


// Teacher point 1: class attendance, homework with each child's done status, marks and publishing results
const ATT = `schools/${S}/attendance/${C8}_2026-12-07`;
const SA = `schools/${S}/studentAttendance/s1_2026-12`;
const sa = { studentUid: 's1', classId: C8, month: '2026-12', days: { 7: 'Present', 8: 'Absent' } };
t('in-charge reads class attendance', 't1', 'get', ATT, 'ALLOW');
t('other teacher cannot read class attendance', 't2', 'get', ATT, 'DENY');
t('in-charge updates class attendance', 't1', 'update', ATT, 'ALLOW', merged(ATT, { present: { s1: false } }));
t('in-charge cannot file attendance under another class', 't1', 'create', `schools/${S}/attendance/${C8}_2026-12-14`, 'DENY', { classId: C9, date: '2026-12-14', present: {} });
t('in-charge writes child month attendance', 't1', 'update', SA, 'ALLOW', sa);
t('in-charge reads child month attendance', 't1', 'get', SA, 'ALLOW');
t('other teacher cannot write child month attendance', 't2', 'update', SA, 'DENY', sa);
t('in-charge cannot mark a child of another class', 't1', 'create', `schools/${S}/studentAttendance/s2_2026-12`, 'DENY', { ...sa, studentUid: 's2', classId: C8 });
t('teacher edits own homework', 't1', 'update', `schools/${S}/homework/hw1`, 'ALLOW', merged(`schools/${S}/homework/hw1`, { task: 'Ex 1 and 2', createdAt: NOW, updatedAt: NOW }));
t('teacher cannot move homework to another class', 't1', 'update', `schools/${S}/homework/hw1`, 'DENY', merged(`schools/${S}/homework/hw1`, { classId: C9, createdAt: NOW, updatedAt: NOW }));
t('other teacher cannot edit homework', 't2', 'update', `schools/${S}/homework/hw1`, 'DENY', merged(`schools/${S}/homework/hw1`, { task: 'x', createdAt: NOW, updatedAt: NOW }));
t('teacher deletes own homework', 't1', 'delete', `schools/${S}/homework/hw1`, 'ALLOW');
t('other teacher cannot delete homework', 't2', 'delete', `schools/${S}/homework/hw1`, 'DENY');
t('teacher of class sees child done status', 't1', 'get', `schools/${S}/homeworkStatus/hw1_s1`, 'ALLOW');
t('other teacher cannot see done status', 't2', 'get', `schools/${S}/homeworkStatus/hw1_s1`, 'DENY');
t('teacher cannot tick homework for a child', 't1', 'update', `schools/${S}/homeworkStatus/hw1_s1`, 'DENY', { ...st, done: false, by: 't1' });
const test = { classId: C8, subject: 'Maths', name: 'UT3', term: 'Term 1', maxMarks: 50, date: '2026-12-20', published: false, teacherUid: 't1', teacherName: 'T1', createdAt: NOW, updatedAt: NOW };
t('teacher creates a test for own class', 't1', 'create', `schools/${S}/assessments/a9`, 'ALLOW', test);
t('teacher cannot create a test for another class', 't2', 'create', `schools/${S}/assessments/a9`, 'DENY', { ...test, teacherUid: 't2' });
t('test max marks must be above 0', 't1', 'create', `schools/${S}/assessments/a9`, 'DENY', { ...test, maxMarks: 0 });
const A2 = `schools/${S}/assessments/a2`;
const a2pub = { ...merged(A2, { published: true }), date: '', teacherName: 'T1', createdAt: NOW, updatedAt: NOW };
t('teacher publishes own test', 't1', 'update', A2, 'ALLOW', a2pub);
t('other teacher cannot publish the test', 't2', 'update', A2, 'DENY', a2pub);
t('parent cannot publish the test', 'p1', 'update', A2, 'DENY', a2pub);
const M2 = `schools/${S}/marks/a2_s1`;
const m2pub = { ...mk, assessmentId: 'a2', name: 'UT2', marks: 70, published: true };
t('teacher publishes the mark with its test', 't1', 'update', M2, 'ALLOW', m2pub, { [A2]: a2pub });
t('mark cannot be published before its test', 't1', 'update', M2, 'DENY', m2pub);
t('teacher of class reads unpublished mark', 't1', 'get', M2, 'ALLOW');
t('other teacher cannot read the mark', 't2', 'get', M2, 'DENY');
t('teacher cannot enter a mark for a child of another class', 't1', 'create', `schools/${S}/marks/a1_s2`, 'DENY', { ...mk, studentUid: 's2' });


// Teacher point 2: timetable editing, events and exams
const TT8 = `schools/${S}/timetables/${C8}`;
const tt = { days: { Monday: [{ time: '09:00', subject: 'Maths', teacherUid: 't1' }] }, updatedAt: NOW };
t('class teacher edits own class timetable', 't1', 'update', TT8, 'ALLOW', tt);
t('teacher of another class cannot edit the timetable', 't2', 'update', TT8, 'DENY', tt);
t('parent cannot edit the timetable', 'p1', 'update', TT8, 'DENY', tt);
t('teacher reads another class timetable', 't2', 'get', TT8, 'ALLOW');
const E1 = `schools/${S}/events/e1`;
const e1edit = { ...merged(E1, { title: 'Unit test 2', date: '2026-12-21' }), createdAt: NOW, updatedAt: NOW };
t('teacher edits own exam', 't2', 'update', E1, 'ALLOW', e1edit);
t('other teacher cannot edit the exam', 't1', 'update', E1, 'DENY', e1edit);
t('teacher cannot move exam to another class', 't2', 'update', E1, 'DENY', { ...e1edit, audience: C8 });
t('teacher cannot edit a whole-school event', 't1', 'update', `schools/${S}/events/e2`, 'DENY', { ...merged(`schools/${S}/events/e2`, { title: 'x' }), createdAt: NOW, updatedAt: NOW });
t('teacher deletes own exam', 't2', 'delete', E1, 'ALLOW');
t('other teacher cannot delete the exam', 't1', 'delete', E1, 'DENY');
t('teacher cannot delete a whole-school event', 't1', 'delete', `schools/${S}/events/e2`, 'DENY');
t('exam date must be a real date', 't1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, date: 'tomorrow' });
t('event kind must be event or exam', 't1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, kind: 'party' });
t('teacher cannot add an event as someone else', 't1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, createdBy: 't2' });
t('parent cannot add an event', 'p1', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, createdBy: 'p1' });
t('class teacher of two classes adds exam for second class', 't3', 'create', `schools/${S}/events/e3`, 'ALLOW', { ...ev, audience: C9, createdBy: 't3' });


// Teacher point 3: messages with students and parents, leave approvals and meetings
const TH = `schools/${S}/threads/s1_t1`;
const tmsg = { from: 't1', fromName: 'T1', fromRole: 'teacher', text: 'Sure, see you tomorrow', at: NOW };
const tth = { studentUid: 's1', studentName: 'Asha', classId: C8, teacherUid: 't1', teacherName: 'T1', lastText: 'Hi', lastAt: NOW, lastBy: 't1', lastRead: { t1: NOW } };
t('teacher reads own conversation', 't1', 'get', TH, 'ALLOW');
t('teacher reads messages in own conversation', 't1', 'get', `${TH}/messages/m0`, 'ALLOW');
t('other teacher cannot read the messages', 't2', 'get', `${TH}/messages/m0`, 'DENY');
t('teacher replies in own conversation', 't1', 'create', `${TH}/messages/m9`, 'ALLOW', tmsg);
t('teacher cannot reply as a parent', 't1', 'create', `${TH}/messages/m9`, 'DENY', { ...tmsg, fromRole: 'parent' });
t('other teacher cannot write in the conversation', 't2', 'create', `${TH}/messages/m9`, 'DENY', { ...tmsg, from: 't2', fromName: 'T2' });
t('teacher starts conversation with child of own class', 't1', 'create', TH, 'ALLOW', tth);
t('teacher cannot start conversation with child of another class', 't2', 'create', `schools/${S}/threads/s1_t2`, 'DENY', { ...tth, teacherUid: 't2', teacherName: 'T2', lastBy: 't2', lastRead: { t2: NOW } });
t('messages cannot be edited', 't1', 'update', `${TH}/messages/m0`, 'DENY', { ...db[`${TH}/messages/m0`], text: 'Changed' });
t('teacher cannot delete a message', 't1', 'delete', `${TH}/messages/m0`, 'DENY');
const L1 = `schools/${S}/leaveRequests/l1`;
t('in-charge reads leave of own class', 't1', 'get', L1, 'ALLOW');
t('other teacher cannot read the leave', 't2', 'get', L1, 'DENY');
t('in-charge rejects leave with a note', 't1', 'update', L1, 'ALLOW', { ...decide, status: 'rejected', teacherNote: 'Exam that day' });
t('in-charge cannot change leave dates', 't1', 'update', L1, 'DENY', { ...decide, to: '2026-12-31' });
t('decided leave cannot be decided again', 't1', 'update', `schools/${S}/leaveRequests/l3`, 'DENY', merged(`schools/${S}/leaveRequests/l3`, { status: 'rejected', decidedBy: 't1' }));
t('teacher cannot delete a leave request', 't1', 'delete', L1, 'DENY');
const slot = { teacherUid: 't1', teacherName: 'T1', date: '2026-12-22', time: '11:00', minutes: 15, place: 'Room 1', booked: false, bookingId: '', createdAt: NOW };
t('teacher opens a meeting time', 't1', 'create', `schools/${S}/meetingSlots/ms9`, 'ALLOW', slot);
t('teacher cannot open a time for another teacher', 't1', 'create', `schools/${S}/meetingSlots/ms9`, 'DENY', { ...slot, teacherUid: 't2' });
t('meeting time cannot be over 2 hours', 't1', 'create', `schools/${S}/meetingSlots/ms9`, 'DENY', { ...slot, minutes: 200 });
t('parent cannot open a meeting time', 'p1', 'create', `schools/${S}/meetingSlots/ms9`, 'DENY', { ...slot, teacherUid: 'p1' });
t('teacher removes own free time', 't1', 'delete', `schools/${S}/meetingSlots/ms1`, 'ALLOW');
t('teacher cannot remove a booked time', 't1', 'delete', `schools/${S}/meetingSlots/ms2`, 'DENY');
t('other teacher cannot remove the time', 't2', 'delete', `schools/${S}/meetingSlots/ms1`, 'DENY');
const MT = `schools/${S}/meetings/mt1`;
t('teacher reads own meeting', 't1', 'get', MT, 'ALLOW');
t('other teacher cannot read the meeting', 't2', 'get', MT, 'DENY');
t('teacher confirms the meeting', 't1', 'update', MT, 'ALLOW', merged(MT, { status: 'confirmed', teacherNote: 'See you', updatedAt: NOW }));
t('other teacher cannot confirm the meeting', 't2', 'update', MT, 'DENY', merged(MT, { status: 'confirmed', updatedAt: NOW }));
t('teacher cannot move the meeting time', 't1', 'update', MT, 'DENY', merged(MT, { status: 'confirmed', time: '12:00', updatedAt: NOW }));
t('teacher cancels the meeting', 't1', 'update', MT, 'ALLOW', merged(MT, { status: 'cancelled', updatedAt: NOW }));
t('teacher frees own booked time', 't1', 'update', `schools/${S}/meetingSlots/ms2`, 'ALLOW', merged(`schools/${S}/meetingSlots/ms2`, { booked: false, bookingId: '' }));


// Teacher point 4: reviews of students, and approved feedback from students
const SRV = `schools/${S}/studentReviews/r1`;
const rv = { studentUid: 's2', studentName: 'Ravi', classId: C9, teacherUid: 't2', teacherName: 'T2', subject: 'Science', category: 'Behaviour', rating: 4, text: 'Helps others', createdAt: NOW, updatedAt: NOW };
t('teacher reads own review of a student', 't2', 'get', SRV, 'ALLOW');
t('class teacher of the class reads the review', 't3', 'get', SRV, 'ALLOW');
t('teacher of another class cannot read the review', 't1', 'get', SRV, 'DENY');
t('teacher edits own review', 't2', 'update', SRV, 'ALLOW', rv);
t('other teacher cannot edit the review', 't3', 'update', SRV, 'DENY', rv);
t('teacher cannot move a review to another child', 't2', 'update', SRV, 'DENY', { ...rv, studentUid: 's1' });
t('review rating cannot be 6', 't2', 'update', SRV, 'DENY', { ...rv, rating: 6 });
t('review category must be from the list', 't2', 'update', SRV, 'DENY', { ...rv, category: 'Gossip' });
t('review text cannot be empty', 't2', 'update', SRV, 'DENY', { ...rv, text: '' });
t('teacher deletes own review', 't2', 'delete', SRV, 'ALLOW');
t('other teacher cannot delete the review', 't1', 'delete', SRV, 'DENY');
t('teacher cannot write a review as another teacher', 't2', 'create', `schools/${S}/studentReviews/r8`, 'DENY', { ...rv, teacherUid: 't3' });
t('teacher cannot write own feedback', 't1', 'create', `schools/${S}/teacherFeedback/s1_t9`, 'DENY', { ...fb, reviewId: 's1_t9' });
t('teacher cannot change own feedback', 't1', 'update', TF, 'DENY', { ...fb, rating: 5 }, { [TR]: merged(TR, { status: 'approved' }) });
t('teacher cannot delete own feedback', 't1', 'delete', TF, 'DENY');
t('teacher cannot read who wrote the feedback', 't1', 'get', TR, 'DENY');
t('parent cannot read teacher feedback', 'p1', 'get', TF, 'DENY');


// Teacher point 5: my classes, with each student's profile and focus time (read-only)
t('teacher reads own class list', 't1', 'get', `schools/${S}/classes/${C8}`, 'ALLOW');
t('teacher cannot add a child to the class', 't1', 'update', `schools/${S}/classes/${C8}`, 'DENY', merged(`schools/${S}/classes/${C8}`, { studentUids: ['s1', 's2'] }));
t('teacher cannot change a student profile', 't1', 'update', 'users/s1', 'DENY', merged('users/s1', { name: 'Changed' }));
t('teacher cannot move a student to another class', 't1', 'update', 'users/s1', 'DENY', merged('users/s1', { classId: C9 }));
t('teacher cannot delete a student', 't1', 'delete', 'users/s1', 'DENY');
t('teacher cannot create a student', 't1', 'create', 'users/s9', 'DENY', { role: 'student', schoolId: S, classId: C8, name: 'New' });
t('teacher cannot read a parent profile', 't1', 'get', 'users/p1', 'DENY');
t('teacher cannot read the admin profile', 't1', 'get', 'users/admin1', 'DENY');
t('teacher cannot read a student of another school', 't1', 'get', 'users/x1', 'DENY');
t('teacher cannot read student login records', 't1', 'get', `schools/${S}/members/s1`, 'DENY');
t('teacher cannot change focus time', 't1', 'update', `schools/${S}/focusSessions/fs3`, 'DENY', merged(`schools/${S}/focusSessions/fs3`, { minutes: 5 }));
t('teacher cannot delete focus time', 't1', 'delete', `schools/${S}/focusSessions/fs3`, 'DENY');


// Teacher point 6: online tests with automatic scores
const manyQ = Array.from({ length: 21 }, (_, i) => ({ q: 'Q' + i, options: ['a', 'b'] }));
t('quiz cannot have more than 20 questions', 't1', 'create', Q('q9'), 'DENY', { ...quiz, questions: manyQ }, { [K('q9')]: { ...qkey, answers: manyQ.map(() => 0) } });
t('quiz needs a title', 't1', 'create', Q('q9'), 'DENY', { ...quiz, title: '' }, { [K('q9')]: qkey });
t('quiz time must be the server time', 't1', 'create', Q('q9'), 'DENY', { ...quiz, createdAt: '2020-01-01T00:00:00Z' }, { [K('q9')]: qkey });
t('teacher cannot post a quiz as another teacher', 't1', 'create', Q('q9'), 'DENY', { ...quiz, teacherUid: 't3' }, { [K('q9')]: { ...qkey, teacherUid: 't3' } });
t('teacher cannot write the key of another teacher quiz', 't2', 'create', K('q9'), 'DENY', { ...qkey, teacherUid: 't2' }, { [Q('q9')]: quiz });
t('answer key cannot be changed after posting', 't1', 'update', K('q1'), 'DENY', merged(K('q1'), { answers: [0] }));
t('teacher of another class cannot read the key', 't2', 'get', K('q1'), 'DENY');
t('teacher of another class cannot delete the key', 't2', 'delete', K('q1'), 'DENY');
t('parent cannot read the key of an unsent test', 'p1', 'get', K('q3'), 'DENY');
t('teacher renames own quiz', 't1', 'update', Q('q1'), 'ALLOW', merged(Q('q1'), { title: 'Q1 revised' }));
t('teacher closes results', 't1', 'update', Q('q1'), 'ALLOW', merged(Q('q1'), { resultsOpen: false }));
t('teacher cannot move a quiz to another class', 't1', 'update', Q('q1'), 'DENY', merged(Q('q1'), { classId: C9 }));
t('teacher deletes own quiz', 't1', 'delete', Q('q1'), 'ALLOW');
t('teacher of another class cannot delete the quiz', 't2', 'delete', Q('q1'), 'DENY');
t('teacher of another class cannot read the quiz', 't2', 'get', Q('q1'), 'DENY');
t('teacher cannot send answers for a child', 't1', 'create', SUB('q3_s1'), 'DENY', sub);
t('teacher cannot change a child answers', 't1', 'update', SUB('q1_s1'), 'DENY', merged(SUB('q1_s1'), { answers: [0] }));
t('teacher of class clears an answer sheet for a retry', 't1', 'delete', SUB('q1_s1'), 'ALLOW');
t('teacher of another class cannot clear the answer sheet', 't2', 'delete', SUB('q1_s1'), 'DENY');


// Teacher point 7: bus trip location sharing
const BL = `schools/${S}/busLocations/b1`;
t('attendant starts the trip', 't1', 'create', BL, 'ALLOW', loc);
t('attendant ends the trip', 't1', 'update', BL, 'ALLOW', { active: false, by: 't1', updatedAt: NOW });
t('location must be a real place', 't1', 'update', BL, 'DENY', { ...loc, lat: 100 });
t('location time must be the server time', 't1', 'update', BL, 'DENY', { ...loc, updatedAt: '2020-01-01T00:00:00Z' });
t('attendant cannot share as someone else', 't1', 'update', BL, 'DENY', { ...loc, by: 't2' });
t('location with unknown field refused', 't1', 'update', BL, 'DENY', { ...loc, note: 'x' });
t('no location for a bus that does not exist', 't1', 'create', `schools/${S}/busLocations/b9`, 'DENY', loc);
t('attendant cannot delete the location', 't1', 'delete', BL, 'DENY');
t('attendant cannot change bus riders', 't1', 'update', `schools/${S}/buses/b1`, 'DENY', merged(`schools/${S}/buses/b1`, { studentUids: [] }));
t('teacher reads the bus', 't2', 'get', `schools/${S}/buses/b1`, 'ALLOW');
// School profile: name and logo
const SCH = `schools/${S}`;
const sch = { name: 'ABC', code: 'ABC639', plan: 'Growth', active: true };
t('admin sets the school logo', 'admin1', 'update', SCH, 'ALLOW', { ...sch, logo: 'iVBORw0KGgo=', phone: '9000000000' });
t('admin renames the school', 'admin1', 'update', SCH, 'ALLOW', { ...sch, name: 'ABC Public School' });
t('admin cannot blank the school name', 'admin1', 'update', SCH, 'DENY', { ...sch, name: '' });
t('logo must be text', 'admin1', 'update', SCH, 'DENY', { ...sch, logo: 12345 });
t('admin cannot change the plan', 'admin1', 'update', SCH, 'DENY', { ...sch, plan: 'Premium' });
t('admin cannot change the school code', 'admin1', 'update', SCH, 'DENY', { ...sch, code: 'NEW999' });
t('admin cannot switch the school off', 'admin1', 'update', SCH, 'DENY', { ...sch, active: false });
t('admin of another school cannot change the logo', 'admin2', 'update', SCH, 'DENY', { ...sch, logo: 'iVBORw0KGgo=' });
t('teacher cannot change the logo', 't1', 'update', SCH, 'DENY', { ...sch, logo: 'iVBORw0KGgo=' });
t('owner sets the logo and details', 'owner', 'update', SCH, 'ALLOW', { ...sch, logo: 'iVBORw0KGgo=', address: 'Chennai' });
t('teacher reads the school (name and logo)', 't1', 'get', SCH, 'ALLOW');
t('driver reads the school (name and logo)', 'd1', 'get', SCH, 'ALLOW');
// Bus driver login
const BL3 = `schools/${S}/busLocations/b3`;
t('driver reads own bus', 'd1', 'get', `schools/${S}/buses/b3`, 'ALLOW');
t('driver cannot read another drivers bus', 'd2', 'get', `schools/${S}/buses/b3`, 'DENY');
t('driver starts own trip', 'd1', 'update', BL3, 'ALLOW', { ...loc, by: 'd1' });
t('driver ends own trip', 'd1', 'update', BL3, 'ALLOW', { active: false, by: 'd1', updatedAt: NOW });
t('other driver cannot move the bus', 'd2', 'update', BL3, 'DENY', { ...loc, by: 'd2' });
t('driver cannot change bus riders', 'd1', 'update', `schools/${S}/buses/b3`, 'DENY', merged(`schools/${S}/buses/b3`, { studentUids: [] }));
t('driver cannot read a student', 'd1', 'get', 'users/s1', 'DENY');
t('driver cannot make self admin', 'd1', 'update', 'users/d1', 'DENY', merged('users/d1', { role: 'schoolAdmin' }));
t('admin adds a driver login', 'admin1', 'create', 'users/d9', 'ALLOW', { role: 'driver', schoolId: S, name: 'New driver', email: 'd9@x.com', createdAt: NOW });

// Teacher point 8: alerts
const tAlert = { toUid: '', toClassId: C8, type: 'homework', title: 'New homework', body: 'Maths Ex 2', section: 'Homework', fromUid: 't1', fromName: 'T1', createdAt: NOW };
const N = `schools/${S}/notifications/n9`;
t('teacher alerts parents of own class', 't1', 'create', N, 'ALLOW', tAlert);
t('teacher cannot alert parents of another class', 't2', 'create', N, 'DENY', { ...tAlert, fromUid: 't2' });
t('teacher alerts a parent of own class', 't1', 'create', N, 'ALLOW', { ...tAlert, toUid: 'p1', toClassId: '' });
t('teacher cannot alert a parent of another class', 't2', 'create', N, 'DENY', { ...tAlert, toUid: 'p1', toClassId: '', fromUid: 't2' });
t('teacher cannot send an alert as someone else', 't1', 'create', N, 'DENY', { ...tAlert, fromUid: 't2' });
t('alert type must be from the list', 't1', 'create', N, 'DENY', { ...tAlert, type: 'spam' });
t('alert goes to one person or one class, not both', 't1', 'create', N, 'DENY', { ...tAlert, toUid: 'p1' });
t('alert time must be the server time', 't1', 'create', N, 'DENY', { ...tAlert, createdAt: '2020-01-01T00:00:00Z' });
t('teacher reads own alert', 't1', 'get', `schools/${S}/notifications/n4`, 'ALLOW');
t('other teacher cannot read the alert', 't2', 'get', `schools/${S}/notifications/n4`, 'DENY');
t('teacher clears own alert', 't1', 'delete', `schools/${S}/notifications/n4`, 'ALLOW');
t('teacher cannot clear a parent alert', 't1', 'delete', `schools/${S}/notifications/n1`, 'DENY');
t('teacher cannot change an alert', 't1', 'update', `schools/${S}/notifications/n2`, 'DENY', merged(`schools/${S}/notifications/n2`, { toClassId: C9 }));
t('teacher marks own alerts read', 't1', 'create', `schools/${S}/notificationSeen/t1`, 'ALLOW', { seenAt: NOW });
t('teacher cannot mark another person alerts read', 't1', 'create', `schools/${S}/notificationSeen/t2`, 'DENY', { seenAt: NOW });


// Student point 1: login with school code, roll number and PIN (the PIN is only ever the sign-in password)
t('student reads own login record', 's1', 'get', `schools/${S}/members/s1`, 'ALLOW');
t('student cannot change own login record', 's1', 'update', `schools/${S}/members/s1`, 'DENY', merged(`schools/${S}/members/s1`, { role: 'schoolAdmin' }));
t('student cannot delete own login record', 's1', 'delete', `schools/${S}/members/s1`, 'DENY');
t('PIN may never be saved in a login record', 'admin1', 'update', `schools/${S}/members/s1`, 'DENY', merged(`schools/${S}/members/s1`, { pin: '1234' }));
t('PIN may never be saved in a profile', 'admin1', 'update', 'users/s1', 'DENY', merged('users/s1', { pin: '1234' }));
t('admin adds a student login record', 'admin1', 'create', `schools/${S}/members/s9`, 'ALLOW', { role: 'student', name: 'New' });
t('student cannot change own name', 's1', 'update', 'users/s1', 'DENY', merged('users/s1', { name: 'Topper' }));
t('student cannot move to another school', 's1', 'update', 'users/s1', 'DENY', merged('users/s1', { schoolId: 'sch2' }));
t('student cannot delete own profile', 's1', 'delete', 'users/s1', 'DENY');
t('student cannot change the school code', 's1', 'update', `schools/${S}`, 'DENY', { name: 'ABC', code: 'HACK' });
t('signed-out visitor cannot read a student', null, 'get', 'users/s1', 'DENY');
t('signed-out visitor cannot read the school', null, 'get', `schools/${S}`, 'DENY');
t('signed-out visitor cannot read login records', null, 'get', `schools/${S}/members/s1`, 'DENY');
t('student of another school cannot read this student', 'x1', 'get', 'users/s1', 'DENY');


// Student point 2: home page with live stats and today's classes (everything the home page reads)
t('student sees own class exam', 's2', 'get', `schools/${S}/events/e1`, 'ALLOW');
t('student reads own homework done status', 's1', 'get', `schools/${S}/homeworkStatus/hw1_s1`, 'ALLOW');
t('student cannot read another child done status', 's2', 'get', `schools/${S}/homeworkStatus/hw1_s1`, 'DENY');
t('student reads own focus time', 's1', 'get', `schools/${S}/focusSessions/fs3`, 'ALLOW');
t('student reads own class daily attendance', 's1', 'get', `schools/${S}/attendance/${C8}_2026-12-07`, 'ALLOW');
t('student cannot read another class daily attendance', 's2', 'get', `schools/${S}/attendance/${C8}_2026-12-07`, 'DENY');
t('student reads a published test of own class', 's1', 'get', `schools/${S}/assessments/a1`, 'ALLOW');
t('student cannot read an unpublished test', 's1', 'get', `schools/${S}/assessments/a2`, 'DENY');
t('student cannot read a teacher profile', 's1', 'get', 'users/t1', 'DENY');
t('student cannot read the parent profile', 's1', 'get', 'users/p1', 'DENY');
t('student cannot change own focus time', 's1', 'update', `schools/${S}/focusSessions/fs3`, 'DENY', merged(`schools/${S}/focusSessions/fs3`, { minutes: 600 }));


// Student point 3: classes, homework, marks, timetable and attendance
const HS = `schools/${S}/homeworkStatus/hw1_s1`;
t('student unticks own homework', 's1', 'update', HS, 'ALLOW', { ...st, done: false, by: 's1' });
t('student cannot tick in someone else name', 's1', 'update', HS, 'DENY', { ...st, by: 'p1' });
t('done status must be yes or no', 's1', 'update', HS, 'DENY', { ...st, done: 'maybe', by: 's1' });
t('student cannot delete own done status', 's1', 'delete', HS, 'DENY');
t('student cannot delete homework', 's1', 'delete', `schools/${S}/homework/hw1`, 'DENY');
t('student cannot create a test', 's1', 'create', `schools/${S}/assessments/a9`, 'DENY', { ...test, teacherUid: 's1' });
t('student cannot give self a mark', 's1', 'create', `schools/${S}/marks/a2_s1x`, 'DENY', { ...mk, assessmentId: 'a2', teacherUid: 's1' });
t('student cannot delete own mark', 's1', 'delete', `schools/${S}/marks/a1_s1`, 'DENY');
t('student cannot delete the timetable', 's1', 'delete', `schools/${S}/timetables/${C8}`, 'DENY');
t('student cannot create own attendance month', 's1', 'create', `schools/${S}/studentAttendance/s1_2027-01`, 'DENY', { ...sa, month: '2027-01' });
t('student cannot delete own attendance month', 's1', 'delete', `schools/${S}/studentAttendance/s1_2026-12`, 'DENY');
t('student cannot change class daily attendance', 's1', 'update', `schools/${S}/attendance/${C8}_2026-12-07`, 'DENY', merged(`schools/${S}/attendance/${C8}_2026-12-07`, { present: { s1: true, s2: true } }));


// Student point 4: events and exam planner (read-only for students)
const E1s = `schools/${S}/events/e1`;
t('student cannot add an exam', 's2', 'create', `schools/${S}/events/e9`, 'DENY', { ...ev, audience: C9, createdBy: 's2' });
t('student cannot edit own class exam', 's2', 'update', E1s, 'DENY', { ...merged(E1s, { date: '2027-01-30' }), createdAt: NOW, updatedAt: NOW });
t('student cannot delete own class exam', 's2', 'delete', E1s, 'DENY');
t('student cannot edit a whole-school event', 's1', 'update', `schools/${S}/events/e2`, 'DENY', { ...merged(`schools/${S}/events/e2`, { title: 'Holiday' }), createdAt: NOW, updatedAt: NOW });
t('student of another school cannot see the event', 'x1', 'get', `schools/${S}/events/e2`, 'DENY');
t('signed-out visitor cannot see events', null, 'get', `schools/${S}/events/e2`, 'DENY');


// Student point 5: focus timer and real badges (badges are worked out from real records, never saved)
const FS9 = `schools/${S}/focusSessions/fs9`;
const f25 = { ...focus, classId: C8 };
t('focus session of 15 minutes saved', 's1', 'create', FS9, 'ALLOW', { ...f25, minutes: 15 });
t('focus session of 45 minutes saved', 's1', 'create', FS9, 'ALLOW', { ...f25, minutes: 45 });
t('focus session must be 15, 25 or 45 minutes', 's1', 'create', FS9, 'DENY', { ...f25, minutes: 600 });
t('focus session cannot be 0 minutes', 's1', 'create', FS9, 'DENY', { ...f25, minutes: 0 });
t('focus session time must be the server time', 's1', 'create', FS9, 'DENY', { ...f25, at: '2026-12-01T00:00:00Z' });
t('focus session cannot carry extra fields', 's1', 'create', FS9, 'DENY', { ...f25, badge: 'Champion' });
t('student cannot delete own focus session', 's1', 'delete', `schools/${S}/focusSessions/fs3`, 'DENY');
t('student cannot save a badge', 's1', 'create', `schools/${S}/badges/b9`, 'DENY', { studentUid: 's1', kind: 'star', text: 'Top' });
t('student cannot add badges to own profile', 's1', 'update', 'users/s1', 'DENY', merged('users/s1', { badges: ['Top'] }));


// Student point 6: online tests, scored automatically (the score is worked out from the hidden key, never sent)
t('test answers time must be the server time', 's1', 'create', SUB('q3_s1'), 'DENY', { ...sub, submittedAt: '2026-12-01T00:00:00Z' });
t('test answers must be a list', 's1', 'create', SUB('q3_s1'), 'DENY', { ...sub, answers: 'all correct' });
t('test sheet id must match the test and student', 's1', 'create', SUB('q1_s1x'), 'DENY', { ...sub, quizId: 'q1', answers: [0] });
t('student cannot open results', 's1', 'update', Q('q2'), 'DENY', merged(Q('q2'), { resultsOpen: true }));
t('student cannot delete a test', 's1', 'delete', Q('q1'), 'DENY');
t('student cannot change the answer key', 's1', 'update', K('q1'), 'DENY', merged(K('q1'), { answers: [0] }));
t('student cannot delete the answer key', 's1', 'delete', K('q1'), 'DENY');
t('student of another class cannot read the key', 's2', 'get', K('q1'), 'DENY');
t('student of another school cannot read the test', 'x1', 'get', Q('q1'), 'DENY');


// Student point 7: reviews of teachers, which the admin approves
t('student reads own review', 's1', 'get', TR, 'ALLOW');
t('review under another name refused', 's1', 'update', TR, 'DENY', { ...rev, studentName: 'Topper' });
t('review time must be the server time', 's1', 'update', TR, 'DENY', { ...rev, createdAt: '2026-12-01T00:00:00Z' });
t('review id must match student and teacher', 's1', 'create', `schools/${S}/teacherReviews/s1_t9`, 'DENY', rev);
t('review text cannot be over 1000 letters', 's1', 'update', TR, 'DENY', { ...rev, text: 'x'.repeat(1001) });
t('review cannot carry extra fields', 's1', 'update', TR, 'DENY', { ...rev, approvedBy: 'admin1' });
t('admin rejects a review', 'admin1', 'update', TR, 'ALLOW', merged(TR, { status: 'rejected', decidedAt: NOW }));
t('admin decision must be approve or reject', 'admin1', 'update', TR, 'DENY', merged(TR, { status: 'hidden', decidedAt: NOW }));
t('admin decision time must be the server time', 'admin1', 'update', TR, 'DENY', merged(TR, { status: 'approved', decidedAt: '2026-12-01T00:00:00Z' }));
t('admin of another school cannot read the review', 'admin2', 'get', TR, 'DENY');
t('admin of another school cannot approve the review', 'admin2', 'update', TR, 'DENY', merged(TR, { status: 'approved', decidedAt: NOW }));
t('parent cannot read the child review of a teacher', 'p1', 'get', TR, 'DENY');
t('student cannot publish feedback to the teacher', 's1', 'create', `schools/${S}/teacherFeedback/s1_t9`, 'DENY', { ...fb, reviewId: 's1_t9' });


// Student point 8: study tips are worked out in the app from the student's own records; nothing is saved
t('student cannot save study tips', 's1', 'create', `schools/${S}/insights/s1`, 'DENY', { tips: ['Study more'] });
t('student cannot read another child marks for tips', 's1', 'get', `schools/${S}/marks/a1_s2`, 'DENY');

// Student point 9: alerts and messages to teachers
const STH = `schools/${S}/threads/s1_t1`;
t('student reads own alert', 's1', 'get', `schools/${S}/notifications/n5`, 'ALLOW');
t('other student cannot read the alert', 's2', 'get', `schools/${S}/notifications/n5`, 'DENY');
t('student clears own alert', 's1', 'delete', `schools/${S}/notifications/n5`, 'ALLOW');
t('student cannot change an alert', 's1', 'update', `schools/${S}/notifications/n5`, 'DENY', merged(`schools/${S}/notifications/n5`, { toUid: 's2' }));
t('student cannot alert a parent', 's1', 'create', `schools/${S}/notifications/n8`, 'DENY', pAlert('p1', 's1'));
t('student cannot send a message as the teacher', 's1', 'create', `${STH}/messages/m9`, 'DENY', { ...smsg, from: 't1', fromRole: 'teacher' });
t('message cannot be empty', 's1', 'create', `${STH}/messages/m9`, 'DENY', { ...smsg, text: '' });
t('message cannot be over 2000 letters', 's1', 'create', `${STH}/messages/m9`, 'DENY', { ...smsg, text: 'x'.repeat(2001) });
t('message time must be the server time', 's1', 'create', `${STH}/messages/m9`, 'DENY', { ...smsg, at: '2026-12-01T00:00:00Z' });
t('student cannot edit a sent message', 's1', 'update', `${STH}/messages/m0`, 'DENY', { ...db[`${STH}/messages/m0`], text: 'Changed' });
t('student cannot delete a message', 's1', 'delete', `${STH}/messages/m0`, 'DENY');
t('student cannot delete the conversation', 's1', 'delete', STH, 'DENY');
t('student cannot mark the conversation read for the teacher', 's1', 'update', STH, 'DENY', { ...sth, lastRead: { s1: NOW, t1: NOW } });


// Admin point 1: students, logins, classes and teachers
const newStudent = { role: 'student', schoolId: S, classId: C8, name: 'New', roll: '9' };
t('admin creates a student', 'admin1', 'create', 'users/s9', 'ALLOW', newStudent);
t('admin creates a teacher', 'admin1', 'create', 'users/t9', 'ALLOW', { role: 'teacher', schoolId: S, name: 'New T' });
t('admin creates a parent', 'admin1', 'create', 'users/p9', 'ALLOW', { role: 'parent', schoolId: S, name: 'New P' });
t('admin cannot create another admin', 'admin1', 'create', 'users/a9', 'DENY', { role: 'schoolAdmin', schoolId: S });
t('admin cannot create the owner', 'admin1', 'create', 'users/a9', 'DENY', { role: 'superadmin', schoolId: S });
t('admin cannot create a student in another school', 'admin1', 'create', 'users/s9', 'DENY', { ...newStudent, schoolId: 'sch2' });
t('admin of another school cannot create here', 'admin2', 'create', 'users/s9', 'DENY', newStudent);
t('admin moves a student to another class', 'admin1', 'update', 'users/s1', 'ALLOW', merged('users/s1', { classId: C9 }));
t('admin cannot move a student to another school', 'admin1', 'update', 'users/s1', 'DENY', merged('users/s1', { schoolId: 'sch2' }));
t('admin cannot change own role', 'admin1', 'update', 'users/admin1', 'DENY', merged('users/admin1', { role: 'superadmin' }));
t('admin cannot change the owner', 'admin1', 'update', 'users/owner', 'DENY', { role: 'teacher', schoolId: S });
t('admin deletes a student login', 'admin1', 'delete', 'users/s1', 'ALLOW');
t('admin of another school cannot delete the student', 'admin2', 'delete', 'users/s1', 'DENY');
t('admin cannot delete another admin', 'admin2', 'delete', 'users/admin1', 'DENY');
t('admin reads teacher name from member list', 'admin1', 'get', `schools/${S}/members/t1`, 'ALLOW');
t('admin of another school cannot read member list', 'admin2', 'get', `schools/${S}/members/t1`, 'DENY');
t('admin cannot add an admin login record', 'admin1', 'create', `schools/${S}/members/a9`, 'DENY', { role: 'schoolAdmin', name: 'X' });
t('admin deletes a login record', 'admin1', 'delete', `schools/${S}/members/s1`, 'ALLOW');
t('admin adds a class', 'admin1', 'create', `schools/${S}/classes/class-7-B`, 'ALLOW', { classTeacherUid: '', studentUids: [] });
t('admin sets a class teacher', 'admin1', 'update', `schools/${S}/classes/${C8}`, 'ALLOW', merged(`schools/${S}/classes/${C8}`, { classTeacherUid: 't2', classTeacherName: 'T2' }));
t('admin of another school cannot change the class', 'admin2', 'update', `schools/${S}/classes/${C8}`, 'DENY', merged(`schools/${S}/classes/${C8}`, { classTeacherUid: 't2' }));
t('admin links a parent record', 'admin1', 'update', 'parents/p1', 'ALLOW', merged('parents/p1', { childUids: ['s1', 's2'] }));
t('admin cannot move a parent record to another school', 'admin1', 'update', 'parents/p1', 'DENY', merged('parents/p1', { schoolId: 'sch2' }));
t('admin of another school cannot read the parent record', 'admin2', 'get', 'parents/p1', 'DENY');
t('parent cannot change own parent record', 'p1', 'update', 'parents/p1', 'DENY', merged('parents/p1', { childUids: ['s1', 's2'] }));

// Admin point 2: events, fees and buses
t('admin edits a whole-school event', 'admin1', 'update', `schools/${S}/events/e2`, 'ALLOW', { ...merged(`schools/${S}/events/e2`, { title: 'Annual sports day' }), createdAt: NOW, updatedAt: NOW });
t('admin deletes any event', 'admin1', 'delete', `schools/${S}/events/e1`, 'ALLOW');
t('admin of another school cannot add an event here', 'admin2', 'create', `schools/${S}/events/e3`, 'DENY', { ...ev, audience: 'school', createdBy: 'admin2' });
t('admin edits a fee', 'admin1', 'update', `schools/${S}/fees/f1`, 'ALLOW', { ...fee, amount: 5500 });
t('fee amount must be above 0', 'admin1', 'create', `schools/${S}/fees/f3`, 'DENY', { ...fee, amount: 0 });
t('fee amount must be a whole number', 'admin1', 'create', `schools/${S}/fees/f3`, 'DENY', { ...fee, amount: 12.5 });
t('fee due date must be a real date', 'admin1', 'create', `schools/${S}/fees/f3`, 'DENY', { ...fee, dueDate: 'next week' });
t('admin deletes a fee', 'admin1', 'delete', `schools/${S}/fees/f1`, 'ALLOW');
t('admin of another school cannot add a fee here', 'admin2', 'create', `schools/${S}/fees/f3`, 'DENY', fee);
t('payment method must be from the list', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', method: 'bitcoin' });
t('payment time must be the server time', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', paidAt: '2026-12-01T00:00:00Z' });
t('payment must be recorded under own name', 'admin1', 'create', `schools/${S}/feePayments/f2_s9`, 'DENY', { ...pay, studentUid: 's9', recordedBy: 't1' });
t('payment id must match fee and student', 'admin1', 'create', `schools/${S}/feePayments/f2_s8`, 'DENY', { ...pay, studentUid: 's9' });
t('admin removes a wrong cash entry', 'admin1', 'delete', `schools/${S}/feePayments/f1_s1`, 'ALLOW');
t('admin of another school cannot read payments', 'admin2', 'get', `schools/${S}/feePayments/f1_s1`, 'DENY');
const bus = { number: 'Bus 2', route: 'Anna Nagar', driverName: 'Ravi', driverPhone: '9000000000', attendantUid: 't1', attendantName: 'T1', studentUids: ['s1'], updatedAt: NOW };
t('admin adds a bus', 'admin1', 'create', `schools/${S}/buses/b2`, 'ALLOW', bus);
t('bus needs a number', 'admin1', 'create', `schools/${S}/buses/b2`, 'DENY', { ...bus, number: '' });
t('bus cannot carry unknown fields', 'admin1', 'create', `schools/${S}/buses/b2`, 'DENY', { ...bus, fare: 100 });
t('admin changes bus riders', 'admin1', 'update', `schools/${S}/buses/b1`, 'ALLOW', { ...bus, number: 'Bus 1', studentUids: ['s1', 's2'] });
t('admin deletes a bus', 'admin1', 'delete', `schools/${S}/buses/b1`, 'ALLOW');
t('admin of another school cannot add a bus here', 'admin2', 'create', `schools/${S}/buses/b2`, 'DENY', bus);
t('teacher cannot add a bus', 't1', 'create', `schools/${S}/buses/b2`, 'DENY', bus);

// Admin point 3: review approvals and the activity feed
t('admin reads the activity feed', 'admin1', 'get', `schools/${S}/activity/a1`, 'ALLOW');
t('admin of another school cannot read the feed', 'admin2', 'get', `schools/${S}/activity/a1`, 'DENY');
t('teacher cannot read the activity feed', 't1', 'get', `schools/${S}/activity/a1`, 'DENY');
t('parent cannot read the activity feed', 'p1', 'get', `schools/${S}/activity/a1`, 'DENY');
t('feed entries cannot be edited', 'admin1', 'update', `schools/${S}/activity/a1`, 'DENY', merged(`schools/${S}/activity/a1`, { action: 'nothing' }));
t('feed entries cannot be deleted', 'admin1', 'delete', `schools/${S}/activity/a1`, 'DENY');
t('nobody logs activity as someone else', 't1', 'create', `schools/${S}/activity/a9`, 'DENY', { uid: 't2', action: 'x' });
t('person of another school cannot log here', 'x1', 'create', `schools/${S}/activity/a9`, 'DENY', { uid: 'x1', action: 'x' });
t('admin removes a review', 'admin1', 'delete', TR, 'ALLOW');
t('admin removes published feedback', 'admin1', 'delete', TF, 'ALLOW');

// Admin point 4: security
t('admin cannot read app error logs', 'admin1', 'get', 'errorLogs/e1', 'DENY');
t('anyone may report an app error', null, 'create', 'errorLogs/e1', 'ALLOW', { message: 'x' });
t('admin cannot change the school record', 'admin1', 'update', `schools/${S}`, 'DENY', { name: 'Renamed' });
t('admin cannot delete the school', 'admin1', 'delete', `schools/${S}`, 'DENY');
t('admin of another school cannot read this school', 'admin2', 'get', `schools/${S}`, 'DENY');
t('owner reads any school', 'owner', 'get', `schools/${S}`, 'ALLOW');
t('owner changes the school record', 'owner', 'update', `schools/${S}`, 'ALLOW', { name: 'ABC School' });
t('unknown collections are closed', 'admin1', 'create', `schools/${S}/secrets/x`, 'DENY', { a: 1 });


// Admin staff screens: staff, staff attendance, staff leave and payroll
const OF = `schools/${S}/staff/o1`;
const office = { name: 'Driver Raju', job: 'Driver', phone: '9000000001', createdAt: NOW, updatedAt: NOW };
t('admin adds office staff', 'admin1', 'create', `schools/${S}/staff/o2`, 'ALLOW', office);
t('office staff needs a name', 'admin1', 'create', `schools/${S}/staff/o2`, 'DENY', { ...office, name: '' });
t('office staff cannot carry a salary field', 'admin1', 'create', `schools/${S}/staff/o2`, 'DENY', { ...office, salary: 9000 });
t('admin edits office staff', 'admin1', 'update', OF, 'ALLOW', { ...office, name: 'Front desk' });
t('admin removes office staff', 'admin1', 'delete', OF, 'ALLOW');
t('admin reads office staff', 'admin1', 'get', OF, 'ALLOW');
t('admin of another school cannot read office staff', 'admin2', 'get', OF, 'DENY');
t('teacher cannot read office staff', 't1', 'get', OF, 'DENY');
t('teacher cannot add office staff', 't1', 'create', `schools/${S}/staff/o2`, 'DENY', office);

const SAD = `schools/${S}/staffAttendance/2026-12-13`;
const reg = { date: '2026-12-13', present: { t1: true, o1: true }, markedBy: 'admin1', updatedAt: NOW };
t('admin saves staff attendance', 'admin1', 'update', SAD, 'ALLOW', reg);
t('staff register date must match the day', 'admin1', 'update', SAD, 'DENY', { ...reg, date: '2026-12-14' });
t('staff register must be saved under own name', 'admin1', 'update', SAD, 'DENY', { ...reg, markedBy: 't1' });
t('staff register day must be a real date', 'admin1', 'create', `schools/${S}/staffAttendance/today`, 'DENY', { ...reg, date: 'today' });
t('admin reads staff attendance', 'admin1', 'get', SAD, 'ALLOW');
t('teacher cannot read staff attendance', 't1', 'get', SAD, 'DENY');
t('teacher cannot mark self present', 't1', 'update', SAD, 'DENY', { ...reg, markedBy: 't1' });
t('admin of another school cannot read staff attendance', 'admin2', 'get', SAD, 'DENY');

const SL = `schools/${S}/staffLeave/sl1`;
const sleave = { staffUid: 't1', staffName: 'T1', from: '2027-01-05', to: '2027-01-06', days: 2, reason: 'Family function', status: 'pending', createdAt: NOW, updatedAt: NOW };
t('teacher asks for own leave', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'ALLOW', sleave);
t('teacher cannot ask leave for another teacher', 't2', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, staffUid: 't1' });
t('leave must be under own name', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, staffName: 'Someone' });
t('teacher cannot send an approved leave', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, status: 'approved' });
t('leave cannot end before it starts', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, from: '2027-01-06', to: '2027-01-05' });
t('leave cannot be over 60 days', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, days: 90 });
t('leave needs a reason', 't1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, reason: '' });
t('parent cannot ask for staff leave', 'p1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, staffUid: 'p1' });
t('student cannot ask for staff leave', 's1', 'create', `schools/${S}/staffLeave/sl9`, 'DENY', { ...sleave, staffUid: 's1' });
t('teacher reads own leave', 't1', 'get', SL, 'ALLOW');
t('other teacher cannot read the leave', 't2', 'get', SL, 'DENY');
t('teacher cancels own pending leave', 't1', 'update', SL, 'ALLOW', merged(SL, { status: 'cancelled', updatedAt: NOW }));
t('teacher cannot approve own leave', 't1', 'update', SL, 'DENY', merged(SL, { status: 'approved', decidedBy: 't1', updatedAt: NOW }));
t('teacher cannot change leave dates', 't1', 'update', SL, 'DENY', merged(SL, { status: 'cancelled', to: '2026-12-31', updatedAt: NOW }));
t('admin reads staff leave', 'admin1', 'get', SL, 'ALLOW');
const sdecide = merged(SL, { status: 'approved', decidedBy: 'admin1', decidedByName: 'A', decidedAt: NOW, adminNote: 'Enjoy', updatedAt: NOW });
t('admin approves staff leave', 'admin1', 'update', SL, 'ALLOW', sdecide);
t('admin rejects staff leave', 'admin1', 'update', SL, 'ALLOW', { ...sdecide, status: 'rejected' });
t('admin cannot change leave days when deciding', 'admin1', 'update', SL, 'DENY', { ...sdecide, days: 1 });
t('admin decision must be under own name', 'admin1', 'update', SL, 'DENY', { ...sdecide, decidedBy: 't1' });
t('decided staff leave cannot be decided again', 'admin1', 'update', `schools/${S}/staffLeave/sl2`, 'DENY', merged(`schools/${S}/staffLeave/sl2`, { status: 'rejected', decidedBy: 'admin1' }));
t('teacher cannot cancel decided leave', 't1', 'update', `schools/${S}/staffLeave/sl2`, 'DENY', merged(`schools/${S}/staffLeave/sl2`, { status: 'cancelled' }));
t('admin of another school cannot decide the leave', 'admin2', 'update', SL, 'DENY', { ...sdecide, decidedBy: 'admin2' });
t('teacher cannot delete own leave', 't1', 'delete', SL, 'DENY');

const SAL = `schools/${S}/salaries/t1`;
const salary = { name: 'T1', monthly: 42000, updatedBy: 'admin1', updatedAt: NOW };
t('admin sets a salary', 'admin1', 'update', SAL, 'ALLOW', salary);
t('salary must be a whole number', 'admin1', 'update', SAL, 'DENY', { ...salary, monthly: 42000.5 });
t('salary cannot be below 0', 'admin1', 'update', SAL, 'DENY', { ...salary, monthly: -1 });
t('salary must be set under own name', 'admin1', 'update', SAL, 'DENY', { ...salary, updatedBy: 't1' });
t('admin reads salaries', 'admin1', 'get', SAL, 'ALLOW');
t('teacher cannot read own salary record', 't1', 'get', SAL, 'DENY');
t('teacher cannot raise own salary', 't1', 'update', SAL, 'DENY', { ...salary, monthly: 99000, updatedBy: 't1' });
t('parent cannot read salaries', 'p1', 'get', SAL, 'DENY');
t('admin of another school cannot read salaries', 'admin2', 'get', SAL, 'DENY');

const PAY = (id) => `schools/${S}/salaryPayments/${id}`;
const spay = { staffId: 't1', name: 'T1', month: '2026-12', amount: 42000, paidAt: NOW, recordedBy: 'admin1' };
t('admin marks a salary paid', 'admin1', 'create', PAY('2026-12_t1'), 'ALLOW', spay);
t('salary payment id must match month and person', 'admin1', 'create', PAY('2026-12_t2'), 'DENY', spay);
t('salary payment month must be real', 'admin1', 'create', PAY('Dec_t1'), 'DENY', { ...spay, month: 'Dec' });
t('salary payment must be above 0', 'admin1', 'create', PAY('2026-12_t1'), 'DENY', { ...spay, amount: 0 });
t('salary payment time must be the server time', 'admin1', 'create', PAY('2026-12_t1'), 'DENY', { ...spay, paidAt: '2026-12-01T00:00:00Z' });
t('salary payment must be under own name', 'admin1', 'create', PAY('2026-12_t1'), 'DENY', { ...spay, recordedBy: 't1' });
t('salary payment cannot be edited', 'admin1', 'update', PAY('2026-11_t1'), 'DENY', merged(PAY('2026-11_t1'), { amount: 1 }));
t('admin undoes a mistaken salary payment', 'admin1', 'delete', PAY('2026-11_t1'), 'ALLOW');
t('teacher cannot read salary payments', 't1', 'get', PAY('2026-11_t1'), 'DENY');
t('teacher cannot mark own salary paid', 't1', 'create', PAY('2026-12_t1'), 'DENY', { ...spay, recordedBy: 't1' });


// Production: public forms (error reports, admission enquiries, Cambridge interest) accept only sensible data
const errLog = { message: 'TypeError: x', stack: 'at y', where: 'parent home', role: 'parent', schoolId: S, userEmail: 'p@x.com', createdAt: '2026-12-14T10:00:00Z' };
t('app sends an error report', 'p1', 'create', 'errorLogs/e9', 'ALLOW', errLog);
t('signed-out visitor sends an error report', null, 'create', 'errorLogs/e9', 'ALLOW', { ...errLog, role: 'signed-out', schoolId: null, userEmail: null });
t('error report cannot carry other fields', null, 'create', 'errorLogs/e9', 'DENY', { ...errLog, spam: 'x' });
t('error report message cannot be huge', null, 'create', 'errorLogs/e9', 'DENY', { ...errLog, message: 'x'.repeat(2001) });
t('error reports cannot be read by an admin', 'admin1', 'get', 'errorLogs/e1', 'DENY');
const enq = { parentName: 'Meena', childName: 'Arun', classWanted: 'Class 6', phone: '9876543210', email: '', message: '', createdAt: NOW };
t('visitor sends an admission enquiry', null, 'create', 'admissionEnquiries/q1', 'ALLOW', enq);
t('enquiry needs a phone number', null, 'create', 'admissionEnquiries/q1', 'DENY', { ...enq, phone: '' });
t('enquiry needs the child name', null, 'create', 'admissionEnquiries/q1', 'DENY', { ...enq, childName: '' });
t('enquiry cannot carry other fields', null, 'create', 'admissionEnquiries/q1', 'DENY', { ...enq, status: 'admitted' });
t('enquiry time must be the server time', null, 'create', 'admissionEnquiries/q1', 'DENY', { ...enq, createdAt: '2020-01-01T00:00:00Z' });
t('visitor cannot read enquiries', null, 'get', 'admissionEnquiries/q1', 'DENY');
t('school admin cannot read enquiries', 'admin1', 'get', 'admissionEnquiries/q1', 'DENY');
t('owner reads enquiries', 'owner', 'get', 'admissionEnquiries/q1', 'ALLOW');
t('enquiries cannot be changed', 'owner', 'update', 'admissionEnquiries/q1', 'DENY', enq);
const cam = { program: 'IELTS', name: 'Arun', email: 'a@x.com', phone: '9876543210', createdAt: '2026-12-14T10:00:00Z' };
t('visitor registers Cambridge interest', null, 'create', 'cambridgeInterest/c1', 'ALLOW', cam);
t('Cambridge phone cannot be huge', null, 'create', 'cambridgeInterest/c1', 'DENY', { ...cam, phone: '9'.repeat(50) });

// ---------------------------------------------------------------- run
function token() {
  return execSync('gcloud auth print-access-token', { encoding: 'utf8', shell: true }).trim();
}

async function call(url, body, tok) {
  const res = await fetch(url, {
    method: body ? 'POST' : 'GET',
    headers: { Authorization: `Bearer ${tok}`, 'x-goog-user-project': PROJECT, 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json();
  if (!res.ok) throw new Error(JSON.stringify(json.error || json).slice(0, 800));
  return json;
}

// Owner audit log
t('owner adds an audit entry', 'owner', 'create', 'auditLog/a1', 'ALLOW', { action: 'Edited Asha', schoolId: S, target: 's1', by: 'o@x.com', at: NOW });
t('owner reads the audit log', 'owner', 'get', 'auditLog/a1', 'ALLOW');
t('owner cannot edit an audit entry', 'owner', 'update', 'auditLog/a1', 'DENY', { action: 'x', by: 'o', at: NOW });
t('owner cannot delete an audit entry', 'owner', 'delete', 'auditLog/a1', 'DENY');
t('admin cannot add an audit entry', 'admin1', 'create', 'auditLog/a2', 'DENY', { action: 'x', by: 'a', at: NOW });
t('admin cannot read the audit log', 'admin1', 'get', 'auditLog/a1', 'DENY');
t('student cannot read the audit log', 's1', 'get', 'auditLog/a1', 'DENY');

// Public school list (landing page picker)
db[`schoolDirectory/${S}`] = { name: 'ABC', city: 'Chennai', active: true };
t('signed-out visitor reads the school list', null, 'get', `schoolDirectory/${S}`, 'ALLOW');
t('signed-out visitor cannot add a school to the list', null, 'create', 'schoolDirectory/zzz', 'DENY', { name: 'Fake', city: '', active: true });
t('student cannot edit the school list', 's1', 'update', `schoolDirectory/${S}`, 'DENY', { name: 'Hacked', city: 'Chennai', active: true });
t('owner adds a school to the list', 'owner', 'create', 'schoolDirectory/new1', 'ALLOW', { name: 'New', city: 'X', active: true });
t('admin renames own school in the list', 'admin1', 'update', `schoolDirectory/${S}`, 'ALLOW', { name: 'ABC Renamed', city: 'Chennai', active: true });
t('admin cannot switch own school off in the list', 'admin1', 'update', `schoolDirectory/${S}`, 'DENY', { name: 'ABC', city: 'Chennai', active: false });
t('admin of another school cannot rename', 'admin2', 'update', `schoolDirectory/${S}`, 'DENY', { name: 'Stolen', city: 'Chennai', active: true });

async function main() {
  const tok = token();
  let failed = 0;
  const size = 20;
  for (let i = 0; i < cases.length; i += size) {
    const batch = cases.slice(i, i + size);
    const out = await call(`https://firebaserules.googleapis.com/v1/projects/${PROJECT}:test`, {
      source: { files: [{ name: 'firestore.rules', content: RULES }] },
      testSuite: { testCases: batch.map((c) => c.tc) },
    }, tok);
    const errors = (out.issues || []).filter((x) => x.severity === 'ERROR');
    if (errors.length) throw new Error('Rules do not compile: ' + JSON.stringify(errors));
    out.testResults.forEach((r, j) => {
      const c = batch[j];
      const ok = r.state === 'SUCCESS';
      if (!ok) failed++;
      console.log(`${ok ? 'PASS' : 'FAIL'}  ${c.tc.expectation.padEnd(5)} ${c.name}`);
      if (!ok) console.log('      ' + (r.errors || []).join(' | ') + (r.debugMessages ? ' ' + r.debugMessages.join(' ') : ''));
    });
  }
  console.log(`\n${cases.length - failed} of ${cases.length} passed`);

  if (process.argv.includes('--live')) {
    const rel = await call(`https://firebaserules.googleapis.com/v1/projects/${PROJECT}/releases/cloud.firestore`, null, tok);
    const rs = await call(`https://firebaserules.googleapis.com/v1/${rel.rulesetName}`, null, tok);
    const live = rs.source.files[0].content.replace(/\r\n/g, '\n').trim();
    const same = live === RULES.replace(/\r\n/g, '\n').trim();
    console.log(same ? 'Live rules match firestore.rules' : 'LIVE RULES DIFFER from firestore.rules (run: firebase deploy --only firestore:rules)');
    if (!same) failed++;
  }
  process.exit(failed ? 1 : 0);
}

main().catch((e) => {
  console.error(e.message);
  process.exit(2);
});
