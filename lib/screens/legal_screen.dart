import 'package:flutter/material.dart';

import '../legal/school_contact.dart';
import '../theme.dart';

/// One section of a policy: a heading and its paragraphs ("• " starts a bullet).
typedef _Section = (String, List<String>);

final String _who = SchoolContact.name;

String get _contactBlock {
  final lines = [
    if (SchoolContact.grievanceOfficer.isNotEmpty) 'Grievance Officer: ${SchoolContact.grievanceOfficer}',
    if (SchoolContact.address.isNotEmpty) 'Address: ${SchoolContact.address}',
    if (SchoolContact.phone.isNotEmpty) 'Phone: ${SchoolContact.phone}',
    if (SchoolContact.email.isNotEmpty) 'Email: ${SchoolContact.email}',
  ];
  return lines.isEmpty ? 'Please contact your school office. They will pass your request to the person responsible.' : lines.join('\n');
}

List<_Section> get _privacy => [
      (
        'About this policy',
        [
          '$_who is the app your school uses for attendance, homework, marks, timetables, messages, fees and the school bus. '
              'This policy explains what information the app keeps, why, who can see it, and the choices you have.',
          'Your school decides who gets a login and what is entered about each student. The school is responsible for that information; '
              'we run the app for the school and use the information only to provide the app to it.',
          'We follow the Digital Personal Data Protection Act, 2023 and the Information Technology Act, 2000 of India.',
        ],
      ),
      (
        'What we keep',
        [
          '• Students: name, roll number, class and section, age and blood group if the school enters them, attendance, homework and whether it is done, '
              'marks and report cards, online test answers and scores, focus-timer minutes, badges, and the parent linked to them.',
          '• Parents: name, email address, and which children are linked to them.',
          '• Teachers and staff: name, email address, phone if entered, classes and subjects taught, staff attendance, leave requests and, for the school admin only, salary records.',
          '• Things you write in the app: messages, leave requests, meeting bookings, reviews and feedback.',
          '• Fees: the fees set by the school and the payments recorded by the school office. We never see or keep card or bank details.',
          '• Bus: while a teacher or staff member has started a bus trip, their phone shares its location so parents of children on that bus can see where the bus is. '
              'Sharing stops when the trip is stopped. We never collect the location of parents or students.',
          '• Activity and errors: a record of actions in the app (for example "Posted homework") that only the school admin and the app owner can read, and reports of app errors '
              '(the error message, your role and email) that only the app owner can read, so problems can be fixed.',
          '• Admission enquiries: the name, child\'s name, class wanted, phone, email and message you send from the website.',
        ],
      ),
      (
        'What we do not keep',
        [
          '• Passwords and student PINs are handled by Google Firebase sign-in. They are never stored in the school database and nobody at the school can read them.',
          '• Pictures you choose on the parent home page stay on your own device. They are not uploaded.',
          '• We do not use advertising, ad cookies, or tracking or analytics tools, and we do not sell or rent anyone\'s information.',
        ],
      ),
      (
        'Children',
        [
          'Most students are under 18. The school is responsible for getting the consent of a student\'s parent or guardian before entering the student\'s information. '
              'If you are a parent and did not give consent, please contact the school office.',
          'We do not track children\'s behaviour, build profiles of them for advertising, or show them advertisements. '
              'Study tips, badges and progress are worked out only from the child\'s own school records, to help their learning.',
        ],
      ),
      (
        'Why we use it',
        [
          '• To run the school day: attendance, homework, marks, timetables, events, exams and online tests.',
          '• To keep parents informed about their own child, and to let parents, students and teachers message each other.',
          '• To handle leave, meetings, fees and the school bus.',
          '• To keep the app safe, find and fix errors, and stop misuse.',
          'We use information only for these purposes. If we ever need it for something new, we will ask first.',
        ],
      ),
      (
        'Who can see what',
        [
          'Access is controlled by security rules checked on our servers for every request, not only in the app:',
          '• A parent sees only their own linked children.',
          '• A student sees only their own records and their own class\'s timetable, homework, events and tests.',
          '• A teacher sees the students of the classes they teach. A teacher sees students\' feedback about them only after the admin approves it, and without the student\'s name.',
          '• The school admin manages their own school only. Salary records are visible only to the school admin.',
          '• Nobody from one school can see another school\'s information.',
        ],
      ),
      (
        'Service providers we use',
        [
          '• Google Firebase (Google LLC) stores the information and handles sign-in. The data is kept in Google\'s Mumbai, India data centre.',
          '• OpenStreetMap supplies the map pictures on the bus page. Your device fetches them directly, so OpenStreetMap sees your internet address, as with any website.',
          '• Open-Meteo supplies the weather card. Only the school\'s city name is sent.',
          '• Firebase Storage (Google) will keep homework files and event photos when the school turns file uploads on, in the same way as the rest of the data.',
          '• Razorpay will process online fee payments when the school turns them on. Card and bank details go only to Razorpay, under Razorpay\'s own privacy policy.',
          'These providers may use the information only to provide their service.',
        ],
      ),
      (
        'How long we keep it',
        [
          'Information is kept while the student is enrolled or the staff member works at the school, and for as long as the school needs it for its records or as the law requires. '
              'When the school removes a person, their profile is deleted and they can no longer use the app. Error reports and admission enquiries are deleted when no longer needed.',
        ],
      ),
      (
        'Keeping it safe',
        [
          'All information travels over encrypted connections (HTTPS) and is stored encrypted by Google. Every request is checked against strict access rules, '
              'which are tested automatically. No system is perfectly secure; if we learn of a breach that affects you, we will tell the school and the Data Protection Board of India as the law requires.',
        ],
      ),
      (
        'Your rights',
        [
          'You, or a parent for a child, may ask to:',
          '• see the information kept about you or your child;',
          '• correct anything that is wrong or out of date;',
          '• delete information that is no longer needed, or withdraw consent (some school records must be kept by law, and some features stop working without them);',
          '• name someone to act for you if you cannot;',
          '• complain about how your information is handled.',
          'To do any of these, ${SchoolContact.reachUs}. We will reply within 30 days. If you are not satisfied, you may complain to the Data Protection Board of India.',
        ],
      ),
      (
        'Sign-in on this device',
        [
          'To keep you signed in, Firebase stores a sign-in token in your browser or phone. It is not used for anything else. Signing out removes it.',
        ],
      ),
      (
        'Changes to this policy',
        [
          'If we change this policy, we will update the date below, and the school will let parents, students and staff know. Important changes will be told to the school before they apply.',
        ],
      ),
      ('Contact', [_contactBlock]),
    ];

