// Links every parent to their child(ren) in one school, for data that already exists.
// Same logic as ParentLinkService.linkSchool in lib/services/parent_link_service.dart:
// a student's parentEmail is matched to a parent's login email in the same school.
//
// Setup (once): see seed_students.js (npm install firebase-admin, gcloud auth application-default login)
//
// Run:
//   node link_parents.js                 -> lists the schools and their ids
//   node link_parents.js <schoolId>      -> links that school's parents and students
//
// Safe to run again: it only rewrites the link fields.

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

async function main() {
  const schoolId = process.argv[2];
  if (!schoolId) {
    const snap = await db.collection('schools').get();
    snap.forEach((d) => console.log(`${d.id}  |  ${d.get('name')}  |  code ${d.get('code')}`));
    console.log('\nRun again with the school id:  node link_parents.js <schoolId>');
    return;
  }
  const members = db.collection('schools').doc(schoolId).collection('members');
  const snap = await members.where('role', 'in', ['student', 'parent']).get();

  const parentsByEmail = new Map(); // email -> uid
  const students = [];
  snap.forEach((d) => {
    const m = d.data();
    if (m.role === 'parent') {
      const email = String(m.email || '').trim().toLowerCase();
      if (email) parentsByEmail.set(email, d.id);
    } else {
      students.push(d);
    }
  });

  const writer = db.bulkWriter();
  const children = new Map(); // parent uid -> [{uid, classId}]
  for (const s of students) {
    const m = s.data();
    const classId = String(m.className || '').trim() ? classIdFor(String(m.className), String(m.section || '')) : '';
    const parentUid = parentsByEmail.get(String(m.parentEmail || '').trim().toLowerCase());
    const link = { parentUid: parentUid || FieldValue.delete(), ...(classId ? { classId } : {}) };
    writer.set(db.collection('users').doc(s.id), link, { merge: true });
    writer.set(members.doc(s.id), link, { merge: true });
    if (parentUid) {
      if (!children.has(parentUid)) children.set(parentUid, []);
      children.get(parentUid).push({ uid: s.id, classId, name: m.name });
    } else {
      console.log(`--  ${m.name}: no parent login with email "${m.parentEmail || ''}"`);
    }
  }

  for (const [email, p] of parentsByEmail) {
    const kids = children.get(p) || [];
    const link = {
      schoolId,
      childUids: kids.map((k) => k.uid),
      childUid: kids.length ? kids[0].uid : FieldValue.delete(),
      classId: kids.length && kids[0].classId ? kids[0].classId : FieldValue.delete(),
      classIds: [...new Set(kids.map((k) => k.classId).filter(Boolean))],
      linkedAt: FieldValue.serverTimestamp(),
    };
    writer.set(db.collection('users').doc(p), link, { merge: true });
    writer.set(members.doc(p), link, { merge: true });
    writer.set(db.collection('parents').doc(p), link, { merge: true });
    console.log(kids.length ? `OK  ${email} -> ${kids.map((k) => k.name).join(', ')}` : `--  ${email}: no child found`);
  }

  await writer.close();
  console.log(`\nDone. Linked ${children.size} parents.`);
}

main().catch((e) => {
  console.error('Failed:', e.message);
  process.exit(1);
});
