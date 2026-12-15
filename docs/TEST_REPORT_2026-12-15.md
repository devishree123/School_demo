# Test report, 15 December 2026

Build under test: `main` at the commit that contains this file's parent (all features: bulk import, student login without school code, bus driver, school branding, report exports). Live: https://my-school-platform-86c34.web.app

## Automated results

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` (36 unit/widget tests) | All passed |
| Firestore rules tests (651 cases) | All passed |
| Deployed rules equal `firestore.rules` | Yes |
| Live sites respond (school app, privacy page, owner site) | HTTP 200 |
| GitHub `main` equals deployed build | Yes |

## Live data health (read-only check of the real database)

1 school, 19 people (1 admin, 6 teachers, 6 students, 6 parents). Every person has a Firebase login, a profile and a member record; every student is in their class list and uses the new login format; every parent is linked to a child.

Two data gaps (not code bugs, fix in the admin screens):

1. Teacher `diyashree` has no class assigned.
2. Class 7 B has no subject teachers.

## Access audit with the live rules and the real data

The live rules were evaluated for 7 real users (admin, a teacher with 4 classes, a teacher with no class, two parents, two students) against all 856 real records (5,992 read checks). 17 leak checks, all clear:

- A parent cannot read another family's child, or another class's records.
- A student cannot read other students, other classes, payments of others, quiz answer keys or salaries.
- A teacher with no class reads no class data; no teacher reads salaries or other staff's leave.
- Only the admin reads the activity feed; parents and teachers cannot read error logs or enquiries.

## Not covered (needs a person with a login)

- Clicking through the screens, and the look on a phone-sized window.
- Excel import with a real file, logo upload, report downloads, driver trip on the map.
- The live database has almost no real activity yet (2 attendance days, 1 homework, 2 notifications; no marks, fees, buses or events), so those tools have never run on real data. Use `docs/TEST_CHECKLIST.md`.
- Blaze-only features (Razorpay, file uploads, push notifications, AI tips, PIN reset, backups).
