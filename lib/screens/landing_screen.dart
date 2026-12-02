import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';

// Palette inspired by a deep-purple and gold school website, with Indian touches.
const _purple = Color(0xFF4A1A80);
const _purpleDark = Color(0xFF2A0C4D);
const _gold = Color(0xFFA68A5B);
const _cream = Color(0xFFEFE6D8);
const _saffron = Color(0xFFFF9933);
const _green = Color(0xFF138808);

const _serif = TextStyle(fontFamily: 'Georgia', fontFamilyFallback: ['Times New Roman', 'serif']);

/// Public home page. Shown when nobody is signed in.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _portalKey = GlobalKey();

  void _toPortals() => Scrollable.ensureVisible(_portalKey.currentContext!, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _Hero(onPortal: _toPortals),
            _Portals(key: _portalKey),
            const _Facts(),
            const _News(),
            const _Footer(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- hero

class _Slide {
  const _Slide(this.title, this.hindi, this.main, this.floats, this.colors, this.glow);
  final String title;
  final String hindi;
  final IconData main;
  final List<IconData> floats;
  final List<Color> colors;
  final Color glow;
}

const _slides = [
  _Slide('Our School', 'स्वागतम्', Icons.account_balance, [Icons.flag, Icons.auto_stories, Icons.emoji_events], [_purpleDark, _purple, Color(0xFF7B3FB5)], _saffron),
  _Slide('Our Classrooms', 'ज्ञान का प्रकाश', Icons.co_present, [Icons.menu_book, Icons.edit, Icons.lightbulb], [Color(0xFF0D1457), Color(0xFF1A237E), Color(0xFF3F51B5)], Color(0xFF64B5F6)),
  _Slide('Our Playground', 'खेल कूद', Icons.sports_cricket, [Icons.sports_soccer, Icons.directions_run, Icons.emoji_events], [Color(0xFF053B14), Color(0xFF0B5D1E), Color(0xFF2E9E4F)], Color(0xFFFFEB3B)),
  _Slide('Our Science Labs', 'विज्ञान', Icons.science, [Icons.biotech, Icons.psychology, Icons.rocket_launch], [Color(0xFF14284B), Color(0xFF1B4F72), Color(0xFF2E86AB)], Color(0xFF80DEEA)),
  _Slide('Our Celebrations', 'उत्सव', Icons.celebration, [Icons.light_mode, Icons.music_note, Icons.palette], [Color(0xFF5A1A00), Color(0xFFB45F06), Color(0xFFFF9933)], Color(0xFFFFF59D)),
];

/// Hero banner: rotating Indian-school scenes, 3D tilt that follows the mouse, floating layers.
class _Hero extends StatefulWidget {
  const _Hero({required this.onPortal});
  final VoidCallback onPortal;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  int _i = 0;
  Offset _m = Offset.zero; // mouse position, -1..1
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _go(1));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _float.dispose();
    super.dispose();
  }

  void _go(int d) => setState(() => _i = (_i + d + _slides.length) % _slides.length);

  Widget _layer(Widget child, double depth) => Transform.translate(offset: Offset(-_m.dx * depth * 90, -_m.dy * depth * 60), child: child);

  Widget _scene(_Slide s, bool narrow) {
    final big = narrow ? 300.0 : 520.0;
    return Container(
      key: ValueKey(s.title),
      decoration: BoxDecoration(gradient: LinearGradient(colors: s.colors, begin: Alignment.topLeft, end: Alignment.bottomRight)),
      child: Stack(
        children: [
          // Glow (sun / light), furthest back
          Positioned(right: narrow ? 20 : 160, top: 90, child: _layer(Container(width: 220, height: 220, decoration: BoxDecoration(shape: BoxShape.circle, color: s.glow.withValues(alpha: 0.22))), 0.3)),
          // Big faint scene icon
          Positioned(right: -40, bottom: -30, child: _layer(Icon(s.main, size: big, color: Colors.white.withValues(alpha: 0.09)), 0.5)),
          // Main 3D icon
          Positioned(
            right: narrow ? 10 : 140,
            top: narrow ? 120 : 130,
            child: _layer(
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0016)
                  ..rotateX(-_m.dy * 0.35)
                  ..rotateY(_m.dx * 0.55),
                child: Container(
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 40, offset: Offset(-_m.dx * 24, 24 - _m.dy * 12))],
                  ),
                  child: Icon(s.main, size: narrow ? 110 : 190, color: Colors.white),
                ),
              ),
              1.0,
            ),
          ),
          // Floating small icons, closest to the viewer
          for (var k = 0; k < s.floats.length; k++)
            Positioned(
              right: (narrow ? 20 : 90) + k * (narrow ? 70 : 150) + (k.isOdd ? 30 : 0),
              top: (narrow ? 330 : 120) + (k == 1 ? (narrow ? 60 : 300) : 0) + (k == 2 ? (narrow ? 20 : 150) : 0),
              child: AnimatedBuilder(
                animation: _float,
                builder: (_, child) => _layer(Transform.translate(offset: Offset(0, math.sin(_float.value * 2 * math.pi + k * 2) * 12), child: child), 1.6),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _gold.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 14, offset: Offset(0, 8))]),
                  child: Icon(s.floats[k], color: Colors.white, size: narrow ? 24 : 34),
                ),
              ),
            ),
          // Purple diagonal corner
          Positioned(left: 0, bottom: 0, child: ClipPath(clipper: _Corner(), child: Container(width: narrow ? 300 : 520, height: narrow ? 300 : 360, color: _purpleDark.withValues(alpha: 0.85)))),
          // Headline
          Positioned(
            left: narrow ? 20 : 60,
            right: 20,
            bottom: narrow ? 120 : 150,
            child: _layer(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Welcome to', style: _serif.copyWith(color: Colors.white, fontSize: narrow ? 30 : 48)),
                  Text(s.title, style: _serif.copyWith(color: Colors.white, fontSize: narrow ? 36 : 60, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text('${s.hindi} · Principal\'s Welcome', style: _serif.copyWith(color: const Color(0xFFE8D6A8), fontSize: narrow ? 18 : 26, fontStyle: FontStyle.italic)),
                ],
              ),
              0.15,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 700;
    return MouseRegion(
      onHover: (e) {
        final sz = context.size;
        if (sz == null) return;
        setState(() => _m = Offset(e.localPosition.dx / sz.width * 2 - 1, e.localPosition.dy / sz.height * 2 - 1));
      },
      onExit: (_) => setState(() => _m = Offset.zero),
      child: SizedBox(
        height: narrow ? 600 : 660,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 900),
                transitionBuilder: (child, anim) => AnimatedBuilder(
                  animation: anim,
                  child: child,
                  builder: (_, c) => Opacity(
                    opacity: anim.value,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY((1 - anim.value) * 0.5),
                      child: c,
                    ),
                  ),
                ),
                child: _scene(_slides[_i], narrow),
              ),
            ),
            // Top bar
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: narrow ? 16 : 56, vertical: 22),
                child: Row(
                  children: [
                    const _Crest(size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('School Platform', style: _serif.copyWith(color: Colors.white, fontSize: narrow ? 22 : 34, fontWeight: FontWeight.w600)),
                          Text('CBSE · Co-ed · Day & Boarding', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: narrow ? 11 : 14)),
                        ],
                      ),
                    ),
                    _TopButton(label: 'PORTAL', icon: Icons.lock, color: _gold, onTap: widget.onPortal),
                  ],
                ),
              ),
            ),
            // Discover more + arrows + dots
            Positioned(
              left: narrow ? 20 : 60,
              bottom: 36,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: widget.onPortal,
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('DISCOVER MORE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      SizedBox(width: 12),
                      SizedBox(width: 50, height: 1, child: ColoredBox(color: Colors.white)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    _Arrow(Icons.arrow_back, () => _go(-1)),
                    const SizedBox(width: 10),
                    _Arrow(Icons.arrow_forward, () => _go(1)),
                    const SizedBox(width: 18),
                    for (var k = 0; k < _slides.length; k++)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        width: k == _i ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(color: k == _i ? _gold : Colors.white54, borderRadius: BorderRadius.circular(4)),
                      ),
                  ]),
                ],
              ),
            ),
            // Tricolour strip along the very top
            Positioned(left: 0, right: 0, top: 0, height: 5, child: Row(children: [
              Expanded(child: Container(color: _saffron)),
              Expanded(child: Container(color: Colors.white)),
              Expanded(child: Container(color: _green)),
            ])),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, size: 20, color: _purpleDark))),
      );
}

