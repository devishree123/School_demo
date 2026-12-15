# School app: full test checklist

Live site: https://my-school-platform-86c34.web.app  ·  Owner site: https://schoolsuperadmin.web.app

How to use: open each role in its **own browser window** (or a private window) so you can be signed in as several people at once.
Tick a box when it works. If something fails, write down **what you clicked and what you saw** and send it to the developer.

Legend: `[ ]` not tested · `[x]` passed · `[!]` failed (add a note) · **BLOCKED** = needs the Blaze plan, not testable yet.

Automated checks (already run by the developer, repeat before every release):

- [ ] `flutter analyze` shows no issues
- [ ] `flutter test` passes
- [ ] `node scripts/rules_test.js --live` passes and says "Live rules match firestore.rules"
- [ ] `bash scripts/deploy_web.sh` deploys both sites
- [ ] GitHub `main` is at the same commit as the deployed build (`git log -1`)

---

## 0. Everyone

- [ ] Start page shows the role tiles: Parent, Student, Teacher, Bus driver, School admin
- [ ] Privacy policy and Terms pages open from the login screen
- [ ] Wrong password shows a clear message (not a crash)
- [ ] An account of one role is refused on another role's login ("This login is a Teacher login, not Parent")
- [ ] Sign out returns to the start page; the back button does not re-open the app
- [ ] Pages work on a phone-sized browser window (no overlapping text, menu opens)
- [ ] A suspended school's users are refused ("school suspended")

## 1. Owner (super admin) — owner site

- [ ] Sign in on https://schoolsuperadmin.web.app (a school admin login is refused here)
- [ ] Add a school: name, city, address, phone, email, **logo**, plan, student limit, admin name/email/password
- [ ] The new school appears in the list with its logo and a code such as `ABC639`
- [ ] Open a school: see user counts per app; edit icon changes name and logo
- [ ] Switch a school off and on (users of an off school cannot sign in)
- [ ] Admission enquiries, Cambridge registrations, Activity (all schools) and App errors pages open
- [ ] The new school's admin can sign in on the public site

## 2. School admin

**Home**
- [ ] "Set up your school" checklist shows (logo, classes, teachers, students, parents) and ticks off as done
- [ ] Live numbers: students, staff present, pending leave

**School profile**
- [ ] Upload a logo, change name/phone/address, Save → logo and name show in the header of every app

**People & logins**
- [ ] **Mandatory details:** a student cannot be saved without class, section, parent's name and parent's email (age and blood group are optional)
- [ ] **Mandatory details:** a teacher cannot be saved without choosing a class and typing a subject; a subject already taught in that class is refused; "Class teacher" tick makes them the in-charge
- [ ] **Mandatory details:** a teacher cannot be added until a class exists (message says add a class first)
- [ ] **Mandatory details:** a parent cannot be saved without choosing their child; a child that already has a parent login is refused
- [ ] After adding a teacher, the teacher's app shows the class; after adding a parent, the parent's app shows the child
- [ ] Add a **bus driver** (email + temporary password)
- [ ] **Excel import** for students, teachers, parents and drivers: download template → fill → import → problems shown per row → download the sign-in sheet
- [ ] Import: a student row missing class/section/parent is refused; a teacher row needs class, section and subject (class must exist); a parent row needs the child's name and roll number of an existing student
- [ ] **Needs attention** card on the admin home lists teachers with no class, classes with no class teacher or subject teachers, students missing class/parent details, students whose parent has no login, parents with no child; it disappears when all are fixed
- [ ] Importing the same file again skips people already added
- [ ] Parent is linked to the child automatically (parent email matches)
- [ ] Edit and remove a person

**Students**
- [ ] Class-wise counts; open a class to see its students

**Classes & teachers**
- [ ] Create a class and section; assign a class teacher (a teacher can be in charge of several classes)
- [ ] Assign subject teachers; the teacher sees the class in My classes

**Staff / Staff attendance / Leave approvals / Payroll**
- [ ] Add staff (non-teaching) and mark staff attendance for today
- [ ] A teacher's leave request appears; approve and reject; the teacher is told
- [ ] Payroll opens only after re-typing the admin password; save a salary

**Reviews / Activity**
- [ ] Student reviews and teacher reviews can be read; Activity feed lists recent actions

**Events & exams**
- [ ] Add an event or exam; teachers, students and parents see it

**Fees**
- [ ] Add a whole-school fee and a class fee
- [ ] Record a cash/cheque/bank/UPI payment; the parent is notified and sees "Paid"
- [ ] Undo a wrongly recorded payment

**Buses**
- [ ] Add a bus: number, route, driver name/phone, **who shares location (driver or teacher)**, riders
- [ ] Edit and delete a bus

**Reports**
- [ ] Fees report: Excel and PDF (summary + every student, Paid/Due/Overdue)
- [ ] Attendance report: pick a class and month, Excel and PDF
- [ ] Report cards: pick a class and a term, Excel and PDF (one page per student)
- [ ] Message appears if the class has no students