List<_Section> get _terms => [
      (
        'Agreeing to these terms',
        [
          'These terms apply to everyone who uses $_who: parents, students, teachers, school staff and visitors to the website. '
              'By signing in or using the website you agree to them. A parent or guardian agrees on behalf of a child under 18.',
        ],
      ),
      (
        'Who can use the app',
        [
          'Logins are created only by your school. Use the app only for your own school activities and, as a parent, only for your own children.',
        ],
      ),
      (
        'Your login',
        [
          '• Keep your password or PIN secret. Do not share your login or use someone else\'s.',
          '• Tell the school office straight away if you think someone else has used your login.',
          '• You are responsible for what is done with your login.',
        ],
      ),
      (
        'Using the app properly',
        [
          'Do not:',
          '• write anything abusive, threatening, false or unkind in messages, reviews or leave requests;',
          '• share other people\'s information, screenshots of their records, or messages, outside the app without their permission;',
          '• try to see information you are not allowed to see, or to get around the app\'s security;',
          '• cheat in online tests, for example by sharing answers;',
          '• use the app to advertise, send spam, or break any law.',
          'The school may remove content and suspend a login that breaks these rules, and school discipline rules also apply.',
        ],
      ),
      (
        'Reviews and feedback',
        [
          'Students\' reviews of teachers are checked by the school admin before a teacher sees them, and teachers never see who wrote them. '
              'Reviews should be honest, fair and polite. The school may reject or remove any review.',
        ],
      ),
      (
        'School information',
        [
          'Attendance, marks, report cards, timetables, events and fees are entered by the school. If something looks wrong, contact your teacher or the school office; '
              'the school\'s official records decide any disagreement.',
        ],
      ),
      (
        'Fees and payments',
        [
          'Fees are set by the school. Until online payment is turned on, pay at the school office, which records the payment in the app. '
              'When online payment is available, it is processed by Razorpay under its terms; refunds follow the school\'s fee policy.',
        ],
      ),
      (
        'School bus location',
        [
          'The bus location comes from the phone of the staff member on the bus and may be delayed or inaccurate, for example where the signal is weak. '
              'Use it as a guide only, and follow the school\'s instructions for pick-up and drop-off.',
        ],
      ),
      (
        'Availability',
        [
          'We work to keep the app available and correct, but it may sometimes be unavailable for maintenance or reasons beyond our control. '
              'For anything urgent, contact the school office directly.',
        ],
      ),
      (
        'Liability',
        [
          'The app is provided to help the school, parents and students. As far as the law allows, we are not responsible for losses caused by the app being unavailable, '
              'by information entered wrongly by a user, or by a user misusing the app. Nothing in these terms limits rights you have under Indian law that cannot be limited.',
        ],
      ),
      (
        'Ending use',
        [
          'Your login ends when the school removes it, for example when a student leaves or a staff member stops working at the school. '
              'Your information is then handled as the privacy policy describes.',
        ],
      ),
      (
        'Law and disputes',
        [
          'These terms are governed by the laws of India. Any dispute will be handled by the courts${SchoolContact.city.isEmpty ? ' of the city where the school is located' : ' at ${SchoolContact.city}'}.',
        ],
      ),
      (
        'Changes to these terms',
        [
          'If we change these terms, we will update the date below, and the school will let users know. Continuing to use the app after a change means you accept it.',
        ],
      ),
      ('Contact', [_contactBlock]),
    ];

