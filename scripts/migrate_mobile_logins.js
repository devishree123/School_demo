// Moves parents' and teachers' logins to mobile-number logins: username AND password = the 10-digit mobile number.
// The internal email must match AuthService.mobileEmail (lib/services/auth_service.dart).
//
//   node migrate_mobile_logins.js list                      lists every parent and teacher (needs no file)
//   node migrate_mobile_logins.js <numbers.csv>             shows what would change
//   node migrate_mobile_logins.js <numbers.csv> --apply     changes the logins
//
// numbers.csv has two columns, no header needed: current login email, mobile number.   e.g.  meena@school.in,9876543210
// Needs: gcloud auth application-default login, and GOOGLE_CLOUD_QUOTA_PROJECT=<project> for Auth.
const fs = require('fs');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();
const auth = getAuth();
const DOMAIN = { teacher: '@teachers.schoolplatform.app', parent: '@parents.schoolplatform.app' };
const digits = (s) => {
  let d = String(s).replace(/[\s\-()+]/g, '');
  if (d.length === 12 && d.startsWith('91')) d = d.slice(2);
  if (d.length === 11 && d.startsWith('0')) d = d.slice(1);
  return d;
};

(async () => {
  const [arg] = process.argv.slice(2).filter((a) => !a.startsWith('--'));
  const apply = process.argv.includes('--apply');
  const people = [];
  for (const role of ['parent', 'teacher']) {
    (await db.collection('users').where('role', '==', role).get()).forEach((d) => people.push({ id: d.id, ref: d.ref, ...d.data() }));
  }
  if (!arg || arg === 'list') {
    for (const p of people) console.log(`${p.role}\t${p.schoolId}\t${p.name}\t${p.email}`);
    console.log(`\n${people.length} people. Make a numbers.csv with: email,mobile`);
    return;
  }
  const byEmail = new Map(people.map((p) => [String(p.email).toLowerCase(), p]));
  const rows = fs.readFileSync(arg, 'utf8').split(/\r?\n/).map((l) => l.split(',').map((x) => x.trim())).filter((r) => r[0] && r[1]);
  const used = new Set();
  let changed = 0;
  for (const [email, mobileRaw] of rows) {
    const p = byEmail.get(email.toLowerCase());
    const mobile = digits(mobileRaw);
    if (!p) { console.log(`NOT FOUND  ${email}`); continue; }
    if (!/^[6-9]\d{9}$/.test(mobile)) { console.log(`BAD NUMBER ${p.name}  ${mobileRaw}`); continue; }
    const want = mobile + DOMAIN[p.role];
    if (used.has(want)) { console.log(`DUPLICATE  ${p.name}  ${mobile} is used twice`); continue; }
    used.add(want);
    if (String(p.email).toLowerCase() === want) { console.log(`ok         ${p.name}  ${want}`); continue; }
    console.log(`${apply ? 'moved' : 'would move'}  ${p.role}  ${p.name}  ${p.email}  ->  ${mobile}`);
    changed++;
    if (!apply) continue;
    await auth.updateUser(p.id, { email: want, password: mobile });
    await p.ref.set({ email: want, mobile }, { merge: true });
    await db.collection('schools').doc(p.schoolId).collection('members').doc(p.id).set({ email: want, mobile }, { merge: true });
    if (p.role === 'parent') {
      // Children linked to this parent's old email now point to the new one.
      for (const col of [db.collection('users'), db.collection('schools').doc(p.schoolId).collection('members')]) {
        const kids = await col.where('parentEmail', '==', String(p.email).toLowerCase()).get();
        for (const k of kids.docs) await k.ref.set({ parentEmail: want }, { merge: true });
      }
    }
  }
  console.log(`\n${changed} ${apply ? 'moved' : 'to move'}${apply ? '' : '  (nothing saved; add --apply)'}`);
})().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