class _Corner extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(0, s.height)
    ..lineTo(s.width, s.height)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class _Crest extends StatelessWidget {
  const _Crest({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: _purpleDark, shape: BoxShape.circle, border: Border.all(color: _gold, width: 3)),
        child: Icon(Icons.account_balance, color: _gold, size: size * 0.5),
      );
}

class _TopButton extends StatelessWidget {
  const _TopButton({required this.label, required this.icon, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: color,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            ]),
          ),
        ),
      );
}

// ------------------------------------------------------------- portals

class _PortalInfo {
  const _PortalInfo(this.role, this.title, this.hindi, this.sub, this.icon, this.colors);
  final String role;
  final String title;
  final String hindi;
  final String sub;
  final IconData icon;
  final List<Color> colors;
}

const _portals = [
  _PortalInfo(Roles.parent, 'Parent', 'à¤…à¤­à¤¿à¤­à¤¾à¤µà¤•', 'ATTENDANCE Â· HOMEWORK Â· FEES (â‚¹)', Icons.family_restroom, [Color(0xFFB45F06), Color(0xFFE59A3A)]),
  _PortalInfo(Roles.student, 'Student', 'à¤µà¤¿à¤¦à¥à¤¯à¤¾à¤°à¥à¤¥à¥€', 'CLASSROOM Â· TESTS Â· RESULTS', Icons.school, [Color(0xFF1A237E), Color(0xFF3F51B5)]),
  _PortalInfo(Roles.teacher, 'Teacher', 'à¤¶à¤¿à¤•à¥à¤·à¤•', 'ATTENDANCE Â· MARKS Â· MESSAGES', Icons.co_present, [Color(0xFF0B5D1E), Color(0xFF2E9E4F)]),
  _PortalInfo(Roles.schoolAdmin, 'School Admin', 'à¤ªà¥à¤°à¤¶à¤¾à¤¸à¤•', 'STAFF Â· LEAVE Â· PAYROLL', Icons.badge, [Color(0xFF7A1F1F), Color(0xFFB84A4A)]),
];

