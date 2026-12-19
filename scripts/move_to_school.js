// Moves logins (by their current login email) to another school: users/{uid}.schoolId and the members record.
//   node move_to_school.js <targetSchoolId> email1 email2 ...        (shows what would change)
//   node move_to_school.js <targetSchoolId> email1 email2 ... --apply
// Needs: gcloud auth application-default login, and GOOGLE_CLOUD_QUOTA_PROJECT=<project>.
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();
(async () => {
  const apply = process.argv.includes('--apply');
  const [target, ...emails] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
  const to = db.collection('schools').doc(target);
  if (!(await to.get()).exists) throw new Error('No such school.');
  for (const email of emails) {
    const q = await db.collection('users').where('email', '==', email.toLowerCase()).get();
    if (q.empty) { console.log(`NOT FOUND  ${email}`); continue; }
    const u = q.docs[0];
    const d = u.data();
    console.log(`${apply ? 'moved' : 'would move'}  ${d.role}  ${d.name}  ${d.schoolId} -> ${target}`);
    if (!apply || d.schoolId === target) continue;
    await u.ref.set({ schoolId: target }, { merge: true });
    const old = db.collection('schools').doc(d.schoolId).collection('members').doc(u.id);
    await to.collection('members').doc(u.id).set({ ...d, schoolId: target });
    await old.delete();
  }
  process.exit(0);
})().catch((e) => { console.log('ERR', e.message); process.exit(1); });
