// Removes any stored password or PIN from the database. Passwords belong only in
// Firebase Authentication; Firestore rules now refuse documents that contain them.
//
// Looks in: parents/*, users/*, schools/*/members/*
//
// Setup (once): see seed_students.js
// Run:   node remove_passwords.js            -> shows what would be removed (changes nothing)
//        node remove_passwords.js --apply    -> removes it
//
// Safe to run again.

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp({ projectId: 'my-school-platform-86c34' });
const db = getFirestore();
const FIELDS = ['password', 'pin'];

async function main() {
  const apply = process.argv.includes('--apply');
  const sources = [
    ['parents', await db.collection('parents').get()],
    ['users', await db.collection('users').get()],
    ['members', await db.collectionGroup('members').get()],
  ];
  const writer = db.bulkWriter();
  let found = 0;
  for (const [label, snap] of sources) {
    for (const doc of snap.docs) {
      const present = FIELDS.filter((f) => doc.get(f) !== undefined);
      if (!present.length) continue;
      found++;
      console.log(`${apply ? 'REMOVED' : 'FOUND  '}  ${label}/${doc.id}  (${present.join(', ')})  ${doc.get('email') || ''}`);
      if (apply) writer.update(doc.ref, Object.fromEntries(present.map((f) => [f, FieldValue.delete()])));
    }
  }
  await writer.close();
  console.log(`\n${found} document(s) ${apply ? 'cleaned' : 'hold a password or PIN'}.` +
    (apply || !found ? '' : '  Run with --apply to remove them.'));
}

main().catch((e) => {
  console.error('Failed:', e.message);
  process.exit(1);
});
