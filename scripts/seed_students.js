// Adds the 5 sample students and their parents straight into Firebase,
// without opening the app as a school admin.
//
// Setup (once):
//   cd scripts
//   npm install firebase-admin
//   gcloud auth application-default login      (sign in with the Google account that owns the Firebase project)
//
// Run:
//   node seed_students.js                 -> lists the schools and their ids
//   node seed_students.js <schoolId>      -> adds the students and parents to that school
//
// Safe to run again: anyone whose login already exists is updated, not duplicated.

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

initializeApp({ projectId: 'my-school-platform-86c34' });
const auth = getAuth();
const db = getFirestore();

const ID_DOMAIN = '@students.schoolplatform.app';
const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]/g, '');
// Must match AuthService.studentEmail / studentPassword in lib/services/auth_service.dart
const studentEmail = (name, roll, code) => `${slug(name)}.${slug(roll)}.${slug(code)}${ID_DOMAIN}`;
const studentPassword = (pin) => `pin-${pin.trim()}`;

// name, roll, PIN, age, blood group, parent's name, parent's email
const SAMPLES = [
  ['Aarav Sharma', '101', '1111', 13, 'B+', 'Rajesh Sharma', 'rajesh.sharma@example.com'],
  ['Riya Patel', '102', '2222', 13, 'O+', 'Meena Patel', 'meena.patel@example.com'],
  ['Rohan Mehta', '103', '3333', 14, 'A+', 'Suresh Mehta', 'suresh.mehta@example.com'],
  ['Ananya Iyer', '104', '4444', 13, 'AB+', 'Lakshmi Iyer', 'lakshmi.iyer@example.com'],
  ['Karthik Reddy', '105', '5555', 14, 'O-', 'Venkat Reddy', 'venkat.reddy@example.com'],
];

/** Creates the login, or resets its password if it already exists. Returns the uid. */
async function upsertLogin(email, password, displayName) {
  try {
    const u = await auth.getUserByEmail(email);
    await auth.updateUser(u.uid, { password, displayName });
    return u.uid;
  } catch (e) {
    if (e.code !== 'auth/user-not-found') throw e;
    const u = await auth.createUser({ email, password, displayName });
    return u.uid;
  }
}

async function main() {
  const schoolId = process.argv[2];
  if (!schoolId) {
    const snap = await db.collection('schools').get();
    if (snap.empty) console.log('No schools yet. Add one from the owner (super admin) site first.');
    snap.forEach((d) => console.log(`${d.id}  |  ${d.get('name')}  |  code ${d.get('code')}`));
    console.log('\nRun again with the school id:  node seed_students.js <schoolId>');
    return;
  }
  const school = await db.collection('schools').doc(schoolId).get();
  if (!school.exists) throw new Error(`No school with id ${schoolId}`);
  const members = db.collection('schools').doc(schoolId).collection('members');
  const now = FieldValue.serverTimestamp();

  for (const [name, roll, pin, age, blood, parentName, parentEmail] of SAMPLES) {
    // student
    const sEmail = studentEmail(name, roll, school.get('code'));
    const sUid = await upsertLogin(sEmail, studentPassword(pin), name);
    // parent
    const pPassword = `Parent@${roll}`;
    const pUid = await upsertLogin(parentEmail, pPassword, parentName);
    const classId = 'class-8-B'; // must match TimetableService.classIdFor('Class 8', 'B')
    const student = {
      role: 'student', schoolId, name, email: sEmail, hasLogin: true,
      rollNo: roll, className: 'Class 8', section: 'B',
      age, bloodGroup: blood, parentName, parentEmail,
      classId, parentUid: pUid,
    };
    // Parent-child link: see lib/services/parent_link_service.dart
    const link = { childUid: sUid, childUids: [sUid], classId };
    const parent = {
      role: 'parent', schoolId, name: parentName, email: parentEmail, hasLogin: true,
      childName: name, childRollNo: roll, ...link,
    };

    const batch = db.batch();
    batch.set(db.collection('users').doc(sUid), student);
    batch.set(members.doc(sUid), { ...student, createdAt: now });
    batch.set(db.collection('users').doc(pUid), parent);
    batch.set(members.doc(pUid), { ...parent, createdAt: now });
    batch.set(db.collection('parents').doc(pUid), {
      name: parentName, email: parentEmail, // the password is never stored in Firestore
      childName: name, childRollNo: roll, schoolId, ...link, createdAt: now,
    });
    await batch.commit();
    console.log(`OK  ${name} (roll ${roll}, PIN ${pin})   parent ${parentEmail} / ${pPassword}`);
  }
  console.log(`\nDone. Added to school "${school.get('name')}".`);
}

main().catch((e) => {
  console.error('Failed:', e.message);
  process.exit(1);
});
