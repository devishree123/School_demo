/// The school's contact details, shown in the landing page footer, the privacy policy and the terms.
/// Fill these in before launch. A blank value is simply not shown.
class SchoolContact {
  static const name = 'School Platform';
  static const address = '';
  static const phone = '';
  static const email = '';

  /// The person who answers privacy questions and complaints (Grievance Officer).
  static const grievanceOfficer = '';

  /// The city whose courts handle disputes under the terms.
  static const city = '';

  /// When the privacy policy and terms take effect.
  static const effectiveDate = '14 December 2026';

  /// "email or phone" text for the policies, falling back to the school office when blank.
  static String get reachUs {
    final ways = [if (email.isNotEmpty) 'email $email', if (phone.isNotEmpty) 'phone $phone'];
    return ways.isEmpty ? 'contact your school office' : ways.join(' or ');
  }
}
