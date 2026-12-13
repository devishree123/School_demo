import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/admin_home.dart';
import 'screens/landing_screen.dart';
import 'screens/login_screen.dart';
import 'screens/parent_home.dart';
import 'screens/student_home.dart';
import 'screens/super_admin.dart';
import 'screens/teacher_home.dart';
import 'services/auth_service.dart';
import 'services/error_log.dart';
import 'theme.dart';
import 'widgets/tilt_card.dart';

/// True only for the private owner build: flutter build web --dart-define=OWNER=true
const bool isOwnerSite = bool.fromEnvironment('OWNER');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!firebaseConfigured) {
    // Built without --dart-define-from-file=firebase.env.json: say so instead of failing silently.
    runApp(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('This build has no Firebase keys. Build with --dart-define-from-file=firebase.env.json.',
                textAlign: TextAlign.center),
          ),
        ),
      ),
    ));
    return;
  }
  await Firebase.initializeApp(options: firebaseOptions);
  ErrorLog.install();
  runApp(const SchoolApp());
}

class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'School Platform',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Use the full width on laptops and desktops, capped so content stays readable.
      builder: (context, child) => Container(
        color: AppColors.bgLight,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1600),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(child: child ?? const SizedBox.shrink()),
                const _SignOutChip(),
              ],
            ),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// Small "Sign out" button shown at the bottom left whenever someone is signed in.
class _SignOutChip extends StatelessWidget {
  const _SignOutChip();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authChanges,
      builder: (context, snap) {
        if (snap.data == null) return const SizedBox.shrink();
        final name = AuthService.profile?.role == Roles.superAdmin ? 'Super admin' : AuthService.profile?.name;
        return Positioned(
          left: 10,
          bottom: 10,
          child: Material(
            color: Colors.white,
            elevation: 3,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: AuthService.signOut,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.logout_rounded, size: 16, color: AppColors.navy),
                    const SizedBox(width: 6),
                    Text(
                      name == null || name.isEmpty ? 'Sign out' : 'Sign out · $name',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.navy),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shows the role cards when nobody is signed in, and the right app once someone is.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authChanges,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) {
          AuthService.profile = null;
          return isOwnerSite ? LoginScreen(role: Roles.superAdmin) : const LandingScreen();
        }
        return _ProfileLoader(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _ProfileLoader extends StatefulWidget {
  const _ProfileLoader({super.key, required this.user});
  final User user;

  @override
  State<_ProfileLoader> createState() => _ProfileLoaderState();
}

class _ProfileLoaderState extends State<_ProfileLoader> {
  late final Future<Profile?> _future = AuthService.loadProfile(widget.user);

  Widget _problem(String message) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline, size: 48, color: AppColors.gold),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: AuthService.signOut, child: const Text('Back to start')),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Profile?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          final e = snap.error;
          return _problem(e is SchoolSuspended ? e.toString() : AuthService.friendly(e!));
        }
        final p = snap.data;
        if (p == null) return _problem('This login is not set up yet. Please contact your school.');
        // The owner site only admits the super admin; the public site never does.
        if ((p.role == Roles.superAdmin) != isOwnerSite) {
          return _problem('This login is not set up yet. Please contact your school.');
        }
        switch (p.role) {
          case Roles.superAdmin:
            return const SuperAdminScreen();
          case Roles.schoolAdmin:
            return const AdminHome();
          case Roles.teacher:
            return const TeacherHome();
          case Roles.student:
            return const StudentHome();
          case Roles.parent:
            return const ParentHome();
        }
        return _problem('Unknown account type.');
      },
    );
  }
}

