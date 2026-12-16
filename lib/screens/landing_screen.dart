import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/tilt_card.dart';
import 'login_screen.dart';
import 'enquiries_screen.dart';
import 'legal_screen.dart';
import '../legal/school_contact.dart';

final _aboutKey = GlobalKey();
final _academicsKey = GlobalKey();
final _facilitiesKey = GlobalKey();
final _statsKey = GlobalKey();
final _newsKey = GlobalKey();
final _admissionKey = GlobalKey();
final _contactKey = GlobalKey();

void _go(GlobalKey k) {
  final c = k.currentContext;
  if (c == null) return;
  Scrollable.ensureVisible(
    c,
    duration: const Duration(milliseconds: 800),
    curve: Curves.easeInOutCubic,
  );
}

void _enquiry(BuildContext context) => showAdmissionEnquiry(context);

/// Public landing page: nav bar, rotating hero, announcements, about, portals,
/// curriculum, counters, news, admission call-to-action and footer.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _scroll = ScrollController();
  bool _scrolled = false;
  bool _statsSeen = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final scrolled = _scroll.offset > 40;
      var seen = _statsSeen;
      if (!seen) {
        final box = _statsKey.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.attached) {
          final y = box.localToGlobal(Offset.zero).dy;
          seen = y < MediaQuery.of(context).size.height * 0.85;
        }
      }
      if (scrolled != _scrolled || seen != _statsSeen) {
        setState(() {
          _scrolled = scrolled;
          _statsSeen = seen;
        });
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scroll,
            child: Column(
              children: [
                const _HeroBanner(),
                _TricolourStrip(),
                const _Ticker(),
                _About(key: _aboutKey),
                const _PremiumFeatures(),
                _RolePortalsSection(),
                _Academics(key: _academicsKey),
                _Facilities(key: _facilitiesKey),
                _Counters(key: _statsKey, visible: _statsSeen),
                _NewsSection(key: _newsKey),
                const _BannerStrip(),
                _AdmissionBand(key: _admissionKey),
                _FooterSection(key: _contactKey),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: const _NavBar(solid: true),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- nav

class _NavBar extends StatelessWidget {
  const _NavBar({required this.solid});
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 980;
    final links = <(String, GlobalKey)>[
      ('About', _aboutKey),
      ('Academics', _academicsKey),
      ('Facilities', _facilitiesKey),
      ('News', _newsKey),
      ('Admission', _admissionKey),
      ('Contact', _contactKey),
    ];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 16, vertical: 12),
      decoration: BoxDecoration(
        color: solid
            ? AppColors.deepIndigo.withValues(alpha: 0.96)
            : Colors.transparent,
        boxShadow: solid
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppGradients.accentGradient,
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'School Platform',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          if (wide)
            for (final l in links)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: TextButton(
                  onPressed: () => _go(l.$2),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(
                    l.$1,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: () => _go(_portalKey),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(
                color: Colors.white.withValues(alpha: 0.7),
                width: 1.5,
              ),
              minimumSize: const Size(0, 42),
            ),
            child: const Text(
              'PORTAL LOGIN',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- hero banner

/// Rotating admission banners used as the hero. Each banner has an invisible tap
/// area over its call-to-action button that opens the enquiry dialog.
class _HeroBanner extends StatefulWidget {
  const _HeroBanner();

  @override
  State<_HeroBanner> createState() => _HeroBannerState();
}

class _BannerSlide {
  const _BannerSlide(this.asset, this.tap);
  final String asset;
  final Rect tap; // call-to-action area, in the 1600x800 picture's pixels
}

class _HeroBannerState extends State<_HeroBanner> {
  static const _slides = [
    _BannerSlide('assets/images/hero_welcome_class.png', Rect.zero),
    _BannerSlide(
      'assets/images/hero_admission.png',
      Rect.fromLTWH(92, 629, 307, 87),
    ),
    _BannerSlide(
      'assets/images/hero_enroll.png',
      Rect.fromLTWH(1185, 120, 310, 265),
    ),
    _BannerSlide(
      'assets/images/hero_backtoschool.png',
      Rect.fromLTWH(1163, 618, 357, 102),
    ),
  ];
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _t?.cancel();
    _t = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _go(_i + 1, restart: false),
    );
  }

  void _go(int to, {bool restart = true}) {
    if (!mounted) return;
    setState(() => _i = (to + _slides.length) % _slides.length);
    if (restart) _restart();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _arrow(IconData icon, VoidCallback onTap) => Material(
    color: Colors.black.withValues(alpha: 0.35),
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_i];
    return Container(
      width: double.infinity,
      color: AppColors.deepIndigo,
      padding: const EdgeInsets.only(top: 66),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1600),
          child: AspectRatio(
            aspectRatio: 2,
            child: LayoutBuilder(
              builder: (context, c) {
                final k = c.maxWidth / 1600;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 700),
                        child: SizedBox.expand(
                          key: ValueKey(_i),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Image.asset(
                                  slide.asset,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                left: slide.tap.left * k,
                                top: slide.tap.top * k,
                                width: slide.tap.width * k,
                                height: slide.tap.height * k,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onTap: () => _enquiry(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _arrow(
                          Icons.chevron_left_rounded,
                          () => _go(_i - 1),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _arrow(
                          Icons.chevron_right_rounded,
                          () => _go(_i + 1),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var d = 0; d < _slides.length; d++)
                            GestureDetector(
                              onTap: () => _go(d),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                width: d == _i ? 28 : 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: d == _i
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- hero

class _Hero extends StatefulWidget {
  const _Hero();
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  static const _slides = [
    ('Learning Today,\nLeading Tomorrow', 'One platform for every learner'),
    (
      'Every Child.\nEvery Day.',
      'Attendance, homework and results at a glance',
    ),
    (
      'Parents, Always\nin the Loop',
      'Fees in ₹, report cards and teacher messages',
    ),
    ('Teaching,\nMade Simple', 'Marks, attendance and messages in one place'),
  ];
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() => _i = (_i + 1) % _slides.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 760;
    final s = _slides[_i];
    return Container(
      height: narrow ? 680 : 760,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AppGradients.heroGradient),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -60,
            child: Container(
              width: 460,
              height: 460,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.tealLight.withValues(alpha: 0.35),
                    AppColors.tealLight.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -160,
            left: -100,
            child: Container(
              width: 480,
              height: 480,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.gold.withValues(alpha: 0.26),
                    AppColors.gold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 70, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: narrow ? 64 : 84,
                    height: narrow ? 64 : 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppGradients.accentGradient,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.teal.withValues(alpha: 0.45),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: narrow ? 32 : 42,
                    ),
                  ),
                  SizedBox(height: narrow ? 22 : 30),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 700),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: Column(
                      key: ValueKey(_i),
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1000),
                          child: Text(
                            s.$1,
                            textAlign: TextAlign.center,
                            style: AppTypography.heroTitle.copyWith(
                              fontSize: narrow ? 38 : 74,
                              height: 1.08,
                              letterSpacing: narrow ? -0.5 : -2,
                            ),
                          ),
                        ),
                        SizedBox(height: narrow ? 16 : 24),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!narrow) const _DoubleLine(),
                              if (!narrow) const SizedBox(width: 20),
                              Flexible(
                                child: Text(
                                  s.$2,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    fontSize: narrow ? 15 : 22,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              if (!narrow) const SizedBox(width: 20),
                              if (!narrow) const _DoubleLine(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: narrow ? 26 : 36),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      _WhiteButton(
                        label: 'SIGN IN',
                        onTap: () => _go(_portalKey),
                      ),
                      _GlassButton(
                        label: 'ADMISSION ENQUIRY',
                        onTap: () => _enquiry(context),
                      ),
                    ],
                  ),
                  SizedBox(height: narrow ? 26 : 40),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var d = 0; d < _slides.length; d++)
                        GestureDetector(
                          onTap: () => setState(() => _i = d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: d == _i ? 28 : 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: d == _i
                                  ? AppColors.gold
                                  : Colors.white.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteButton extends StatelessWidget {
  const _WhiteButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.25),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 17),
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.indigo,
              fontWeight: FontWeight.w800,
              fontSize: 16,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    ),
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.5),
        width: 1.5,
      ),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 17),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- announcements

class _Ticker extends StatefulWidget {
  const _Ticker();
  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();
  static const _items = [
    'Annual Day on 15 Dec 2026',
    'Science Exhibition winners announced',
    'Parent-teacher meeting: first Saturday of the month',
    'Winter break begins 24 Dec',
    'Fee payment window open until 10th',
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _copy() => SizedBox(
    width: 2900,
    child: Row(
      children: [
        for (final t in _items) ...[
          const Icon(Icons.circle, size: 7, color: AppColors.gold),
          const SizedBox(width: 12),
          Text(
            t,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 36),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    height: 52,
    color: AppColors.indigo,
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          color: AppColors.gold,
          child: const Text(
            'LATEST',
            style: TextStyle(
              color: AppColors.deepIndigo,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ),
        Expanded(
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: 0,
                maxWidth: double.infinity,
                child: Transform.translate(
                  offset: Offset(-2900 * _c.value, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [_copy(), _copy()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- about

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(
    this.eyebrow,
    this.title, {
    this.light = false,
    this.center = true,
    this.mono = false,
  });
  final String eyebrow;
  final String title;
  final bool light;
  final bool center;
  final bool mono; // maroon + white only, no gold
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 760;
    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: TextStyle(
            color: light
                ? (mono ? AppColors.tealLight : AppColors.gold)
                : AppColors.teal,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.5,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            fontSize: narrow ? 30 : 46,
            fontWeight: FontWeight.w900,
            height: 1.12,
            letterSpacing: -1,
            color: light ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: 64,
          height: 4,
          decoration: BoxDecoration(
            color: mono ? Colors.white : null,
            gradient: mono ? null : AppGradients.accentGradient,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

class _About extends StatelessWidget {
  const _About({super.key});
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 900;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          'ABOUT US',
          'A school community built on care and curiosity',
          center: false,
        ),
        const SizedBox(height: 22),
        const Text(
          'We bring students, parents, teachers and the school office onto one platform, so everyone can see attendance, homework, marks and fees without chasing paper or phone calls.',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.65,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          spacing: 14,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(horizontal: 26),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              onPressed: () => _go(_academicsKey),
              child: const Text(
                'Explore Academics  →',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.teal,
                side: const BorderSide(color: AppColors.teal, width: 1.4),
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(horizontal: 26),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              onPressed: () => _go(_admissionKey),
              child: const Text(
                'Apply for Admission',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            _AboutTrust('CBSE Affiliated'),
            _AboutTrust('ISO Certified'),
            _AboutTrust('Rated 4.9/5 by Parents'),
          ],
        ),
      ],
    );
    const stats = [
      (1200, '+', 'Students'),
      (80, '+', 'Expert teachers'),
      (25, '', 'Years of trust'),
      (98, '%', 'Board results'),
    ];
    final statsBand = Container(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 20 : 40, vertical: 30),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.deepIndigo, AppColors.indigo],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.indigo.withValues(alpha: 0.30),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        runSpacing: 24,
        spacing: 24,
        children: [
          for (final s in stats)
            _AboutStat(value: s.$1, suffix: s.$2, label: s.$3),
        ],
      ),
    );
    final poster = Transform.rotate(
      angle: narrow ? 0 : -0.03,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.indigo.withValues(alpha: 0.28),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.asset(
            'assets/images/subjects_poster.png',
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
    final top = narrow
        ? Column(children: [poster, const SizedBox(height: 32), text])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 380, child: poster),
              const SizedBox(width: 64),
              Expanded(child: text),
            ],
          );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 20 : 80, vertical: 90),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.bgLight, Colors.white],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(children: [top, const SizedBox(height: 56), statsBand]),
        ),
      ),
    );
  }
}

class _AboutTrust extends StatelessWidget {
  const _AboutTrust(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(
          color: AppColors.teal,
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: 8),
      Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
      ),
    ],
  );
}

/// Number that counts up when it first appears.
class _AboutStat extends StatelessWidget {
  const _AboutStat({
    required this.value,
    required this.suffix,
    required this.label,
  });
  final int value;
  final String suffix;
  final String label;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 190,
    child: Column(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.toDouble()),
          duration: const Duration(milliseconds: 1800),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => Text(
            '${v.round()}$suffix',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 44,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- premium features

class _PremiumFeatures extends StatelessWidget {
  const _PremiumFeatures();

  static const _big = [
    (
      Icons.auto_awesome_rounded,
      'AI learning insights',
      'Smart analysis of marks, attendance and homework spots strengths and gaps early, with a personalised study plan for every child.',
      'AI POWERED',
    ),
    (
      Icons.family_restroom_rounded,
      'One app for the whole family',
      'Parents, students, teachers and admin each get their own secure portal: live attendance, homework, fees in ₹ and report cards.',
      'ALL ROLES',
    ),
  ];
  static const _small = [
    (
      Icons.notifications_active_rounded,
      'Instant alerts',
      'Push, SMS and WhatsApp updates the moment something happens',
    ),
    (
      Icons.payments_rounded,
      'Online fee payment',
      'UPI, cards and net banking with instant digital receipts',
    ),
    (
      Icons.gps_fixed_rounded,
      'Live bus tracking',
      'Real-time GPS location and pick-up alerts',
    ),
    (
      Icons.videocam_rounded,
      'Online classes',
      'Recorded lessons, live sessions and study material anytime',
    ),
    (
      Icons.fact_check_rounded,
      'Smart attendance',
      'Daily and period-wise attendance with instant absence alerts',
    ),
    (
      Icons.assessment_rounded,
      'Digital report cards',
      'Detailed marks, rank trends and downloadable PDFs',
    ),
    (
      Icons.forum_rounded,
      'Parent-teacher chat',
      'Secure messaging and online meeting bookings',
    ),
    (
      Icons.event_available_rounded,
      'Events & calendar',
      'Exams, holidays and activities synced to your phone',
    ),
    (
      Icons.local_library_rounded,
      'Digital library',
      'E-books, worksheets and previous-year papers',
    ),
    (
      Icons.verified_user_rounded,
      'Bank-grade security',
      'Encrypted data and role-based access to every record',
    ),
    (
      Icons.translate_rounded,
      'Hindi · English',
      'Use the app in your preferred language',
    ),
    (
      Icons.support_agent_rounded,
      '24×7 support',
      'Quick help from our school support team',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final narrow = w < 900;
    final cols = narrow ? 1 : (w < 1200 ? 2 : 4);
    return Container(
      width: double.infinity,
      clipBehavior: Clip.hardEdge,
      padding: EdgeInsets.symmetric(
        horizontal: narrow ? 20 : 80,
        vertical: 100,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.deepIndigo,
            AppColors.indigo,
            AppColors.deepIndigo,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -140,
            left: -120,
            child: _glowOrb(AppColors.tealLight, 420),
          ),
          Positioned(
            bottom: -160,
            right: -120,
            child: _glowOrb(AppColors.tealLight, 460),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'PREMIUM FEATURES',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _SectionTitle(
                    'WHY FAMILIES CHOOSE US',
                    'A smarter, connected school experience',
                    light: true,
                    mono: true,
                  ),
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Text(
                      'Everything your child needs, from learning and safety to fees and communication, in one beautiful, secure platform.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.6,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),
                  LayoutBuilder(
                    builder: (context, c) {
                      const gap = 20.0;
                      final bigW = narrow ? c.maxWidth : (c.maxWidth - gap) / 2;
                      final smallW = (c.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final f in _big)
                            SizedBox(
                              width: bigW,
                              child: _PremiumBig(
                                icon: f.$1,
                                title: f.$2,
                                text: f.$3,
                                tag: f.$4,
                              ),
                            ),
                          for (final f in _small)
                            SizedBox(
                              width: smallW,
                              child: _PremiumSmall(
                                icon: f.$1,
                                title: f.$2,
                                text: f.$3,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _glowOrb(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
      ),
    ),
  );
}

class _PremiumBig extends StatefulWidget {
  const _PremiumBig({
    required this.icon,
    required this.title,
    required this.text,
    required this.tag,
  });
  final IconData icon;
  final String title;
  final String text;
  final String tag;
  @override
  State<_PremiumBig> createState() => _PremiumBigState();
}

class _PremiumBigState extends State<_PremiumBig> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      transform: Matrix4.translationValues(0, _hover ? -8 : 0, 0),
      padding: const EdgeInsets.all(32),
      constraints: const BoxConstraints(minHeight: 230),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _hover ? 0.45 : 0.28),
            blurRadius: _hover ? 50 : 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.teal,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(widget.icon, color: Colors.white, size: 32),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.tag,
                  style: const TextStyle(
                    color: AppColors.teal,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            widget.title,
            style: const TextStyle(
              color: AppColors.indigo,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15.5,
              height: 1.6,
            ),
          ),
        ],
      ),
    ),
  );
}

class _PremiumSmall extends StatefulWidget {
  const _PremiumSmall({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title;
  final String text;
  @override
  State<_PremiumSmall> createState() => _PremiumSmallState();
}

class _PremiumSmallState extends State<_PremiumSmall> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
      padding: const EdgeInsets.all(22),
      constraints: const BoxConstraints(minHeight: 168),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: _hover ? 0.13 : 0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _hover
              ? Colors.white.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.18),
        ),
        boxShadow: _hover
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(widget.icon, color: AppColors.teal, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            widget.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              height: 1.5,
              fontSize: 14,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- facilities

class _Facilities extends StatelessWidget {
  const _Facilities({super.key});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final narrow = w < 900;
    final cols = narrow ? 1 : (w < 1200 ? 2 : 3);
    const items = [
      (
        Icons.school_rounded,
        'Qualified teachers',
        'Experienced, caring and trained educators who know every child by name.',
      ),
      (
        Icons.devices_rounded,
        'Smart classrooms',
        'Digital boards, projectors and e-learning content in every class.',
      ),
      (
        Icons.science_rounded,
        'Science & computer labs',
        'Hands-on experiments, coding and robotics for curious minds.',
      ),
      (
        Icons.menu_book_rounded,
        'Library & reading room',
        'Thousands of books in Hindi and English, plus a quiet study space.',
      ),
      (
        Icons.sports_basketball_rounded,
        'Sports & playground',
        'Cricket, football, athletics and indoor games with trained coaches.',
      ),
      (
        Icons.palette_rounded,
        'Music, dance & art',
        'Creative studios and annual events to build confidence and talent.',
      ),
      (
        Icons.health_and_safety_rounded,
        'Safe & supportive campus',
        'CCTV, trained security, a first-aid room and caring staff.',
      ),
      (
        Icons.directions_bus_rounded,
        'Safe transport',
        'GPS-tracked buses with attendants on every route.',
      ),
      (
        Icons.restaurant_rounded,
        'Healthy canteen',
        'Fresh, hygienic and nutritious meals prepared daily.',
      ),
    ];
    final image = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.indigo.withValues(alpha: 0.28),
            blurRadius: 50,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Image.asset(
          'assets/images/facilities_admissions.png',
          fit: BoxFit.fitWidth,
          width: double.infinity,
        ),
      ),
    );
    Widget card(IconData icon, String title, String text) => Container(
      padding: const EdgeInsets.all(22),
      constraints: const BoxConstraints(minHeight: 170),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.teal.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: AppGradients.accentGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 20 : 80, vertical: 90),
      color: Colors.white,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            children: [
              const _SectionTitle(
                'SCHOOL FACILITIES',
                'Modern spaces to learn, play and grow',
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 760),
                child: Text(
                  'From smart classrooms to sports grounds, every corner of our campus is designed to keep children safe, curious and happy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 40),
              image,
              const SizedBox(height: 40),
              LayoutBuilder(
                builder: (context, c) {
                  const gap = 20.0;
                  final cw = (c.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final f in items)
                        SizedBox(width: cw, child: card(f.$1, f.$2, f.$3)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _portalKey = GlobalKey();

/// Tricolour strip (Indian flag inspired)
class _TricolourStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4,
      child: Row(
        children: [
          Expanded(child: Container(color: AppColors.saffron)),
          Expanded(child: Container(color: Colors.white)),
          Expanded(child: Container(color: AppColors.indianGreen)),
        ],
      ),
    );
  }
}

/// Role portal cards with glassmorphic design and 3D effects
class _RolePortalsSection extends StatefulWidget {
  @override
  State<_RolePortalsSection> createState() => _RolePortalsSectionState();
}

class _RolePortalsSectionState extends State<_RolePortalsSection> {
  int hoveredIndex = -1;

  @override
  Widget build(BuildContext context) {
    final roles = [
      _RoleCard(
        role: Roles.parent,
        title: 'Parent',
        hindi: 'अभिभावक',
        icon: Icons.family_restroom_rounded,
        color: const Color(0xFFFF6B6B),
        features: ['Attendance', 'Homework', 'Fees', 'Report Card'],
      ),
      _RoleCard(
        role: Roles.student,
        title: 'Student',
        hindi: 'विद्यार्थी',
        icon: Icons.school_rounded,
        color: const Color(0xFF4ECDC4),
        features: ['Classroom', 'Tests', 'Results', 'Timetable'],
      ),
      _RoleCard(
        role: Roles.teacher,
        title: 'Teacher',
        hindi: 'शिक्षक',
        icon: Icons.co_present_rounded,
        color: const Color(0xFF95E1D3),
        features: ['Attendance', 'Marks', 'Messages', 'Assignments'],
      ),
      _RoleCard(
        role: Roles.schoolAdmin,
        title: 'Admin',
        hindi: 'प्रशासक',
        icon: Icons.badge_rounded,
        color: const Color(0xFFFFA07A),
        features: ['Staff', 'Leave', 'Payroll', 'Reports'],
      ),
    ];

    return Container(
      key: _portalKey,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 60),
      color: AppColors.bgLight,
      child: Column(
        children: [
          const Text(
            'Choose Your Portal',
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: 60,
            height: 4,
            decoration: BoxDecoration(
              gradient: AppGradients.accentGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sign in with your role to access your personalized dashboard',
            style: AppTypography.cardSubtitle,
          ),
          const SizedBox(height: 48),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisExtent: 430,
              mainAxisSpacing: 24,
              crossAxisSpacing: 24,
            ),
            itemCount: roles.length,
            itemBuilder: (context, index) => MouseRegion(
              onEnter: (_) => setState(() => hoveredIndex = index),
              onExit: (_) => setState(() => hoveredIndex = -1),
              child: _PortalCardWidget(
                roleCard: roles[index],
                isHovered: hoveredIndex == index,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard {
  final String role;
  final String title;
  final String hindi;
  final IconData icon;
  final Color color;
  final List<String> features;

  _RoleCard({
    required this.role,
    required this.title,
    required this.hindi,
    required this.icon,
    required this.color,
    required this.features,
  });
}

class _PortalCardWidget extends StatelessWidget {
  final _RoleCard roleCard;
  final bool isHovered;

  const _PortalCardWidget({required this.roleCard, required this.isHovered});

  @override
  Widget build(BuildContext context) {
    return TiltCard(
      onTap: () => Navigator.push(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 600),
          pageBuilder: (_, anim, _) => LoginScreen(role: roleCard.role),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween(begin: 0.92, end: 1.0).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        ),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: roleCard.color.withValues(alpha: isHovered ? 0.3 : 0.1),
              blurRadius: isHovered ? 30 : 15,
              spreadRadius: isHovered ? 4 : 0,
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: roleCard.color.withValues(alpha: 0.2),
              width: 1.5,
            ),
            gradient: LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.95),
                Colors.white.withValues(alpha: 0.85),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: _Glass(
            radius: 20,
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon with gradient background
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          roleCard.color.withValues(alpha: 0.2),
                          roleCard.color.withValues(alpha: 0.1),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: roleCard.color.withValues(alpha: 0.2),
                          blurRadius: 15,
                        ),
                      ],
                    ),
                    child: Icon(roleCard.icon, color: roleCard.color, size: 36),
                  ),
                  const SizedBox(height: 20),

                  // Title
                  Text(
                    roleCard.title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),

                  // Hindi text
                  Text(roleCard.hindi, style: AppTypography.hindi),
                  const SizedBox(height: 16),

                  // Features list
                  ...roleCard.features.map(
                    (feature) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: roleCard.color,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              feature,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // CTA Button
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          roleCard.color,
                          roleCard.color.withValues(alpha: 0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: null,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'Sign In',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white.withValues(alpha: 0.8),
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- academics

class _Academics extends StatelessWidget {
  const _Academics({super.key});
  @override
  Widget build(BuildContext context) {
    const levels = [
      (
        Icons.child_care_rounded,
        'Primary',
        'Classes 1–5',
        'Foundations in language, numbers and curiosity through play and activity.',
        Color(0xFFFF6B6B),
      ),
      (
        Icons.auto_stories_rounded,
        'Middle school',
        'Classes 6–8',
        'Science, social studies and languages, with projects and labs.',
        Color(0xFF9B1B3D),
      ),
      (
        Icons.workspace_premium_rounded,
        'Secondary',
        'Classes 9–12',
        'Board preparation, streams and career guidance.',
        Color(0xFFFFB84D),
      ),
    ];
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.of(context).size.width < 900 ? 20 : 80,
        vertical: 90,
      ),
      color: const Color(0xFFFBEFEF),
      child: Column(
        children: [
          const _SectionTitle('ACADEMICS', 'Our Comprehensive Curriculum'),
          const SizedBox(height: 48),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Wrap(
              spacing: 24,
              runSpacing: 24,
              alignment: WrapAlignment.center,
              children: [
                for (final l in levels)
                  Container(
                    width: 370,
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border(top: BorderSide(color: l.$5, width: 4)),
                      boxShadow: [
                        BoxShadow(
                          color: l.$5.withValues(alpha: 0.16),
                          blurRadius: 30,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: l.$5.withValues(alpha: 0.16),
                          ),
                          child: Icon(l.$1, color: l.$5, size: 30),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l.$2,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          l.$3,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: l.$5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l.$4,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.55,
                            color: AppColors.textSecondary,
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

// ---------------------------------------------------------------- counters

class _Counters extends StatelessWidget {
  const _Counters({super.key, required this.visible});
  final bool visible;

  static String _fmt(int v) => v >= 1000
      ? '${v ~/ 1000},${(v % 1000).toString().padLeft(3, '0')}'
      : '$v';

  @override
  Widget build(BuildContext context) {
    const stats = [
      (Icons.groups_rounded, 1200, '+', 'Students'),
      (Icons.person_rounded, 65, '', 'Qualified teachers'),
      (Icons.emoji_events_rounded, 98, '%', 'Board results'),
      (Icons.map_rounded, 12, ' acres', 'Campus'),
      (Icons.sports_cricket_rounded, 10, '+', 'Sports & clubs'),
      (Icons.card_giftcard_rounded, 25, '', 'Scholarships'),
    ];
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.of(context).size.width < 900 ? 20 : 80,
        vertical: 90,
      ),
      decoration: const BoxDecoration(gradient: AppGradients.heroGradient),
      child: Column(
        children: [
          const _SectionTitle(
            'BY THE NUMBERS',
            'Our Numerical Impact',
            light: true,
          ),
          const SizedBox(height: 48),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Wrap(
              spacing: 20,
              runSpacing: 20,
              alignment: WrapAlignment.center,
              children: [
                for (final s in stats)
                  Container(
                    width: 180,
                    padding: const EdgeInsets.symmetric(
                      vertical: 28,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(s.$1, color: AppColors.gold, size: 32),
                        const SizedBox(height: 12),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: visible ? 1 : 0),
                          duration: const Duration(milliseconds: 1800),
                          curve: Curves.easeOutCubic,
                          builder: (_, t, _) => Text(
                            '${_fmt((s.$2 * t).round())}${s.$3}',
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.$4,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.8),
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

class _NewsSection extends StatelessWidget {
  const _NewsSection({super.key});
  @override
  Widget build(BuildContext context) {
    const news = [
      (
        Icons.celebration_rounded,
        'Annual Day Celebrations',
        '15 Dec 2026',
        'Students showcase dance, music and drama on stage.',
        Color(0xFFFF6B6B),
      ),
      (
        Icons.science_rounded,
        'Science Exhibition',
        '28 Nov 2026',
        'Class 6–10 projects judged by guest scientists.',
        Color(0xFF9B1B3D),
      ),
      (
        Icons.sports_cricket_rounded,
        'Inter-School Cricket Win',
        '12 Nov 2026',
        'Our U-16 team brings home the district trophy.',
        Color(0xFFFFB84D),
      ),
    ];
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.of(context).size.width < 900 ? 20 : 80,
        vertical: 90,
      ),
      color: AppColors.bgLight,
      child: Column(
        children: [
          const _SectionTitle('NEWS & EVENTS', 'Happening at School'),
          const SizedBox(height: 48),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Wrap(
              spacing: 24,
              runSpacing: 24,
              alignment: WrapAlignment.center,
              children: [
                for (final n in news)
                  Container(
                    width: 370,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.07),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 170,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                n.$5,
                                n.$5.withValues(alpha: 0.55),
                                AppColors.indigo,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Icon(
                            n.$1,
                            color: Colors.white.withValues(alpha: 0.9),
                            size: 64,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.$3,
                                style: TextStyle(
                                  color: n.$5,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                n.$2,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                n.$4,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'READ MORE  →',
                                style: TextStyle(
                                  color: AppColors.teal,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  letterSpacing: 0.5,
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
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- admission band

class _BannerStrip extends StatelessWidget {
  const _BannerStrip();
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: const Color(0xFFFFF6EE),
    padding: EdgeInsets.symmetric(
      horizontal: MediaQuery.of(context).size.width < 900 ? 16 : 80,
      vertical: 56,
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Image.asset(
            'assets/images/back_to_school_banner.png',
            fit: BoxFit.cover,
            width: double.infinity,
          ),
        ),
      ),
    ),
  );
}

class _AdmissionBand extends StatelessWidget {
  const _AdmissionBand({super.key});
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 900;
    final poster = Transform.rotate(
      angle: narrow ? 0 : 0.03,
      child: Container(
        width: narrow ? 260 : 300,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            'assets/images/admission_poster.png',
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: narrow
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          "We're waiting for you",
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: narrow ? 16 : 20,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Join us today',
          textAlign: narrow ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: Colors.white,
            fontSize: narrow ? 40 : 72,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.5,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 30),
        _WhiteButton(
          label: 'ADMISSION ENQUIRY',
          onTap: () => _enquiry(context),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: narrow ? 64 : 90),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2A0710), Color(0xFF5A0F25), Color(0xFF800020)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: narrow
              ? Column(children: [words, const SizedBox(height: 40), poster])
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: words),
                    const SizedBox(width: 40),
                    poster,
                  ],
                ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- footer

class _FooterSection extends StatelessWidget {
  const _FooterSection({super.key});

  Widget _col(String title, List<(String, VoidCallback?)> items) => SizedBox(
    width: 200,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.gold,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 14),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: i.$2,
              child: Text(
                i.$1,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 15,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).size.width < 900 ? 20.0 : 80.0;
    return Container(
      width: double.infinity,
      color: const Color(0xFF1C050B),
      padding: EdgeInsets.fromLTRB(pad, 64, pad, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            children: [
              Wrap(
                spacing: 48,
                runSpacing: 36,
                children: [
                  SizedBox(
                    width: 320,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AppGradients.accentGradient,
                              ),
                              child: const Icon(
                                Icons.school_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'School Platform',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Learning today, leading tomorrow. One home for students, parents, teachers and the school office.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _col('QUICK LINKS', [
                    ('About', () => _go(_aboutKey)),
                    ('Academics', () => _go(_academicsKey)),
                    ('News & events', () => _go(_newsKey)),
                    ('Admission', () => _go(_admissionKey)),
                  ]),
                  _col('PORTALS', [
                    ('Parent', () => _go(_portalKey)),
                    ('Student', () => _go(_portalKey)),
                    ('Teacher', () => _go(_portalKey)),
                    ('School admin', () => _go(_portalKey)),
                  ]),
                  _col('CONTACT', [
                    ('School office', null),
                    if (SchoolContact.address.isNotEmpty)
                      (SchoolContact.address, null),
                    if (SchoolContact.phone.isNotEmpty)
                      (SchoolContact.phone, null),
                    if (SchoolContact.email.isNotEmpty)
                      (SchoolContact.email, null),
                    (
                      'Privacy policy',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LegalScreen.privacy(),
                        ),
                      ),
                    ),
                    (
                      'Terms of use',
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LegalScreen.terms(),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 40),
              _TricolourStrip(),
              const SizedBox(height: 18),
              Text(
                '© 2026 School Platform · Made with ♥ in India · जय हिन्द',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass blur clipped to the card's rounded shape (unclipped blur smears the whole screen).
class _Glass extends StatelessWidget {
  const _Glass({required this.radius, required this.child});
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: child,
    ),
  );
}

/// Two thin parallel lines used beside the hero subtitle.
class _DoubleLine extends StatelessWidget {
  const _DoubleLine();

  @override
  Widget build(BuildContext context) {
    final line = Container(
      width: 64,
      height: 1.2,
      color: Colors.white.withValues(alpha: 0.75),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [line, const SizedBox(height: 4), line],
    );
  }
}