class _Portals extends StatelessWidget {
  const _Portals({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 60, 20, 70),
      color: Colors.white,
      child: Column(
        children: [
          Icon(Icons.account_balance, color: _gold, size: 34),
          const SizedBox(height: 8),
          Text('OUR PORTALS', style: TextStyle(fontSize: 44, color: _gold, letterSpacing: 2, fontWeight: FontWeight.w300), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          const Text('Choose your role to sign in Â· à¤…à¤ªà¤¨à¥€ à¤­à¥‚à¤®à¤¿à¤•à¤¾ à¤šà¥à¤¨à¥‡à¤‚', style: TextStyle(color: Colors.black54, fontSize: 15)),
          const SizedBox(height: 36),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 14,
              children: _portals.map((p) => _PortalCard(info: p)).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _PortalCard extends StatefulWidget {
  const _PortalCard({required this.info});
  final _PortalInfo info;
  @override
  State<_PortalCard> createState() => _PortalCardState();
}

class _PortalCardState extends State<_PortalCard> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final p = widget.info;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(role: p.role))),
        child: AnimatedScale(
          scale: _hover ? 1.03 : 1,
          duration: const Duration(milliseconds: 160),
          child: Container(
            width: 285,
            height: 340,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: p.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _hover ? 0.3 : 0.15), blurRadius: _hover ? 24 : 12, offset: const Offset(0, 8))],
            ),
            child: Stack(
              children: [
                Positioned(right: -10, top: 40, child: Icon(p.icon, size: 170, color: Colors.white.withValues(alpha: 0.2))),
                Positioned(top: 0, right: 0, child: ClipPath(clipper: _TopCorner(), child: Container(width: 60, height: 60, color: _purple))),
                Positioned(left: 0, bottom: 0, child: ClipPath(clipper: _Corner(), child: Container(width: 230, height: 130, color: _purple.withValues(alpha: 0.9)))),
                Positioned(
                  left: 22,
                  bottom: 20,
                  right: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.title, style: _serif.copyWith(color: Colors.white, fontSize: 30)),
                      Text(p.hindi, style: const TextStyle(color: Color(0xFFE8D6A8), fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(p.sub, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
                    ],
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

class _TopCorner extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

// --------------------------------------------------------------- facts

class _Facts extends StatelessWidget {
  const _Facts();

  @override
  Widget build(BuildContext context) {
    const stats = [
      (Icons.groups, '1,200+', 'Students'),
      (Icons.person_pin, '65', 'Qualified teachers'),
      (Icons.workspace_premium, 'CBSE', 'Affiliated'),
      (Icons.emoji_events, '98%', 'Board exam results'),
      (Icons.map, '12', 'acre campus'),
      (Icons.translate, '3', 'Languages: à¤¹à¤¿à¤¨à¥à¤¦à¥€ Â· English Â· Regional'),
      (Icons.sports_cricket, '10', 'Sports & clubs'),
      (Icons.currency_rupee, '25', 'Scholarship awards'),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 64, 20, 64),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [_purpleDark, _purple], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
      child: Column(
        children: [
          const Text('FACTS & FIGURES', style: TextStyle(color: Colors.white, fontSize: 44, letterSpacing: 2, fontWeight: FontWeight.w300), textAlign: TextAlign.center),
          const SizedBox(height: 14),
          Text('à¤¹à¤®à¤¾à¤°à¥€ à¤¯à¤¾à¤¤à¥à¤°à¤¾ Â· An insight into our school', style: _serif.copyWith(color: Colors.white, fontSize: 26), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Text(
              'A caring school community built on knowledge, values and discipline, preparing every child for life. (Sample figures: replace with your school\'s real numbers.)',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15, height: 1.6),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 40),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Wrap(
              spacing: 30,
              runSpacing: 28,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < stats.length; i++)
                  SizedBox(
                    width: 240,
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          color: i % 3 == 1 ? _purple.withValues(alpha: 0.7) : _gold,
                          child: Icon(stats[i].$1, color: Colors.white, size: 34),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(stats[i].$2, style: TextStyle(color: i % 3 == 1 ? Colors.white : const Color(0xFFD9C494), fontSize: 30, fontWeight: FontWeight.w700)),
                              Text(stats[i].$3, style: _serif.copyWith(color: Colors.white, fontSize: 14)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- news

class _News extends StatelessWidget {
  const _News();

  @override
  Widget build(BuildContext context) {
    const items = [
      ('ANNUAL DAY', 'Annual Day Celebrations', 'Students showcase dance, music and drama on stage.', '15 Dec 2026', Icons.celebration),
      ('SCIENCE', 'Science Exhibition', 'Class 6â€“10 projects judged by guest scientists.', '28 Nov 2026', Icons.science),
      ('SPORTS', 'Inter-School Cricket Win', 'Our U-16 team brings home the district trophy.', '12 Nov 2026', Icons.sports_cricket),
      ('FESTIVAL', 'Diwali Celebration', 'Rangoli, diyas and a cultural programme at school.', '30 Oct 2026', Icons.light_mode),
    ];
    return Container(
      width: double.infinity,
      color: _purple,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 64),
      child: Column(
        children: [
          const Text('CONNECT WITH US', style: TextStyle(color: Colors.white, fontSize: 44, letterSpacing: 2, fontWeight: FontWeight.w300), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          const Text('Latest news Â· à¤¤à¤¾à¤œà¤¼à¤¾ à¤–à¤¬à¤°à¥‡à¤‚  (sample items)', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 30),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              alignment: WrapAlignment.center,
              children: [
                for (final n in items)
                  Container(
                    width: 280,
                    color: _cream,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 130,
                          width: double.infinity,
                          color: _purpleDark,
                          child: Stack(children: [
                            Center(child: Icon(n.$5, size: 64, color: _gold)),
                            Positioned(left: 12, top: 12, child: Text(n.$1, style: const TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700))),
                          ]),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(n.$2, style: _serif.copyWith(color: _purple, fontSize: 21)),
                              const SizedBox(height: 8),
                              Text(n.$3, style: const TextStyle(color: Colors.black54, fontSize: 14, height: 1.4)),
                              const SizedBox(height: 14),
                              Text(n.$4.toUpperCase(), style: const TextStyle(color: _purple, fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- footer

class _Footer extends StatelessWidget {
  const _Footer();
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: _purpleDark,
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
        child: Column(
          children: [
            SizedBox(
              width: 140,
              height: 4,
              child: Row(children: [
                Expanded(child: Container(color: _saffron)),
                Expanded(child: Container(color: Colors.white)),
                Expanded(child: Container(color: _green)),
              ]),
            ),
            const SizedBox(height: 14),
            Text('Â© 2026 School Platform Â· Made with â™¥ in India Â· à¤œà¤¯ à¤¹à¤¿à¤¨à¥à¤¦', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13)),
          ],
        ),
      );
}

