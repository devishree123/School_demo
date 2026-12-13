// Teacher setup sync for one school. Same logic as ClassSetupService.syncSchool in
// lib/services/class_setup_service.dart. The class documents decide who teaches what:
//   schools/{id}/classes/{classId}: classTeacherUid, subjects [{subject, teacherUid, teacherName}]
// This script copies that onto every teacher (users + members):
//   classes, subjects, subject, classTeacherOf, teaching [{classId, subject}]
// and rebuilds each class's student list from the students' className + section.
//
// Setup (once): see seed_students.js
// Run:
//   node sync_classes.js                      -> lists the schools and their ids
//   node sync_classes.js <schoolId>           -> shows what would change (changes nothing)
//   node sync_classes.js <schoolId> --apply   -> saves it
//
// Safe to run again.

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();

// "Class 8" + "B" -> "class-8-B". Must match TimetableService.classIdFor.
function classIdFor(className, section) {
  const number = className.replace(/[^0-9]/g, '');
  const name = number || className.trim().toLowerCase().replace(/[^a-z0-9]+/g, '-');
  return `class-${name}-${section.trim().toUpperCase()}`;
}
const rollNum = (r) => parseInt(r, 10) || 0;
const same = (a, b) => JSON.stringify(a ?? null) === JSON.stringify(b ?? null);

async function main() {
  const [schoolId] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
  const apply = process.argv.includes('--apply');
  if (!schoolId) {
    const snap = await db.collection('schools').get();
    snap.forEach((d) => console.log(`${d.id}  |  ${d.get('name')}  |  code ${d.get('code')}`));
    console.log('\nRun again with the school id:  node sync_classes.js <schoolId> [--apply]');
    return;
  }
  const school = db.collection('schools').doc(schoolId);
  const members = school.collection('members');
  const people = await members.where('role', 'in', ['teacher', 'student']).get();
  const teachers = new Map();
  const byClass = new Map();
  const label = new Map();
  people.forEach((d) => {
    const m = d.data();
    if (m.role === 'teacher') return void teachers.set(d.id, m);
    const className = String(m.className || '').trim();
    if (!className) return;
    const section = String(m.section || '').trim();
    const id = classIdFor(className, section);
    label.set(id, [className, section.toUpperCase()]);
    if (!byClass.has(id)) byClass.set(id, []);
    byClass.get(id).push({ uid: d.id, name: String(m.name || ''), rollNo: String(m.rollNo || '') });
  });

  const classDocs = new Map();
  (await school.collection('classes').get()).forEach((d) => classDocs.set(d.id, d.data()));

  const writer = apply ? db.bulkWriter() : null;
  const ids = new Set([...classDocs.keys(), ...byClass.keys()]);
  for (const id of [...ids].sort()) {
    const existing = classDocs.get(id);
    const students = (byClass.get(id) || []).sort((a, b) => rollNum(a.rollNo) - rollNum(b.rollNo));
    const subjects = (existing?.subjects || []).map((s) => ({ ...s, teacherName: teachers.get(s.teacherUid)?.name ?? s.teacherName ?? '' }));
    const inCharge = String(existing?.classTeacherUid || '');
    const update = {
      schoolId,
      students,
      studentUids: students.map((s) => s.uid),
      subjects,
      classTeacherUid: inCharge,
      classTeacherName: inCharge ? (teachers.get(inCharge)?.name ?? existing?.classTeacherName ?? '') : '',
    };
    if (!existing) [update.className, update.section] = label.get(id);
    const changed = !existing || Object.keys(update).some((k) => !same(update[k], existing[k]));
    console.log(`${!existing ? 'NEW CLASS' : changed ? 'UPDATE   ' : 'ok       '}  ${id}  ` +
      `${students.length} students, ${subjects.length} subjects, in-charge: ${update.classTeacherName || '(none)'}`);
    if (writer && changed) writer.set(school.collection('classes').doc(id), { ...update, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    classDocs.set(id, { ...existing, ...update });
  }

  console.log('');
  for (const [uid, t] of teachers) {
    const teaching = [];
    const inCharge = [];
    for (const [cid, c] of classDocs) {
      for (const s of c.subjects || []) if (s.teacherUid === uid) teaching.push({ classId: cid, subject: String(s.subject) });
      if (c.classTeacherUid === uid) inCharge.push(cid);
    }
    inCharge.sort();
    const classes = [...new Set([...teaching.map((x) => x.classId), ...inCharge])].sort();
    const subjects = [...new Set(teaching.map((x) => x.subject))].sort();
    const data = { classes, subjects, subject: subjects[0] || '', classTeacherOf: inCharge[0] || '', classTeacherOfAll: inCharge, teaching };
    const changed = Object.keys(data).some((k) => !same(data[k], t[k]));
    console.log(`${!classes.length ? 'NO CLASS ' : changed ? 'UPDATE   ' : 'ok       '}  ${t.name}: ` +
      `${subjects.join(', ') || '(no subject)'} | ${classes.join(', ') || '(no class)'} | in-charge: ${inCharge.join(', ') || '-'}`);
    if (writer && changed) {
      writer.set(db.collection('users').doc(uid), data, { merge: true });
      writer.set(members.doc(uid), data, { merge: true });
    }
  }

  if (writer) await writer.close();
  console.log(apply ? '\nSaved.' : '\nNothing saved. Run again with --apply to save.');
}

main().catch((e) => {
  console.error('Failed:', e.message);
  process.exit(1);
});