// ---- Indian-style home screen (old version kept below as _OldRoleSelectScreen) ----
const _saffron = Color(0xFFFF9933);
const _indiaGreen = Color(0xFF138808);
const _deepBlue = Color(0xFF1A237E);
const _cream = Color(0xFFFFF8EE);

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final roles = <_Role>[
      _Role(Roles.parent, 'Parent', 'Attendance, homework, fees in ₹, report card', Icons.family_restroom, _saffron, hindi: 'अभिभावक'),
      _Role(Roles.student, 'Student', 'Classroom, tests, reviews, timetable', Icons.school, _deepBlue, hindi: 'विद्यार्थी'),
      _Role(Roles.teacher, 'Teacher', 'Attendance, homework, marks, messages', Icons.co_present, _indiaGreen, hindi: 'शिक्षक'),
      _Role(Roles.schoolAdmin, 'School admin', 'Staff, leave, payroll, reviews', Icons.badge, const Color(0xFF8E2424), hindi: 'प्रशासक'),
    ];

    return Scaffold(
      backgroundColor: _cream,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Tricolour strip
            SizedBox(
              height: 6,
              child: Row(children: [
                Expanded(child: Container(color: _saffron)),
                Expanded(child: Container(color: Colors.white)),
                Expanded(child: Container(color: _indiaGreen)),
              ]),
            ),
            // Top bar
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _deepBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: _saffron, width: 3),
                    ),
                    child: const Icon(Icons.account_balance, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('School Platform', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _deepBlue)),
                        Text('विद्या ददाति विनयम्', style: TextStyle(fontSize: 12, color: Color(0xFF8E2424), fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Hero banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 56),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF0D1457), _deepBlue, Color(0xFF3949AB)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: _saffron, borderRadius: BorderRadius.circular(20)),
                        child: const Text('स्वागतम् · WELCOME', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.white, letterSpacing: 1)),
                      ),
                      const SizedBox(height: 18),
                      const Text('Learning today,\nleading tomorrow.', style: TextStyle(color: Colors.white, fontSize: 40, height: 1.15, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 14),
                      Text('One school app for students, parents, teachers and management. Choose your portal below to sign in.',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16, height: 1.4)),
                      const SizedBox(height: 22),
                      const Wrap(spacing: 10, runSpacing: 8, children: [
                        _HeroChip('CBSE · ICSE · State Board'),
                        _HeroChip('Academic year 2026–27'),
                        _HeroChip('हिन्दी · English'),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
            // Portals
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Login to your portal', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: _deepBlue)),
                      const SizedBox(height: 4),
                      Container(width: 60, height: 4, color: _saffron),
                      const SizedBox(height: 20),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 270,
                          mainAxisExtent: 230,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                        ),
                        children: roles.map((r) => _RoleTile(role: r)).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Features strip
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: const Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      _Feature(Icons.how_to_reg, 'Daily attendance', 'Know instantly if your child reached school.'),
                      _Feature(Icons.menu_book, 'Homework & marks', 'Assignments, tests and report cards in one place.'),
                      _Feature(Icons.currency_rupee, 'Fees in ₹', 'Clear fee dues and receipts for parents.'),
                      _Feature(Icons.forum, 'Teacher messages', 'Stay connected with class teachers.'),
                    ],
                  ),
                ),
              ),
            ),
            // Footer
            Container(
              width: double.infinity,
              color: _deepBlue,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
              child: Column(
                children: [
                  SizedBox(
                    height: 4,
                    width: 120,
                    child: Row(children: [
                      Expanded(child: Container(color: _saffron)),
                      Expanded(child: Container(color: Colors.white)),
                      Expanded(child: Container(color: _indiaGreen)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Text('© 2026 School Platform · Made with ♥ in India', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      );
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.title, this.text);
  final IconData icon;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        width: 255,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border(top: const BorderSide(color: _saffron, width: 4), left: BorderSide(color: Colors.grey.shade200), right: BorderSide(color: Colors.grey.shade200), bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _deepBlue, size: 28),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _deepBlue)),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.35)),
          ],
        ),
      );
}

class _OldRoleSelectScreen extends StatelessWidget {
  const _OldRoleSelectScreen();

  @override
  Widget build(BuildContext context) {
    final roles = <_Role>[
      _Role(Roles.parent, 'Parent', 'Attendance, homework, fees, report card', Icons.family_restroom, AppColors.teal),
      _Role(Roles.student, 'Student', 'Classroom, AI insights, tests, reviews', Icons.school, AppColors.teal2),
      _Role(Roles.schoolAdmin, 'School admin', 'Staff, leave, payroll, reviews', Icons.badge, AppColors.navy2),
      _Role(Roles.teacher, 'Teacher', 'Attendance, homework, marks, messages', Icons.co_present, AppColors.teal),
    ];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.navy, AppColors.navy2, AppColors.teal],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const Text('School Platform', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('One app for every school. Choose your role to sign in.', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15)),
                const SizedBox(height: 28),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: GridView(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 400,
                          mainAxisExtent: 250,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                        ),
                        children: roles.map((r) => _RoleTile(role: r)).toList(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Role {
  _Role(this.key, this.title, this.subtitle, this.icon, this.color, {this.hindi});
  final String? hindi;
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role});
  final _Role role;

  @override
  Widget build(BuildContext context) {
    return TiltCard(
      onTap: () => Navigator.push(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, _, _) => LoginScreen(role: role.key),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(anim), child: child),
          ),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: role.color.withValues(alpha: 0.15),
            child: Icon(role.icon, color: role.color, size: 36),
          ),
          const SizedBox(height: 16),
          Text(role.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.navy)),
          if (role.hindi != null) Text(role.hindi!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: role.color)),
          const SizedBox(height: 6),
          Text(role.subtitle, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ],
      ),
    );
  }
}