## 3. Teacher

- [ ] Home shows the teacher's classes; **My classes** lists students
- [ ] **Class attendance**: mark present/absent, save; parent of an absent child is notified; approved leave shows as Leave
- [ ] **Homework**: post to a class; parents/students see it; delete it
- [ ] **Marks**: create a test (subject, term, max marks), enter marks (cannot exceed max; absent allowed), publish → parents see it
- [ ] **Timetable**: add and edit periods for classes they are in charge of; clashes are refused
- [ ] **Messages**: chat with a parent; replies arrive; a student's message arrives in the parent's thread
- [ ] **Student reviews / Feedback from students**: read reviews, add feedback
- [ ] **Leave requests**: approve/reject a parent's leave request for the child
- [ ] **My leave**: ask for leave; shows pending/approved
- [ ] **Meetings**: create slots; see parent bookings
- [ ] **Alerts**: notifications list, mark read
- [ ] **Events & exams**: see school events
- [ ] **Bus trip**: shown only if set as a bus's attendant; Start/End trip shares location
- [ ] **Online tests**: create a multiple-choice test, close/open results, see scores
- [ ] A teacher cannot open another teacher's class data (try with a second teacher)

## 4. Student (sign in with **name + roll number + PIN**, no school code)

- [ ] Sign in with the exact name, roll number and PIN; wrong PIN is refused
- [ ] **Home**, **Classes** (own class only)
- [ ] **Homework**: see and mark done
- [ ] **My marks**: only published marks
- [ ] **Timetable**, **Attendance** (own only), **Events & exams**
- [ ] **Focus & badges**: run a focus session; the parent and teacher see focus time
- [ ] **Study tips**: tips from fixed rules (real AI tips are BLOCKED)
- [ ] **Review**: rate a teacher
- [ ] **Tests**: take an online test once; score shows only when the teacher opens results
- [ ] **Alerts**, **Messages** (message a teacher in the parent's conversation)
- [ ] School name and logo in the header
- [ ] Cannot see another student's data

## 5. Parent (email + password)

- [ ] Sign in; the linked child's name and class show
- [ ] **Home** with weather card; **Notifications**
- [ ] **Attendance**: monthly calendar with Present/Absent/Leave
- [ ] **Homework** for the child's class
- [ ] **Report card**: terms, subject totals, grades; **Download PDF** works
- [ ] **Student profile**
- [ ] **Online payment**: fees list shows Paid/Due; paying online is BLOCKED (needs Blaze + Razorpay)
- [ ] **Teachers**, **Events**, **Exam planner**
- [ ] **Message teacher**: send and receive
- [ ] **Request leave** for the child → teacher sees it
- [ ] **Book meeting** with a teacher
- [ ] **Timetable**
- [ ] **Bus tracking**: map shows the bus live while a trip is running; "Not running" otherwise
- [ ] **Progress**: test scores and focus time
- [ ] **Teacher reviews**
- [ ] A parent with two children can switch between them
- [ ] A parent cannot see another family's child

## 6. Bus driver

- [ ] Admin created the driver and assigned them to a bus
- [ ] Driver signs in with the **Bus driver** tile; sees the school name/logo
- [ ] "No bus assigned" message if none
- [ ] Start trip → browser asks for location → map shows the bus; End trip stops it
- [ ] Parent of a rider sees the bus move; a parent of a non-rider does not
- [ ] Page must stay open during the trip (web limit; fixed by the Android app later)

## 7. Across apps (the connections)

- [ ] Admin adds a student → appears in the class list, the teacher's class and the parent's app
- [ ] Teacher marks absent → parent gets an alert
- [ ] Teacher publishes marks → parent report card, student My marks, admin report card export all show them
- [ ] Admin records a fee payment → parent's fee shows Paid, fees report shows Paid
- [ ] Parent requests leave → teacher approves → attendance shows Leave
- [ ] Student focus session → parent Progress and teacher view show it
- [ ] Logo change by admin → visible in every app after refresh
- [ ] A change in one app shows in the others without reloading (live updates)

## 8. Blocked until the Blaze plan is on

- [ ] **BLOCKED** Razorpay online fee payment
- [ ] **BLOCKED** Homework files and event photos (Firebase Storage)
- [ ] **BLOCKED** Phone push notifications
- [ ] **BLOCKED** Real AI study tips
- [ ] **BLOCKED** Admin resets a student's PIN
- [ ] **BLOCKED** Daily backups

## 9. Before going to a real school

- [ ] Contact details and grievance officer filled in `lib/legal/school_contact.dart`
- [ ] Lawyer has reviewed the privacy policy and terms
- [ ] Parent consent form ready
- [ ] The admin home "Needs attention" card is empty (every teacher has a class, every class has a class teacher and subject teachers, every student has a parent)
- [ ] Android app built and tested on a real phone
