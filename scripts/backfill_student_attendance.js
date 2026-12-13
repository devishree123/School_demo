// Builds each student's month record (what parents read) from the class attendance already saved.
//   from: schools/{id}/attendance/{classId}_{yyyy-MM-dd}   { present: {uid: true/false} }
//   to:   schools/{id}/studentAttendance/{uid}_{yyyy-MM}   { studentUid, classId, month, days: {"7": "Present"} }
// Same format as AttendanceService.save in lib/services/attendance_service.dart.
//
// Setup (once): see seed_students.js
// Run:
//   node backfill_student_attendance.js                      -> lists the schools and their ids
//   node backfill_student_attendance.js <schoolId>           -> shows what would be written
//   node backfill_student_attendance.js <schoolId> --apply   -> writes it
//
// Safe to run again.

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();

async function main() {
  const [schoolId] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
  const apply = process.argv.includes('--apply');
  if (!schoolId) {
    const snap = await db.collection('schools').get();
    snap.forEach((d) => console.log(`${d.id}  |  ${d.get('name')}  |  code ${d.get('code')}`));
    console.log('\nRun again with the school id:  node backfill_student_attendance.js <schoolId> [--apply]');
    return;
  }
  const school = db.collection('schools').doc(schoolId);
  const att = await school.collection('attendance').get();

  // "{uid}_{yyyy-MM}" -> { studentUid, classId, month, days }
  const records = new Map();
  for (const doc of att.docs.sort((a, b) => a.id.localeCompare(b.id))) {
    const { classId, date, present = {} } = doc.data();
    if (!classId || !/^\d{4}-\d{2}-\d{2}$/.test(date || '')) {
      console.log(`skip ${doc.id}: no classId or date`);
      continue;
    }
    const month = date.slice(0, 7);
    const day = String(parseInt(date.slice(8), 10));
    for (const [uid, here] of Object.entries(present)) {
      const id = `${uid}_${month}`;
      if (!records.has(id)) records.set(id, { studentUid: uid, classId, month, days: {} });
      const r = records.get(id);
      r.classId = classId; // latest class wins
      r.days[day] = here ? 'Present' : 'Absent';
    }
  }

  const writer = apply ? db.bulkWriter() : null;
  for (const [id, r] of records) {
    console.log(`${apply ? 'WROTE' : 'WOULD WRITE'}  ${id}  ${r.classId}  ${JSON.stringify(r.days)}`);
    if (writer) writer.set(school.collection('studentAttendance').doc(id), { ...r, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  }
  if (writer) await writer.close();
  console.log(`\n${att.size} class attendance record(s) -> ${records.size} student month record(s).` +
    (apply ? '' : '  Run with --apply to write them.'));
}

main().catch((e) => {
  console.error('Failed:', e.message);
  process.exit(1);
});