/// The privacy policy or the terms of use, as a page anyone can open (no login needed).
class LegalScreen extends StatelessWidget {
  const LegalScreen.privacy({super.key}) : terms = false;
  const LegalScreen.terms({super.key}) : terms = true;

  final bool terms;

  @override
  Widget build(BuildContext context) {
    final title = terms ? 'Terms of use' : 'Privacy policy';
    final sections = terms ? _terms : _privacy;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              children: [
                Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.navy)),
                const SizedBox(height: 4),
                Text('$_who · Effective ${SchoolContact.effectiveDate}', style: const TextStyle(color: AppColors.muted)),
                for (final (heading, paras) in sections) ...[
                  const SizedBox(height: 22),
                  Text(heading, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const SizedBox(height: 6),
                  for (final p in paras)
                    Padding(
                      padding: EdgeInsets.only(bottom: 8, left: p.startsWith('• ') ? 8 : 0),
                      child: Text(p, style: const TextStyle(fontSize: 15, height: 1.5, color: AppColors.navy)),
                    ),
                ],
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pushReplacement(
                          context, MaterialPageRoute(builder: (_) => terms ? const LegalScreen.privacy() : const LegalScreen.terms())),
                      child: Text(terms ? 'Read the privacy policy' : 'Read the terms of use'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Privacy policy · Terms of use" links, for login pages and footers.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color ?? AppColors.muted, fontSize: 13, decoration: TextDecoration.underline, decorationColor: color ?? AppColors.muted);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      children: [
        InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen.privacy())),
          child: Text('Privacy policy', style: style),
        ),
        InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen.terms())),
          child: Text('Terms of use', style: style),
        ),
      ],
    );
  }
}
