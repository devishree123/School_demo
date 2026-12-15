// Moves student logins to the format with the school code: name.roll.code@students.schoolplatform.app
// (must match AuthService.studentEmail). PINs do not change.
//
//   node migrate_student_logins.js                  lists schools
//   node migrate_student_logins.js <schoolId>       shows what would change
//   node migrate_student_logins.js <schoolId> --apply
//
// Needs: gcloud auth application-default login, and GOOGLE_CLOUD_QUOTA_PROJECT=<project> for Auth.
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();
const auth = getAuth();
const ID_DOMAIN = '@students.schoolplatform.app';
const slug = (s) => String(s).toLowerCase().replace(/[^a-z0-9]/g, '');
const NOCODE = process.argv.includes('--nocode'); // login = name.roll (no school code)
const studentEmail = (name, roll, code) => `${slug(name)}.${slug(roll)}${NOCODE ? '' : '.' + slug(code)}${ID_DOMAIN}`;

(async () => {
  const [schoolId] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
  const apply = process.argv.includes('--apply');
  if (!schoolId) {
    (await db.collection('schools').get()).forEach((d) => console.log(`${d.id}  |  ${d.get('name')}  |  code ${d.get('code')}`));
    return;
  }
  const code = (await db.collection('schools').doc(schoolId).get()).get('code');
  if (!code) throw new Error('That school has no code.');
  const students = await db.collection('users').where('schoolId', '==', schoolId).where('role', '==', 'student').get();
  let changed = 0;
  for (const d of students.docs) {
    const s = d.data();
    const want = studentEmail(s.name, s.rollNo, code);
    let current;
    try {
      current = (await auth.getUser(d.id)).email;
    } catch (e) {
      console.log(`NO LOGIN  ${s.name}`);
      continue;
    }
    if (current === want) {
      console.log(`ok        ${s.name}  ${want}`);
      continue;
    }
    console.log(`${apply ? 'moved' : 'would move'}  ${s.name}  ${current}  ->  ${want}`);
    changed++;
    if (apply) {
      await auth.updateUser(d.id, { email: want });
      await d.ref.set({ email: want }, { merge: true });
      await db.collection('schools').doc(schoolId).collection('members').doc(d.id).set({ email: want }, { merge: true });
    }
  }
  console.log(`\n${changed} to move. School code: ${code}${apply ? '' : '  (nothing saved; add --apply)'}`);
})().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
