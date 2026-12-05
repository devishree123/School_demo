import 'dart:ui';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/tilt_card.dart';
import 'login_screen.dart';

/// Cinematic public landing page with glassmorphism, parallax, and 3D effects.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> with SingleTickerProviderStateMixin {
  late ScrollController _scrollController;
  late AnimationController _animationController;
  double _scrollOffset = 0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    _scrollController.addListener(() {
      setState(() => _scrollOffset = _scrollController.offset);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: AppGradients.accentGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.school_rounded, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'School Platform',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'विद्या ददाति विनयम्',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.saffron,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          children: [
            _HeroSection(scrollOffset: _scrollOffset, animationController: _animationController),
            _TricolourStrip(),
            _RolePortalsSection(),
            _FeaturesSection(),
            _StatsSection(),
            _NewsSection(),
            _FooterSection(),
          ],
        ),
      ),
    );
  }
}

/// Cinematic hero section with animated gradient and parallax
class _HeroSection extends StatelessWidget {
  final double scrollOffset;
  final AnimationController animationController;

  const _HeroSection({
    required this.scrollOffset,
    required this.animationController,
  });

  @override
  Widget build(BuildContext context) {
    final parallax = scrollOffset * 0.5; // Parallax depth

    return Stack(
      children: [
        // Animated gradient background with layered depth
        Container(
          height: 650,
          decoration: const BoxDecoration(gradient: AppGradients.heroGradient),
          child: Stack(
            children: [
              // Animated accent orbs (glassmorphic floating elements)
              Positioned(
                top: -100 + parallax * 0.3,
                right: -50,
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.teal.withValues(alpha: 0.3),
                        AppColors.teal.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -150 + parallax * 0.2,
                left: -80,
                child: Container(
                  width: 350,
                  height: 350,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.gold.withValues(alpha: 0.2),
                        AppColors.gold.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Content with parallax effect
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.only(top: 100 + parallax * 0.1),
            child: Center(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Welcome badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified, color: AppColors.saffron, size: 16),
                          SizedBox(width: 6),
                          Text(
                            'स्वागतम् · WELCOME',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Main headline with glassmorphic effect
                    Transform.translate(
                      offset: Offset(0, parallax * 0.08),
                      child: const SizedBox(
                        width: 900,
                        child: Text(
                          'Learning Today,\nLeading Tomorrow.',
                          textAlign: TextAlign.center,
                          style: AppTypography.heroTitle,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Subheadline
                    SizedBox(
                      width: 650,
                      child: Text(
                        'One unified platform for students, parents, teachers, and school administrators. Transforming education through technology.',
                        textAlign: TextAlign.center,
                        style: AppTypography.heroSubtitle.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // CTA Buttons with glassmorphic styling
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Primary button
                        Container(
                          decoration: BoxDecoration(
                            gradient: AppGradients.accentGradient,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.teal.withValues(alpha: 0.4),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Scrollable.ensureVisible(
                                  _portalKey.currentContext ?? context,
                                  duration: const Duration(milliseconds: 800),
                                  curve: Curves.easeInOutCubic,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Text(
                                      'Sign In Now',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Secondary button (glassmorphic)
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {},
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Icon(Icons.info_outline, color: Colors.white, size: 18),
                                    SizedBox(width: 8),
                                    Text(
                                      'Learn More',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Scroll indicator at bottom
        Positioned(
          bottom: 20,
          left: 0,
          right: 0,
          child: Center(
            child: AnimatedOpacity(
              opacity: scrollOffset < 100 ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: Column(
                children: [
                  Text(
                    'Scroll to explore',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white.withValues(alpha: 0.7),
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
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
              mainAxisExtent: 380,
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

  const _PortalCardWidget({
    required this.roleCard,
    required this.isHovered,
  });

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
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                    child: Icon(
                      roleCard.icon,
                      color: roleCard.color,
                      size: 36,
                    ),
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
                  Text(
                    roleCard.hindi,
                    style: AppTypography.hindi,
                  ),
                  const SizedBox(height: 16),

                  // Features list
                  ...roleCard.features.map((feature) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: roleCard.color, size: 18),
                        const SizedBox(width: 10),
                        Text(
                          feature,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )),

                  const Spacer(),

                  // CTA Button
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [roleCard.color, roleCard.color.withValues(alpha: 0.8)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {},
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

/// Features section with glassmorphic cards
class _FeaturesSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final features = [
      (Icons.trending_up_rounded, 'Real-Time Analytics', 'Track performance and progress instantly'),
      (Icons.security_rounded, 'Secure & Verified', 'Enterprise-grade security for your data'),
      (Icons.language_rounded, 'Multilingual', 'हिन्दी · English · Regional languages'),
      (Icons.notifications_active_rounded, 'Instant Updates', 'Get real-time notifications'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 60),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.bgLight, Color(0xFFF0F9FF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          const Text(
            'Why Choose Our Platform',
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 48),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 300,
              mainAxisExtent: 220,
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
            ),
            itemCount: features.length,
            itemBuilder: (context, index) {
              final (icon, title, desc) = features[index];
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.1),
                    width: 1.5,
                  ),
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.7),
                      Colors.white.withValues(alpha: 0.5),
                    ],
                  ),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppGradients.accentGradient,
                          ),
                          child: Icon(icon, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          style: AppTypography.featureTitle,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          desc,
                          style: AppTypography.featureBody,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Statistics section
class _StatsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final stats = [
      ('1,200+', 'Students', Icons.groups_rounded),
      ('65', 'Qualified Teachers', Icons.person_rounded),
      ('98%', 'Success Rate', Icons.trending_up_rounded),
      ('24/7', 'Support', Icons.headset_mic_rounded),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 60),
      decoration: const BoxDecoration(gradient: AppGradients.heroGradient),
      child: Column(
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisExtent: 160,
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
            ),
            itemCount: stats.length,
            itemBuilder: (context, index) {
              final (number, label, icon) = stats[index];
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1.5,
                  ),
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: AppColors.gold, size: 32),
                        const SizedBox(height: 12),
                        Text(
                          number,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// News/Updates section
class _NewsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final news = [
      ('🏆', 'Annual Day Success', 'Students showcase talents in grand celebration'),
      ('🔬', 'Science Fair Winners', 'Class 8 robotics project wins national award'),
      ('⚽', 'Sports Champions', 'Cricket and volleyball teams triumph'),
      ('📚', 'New Library Wing', 'Digital library with 10,000+ e-books launched'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 60),
      color: AppColors.bgLight,
      child: Column(
        children: [
          const Text(
            'Latest News',
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 48),
          ...news.map((item) {
            final (emoji, title, desc) = item;
            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.1),
                    width: 1.5,
                  ),
                  color: Colors.white,
                ),
                child: Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 32)),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppTypography.featureTitle,
                          ),
                          const SizedBox(height: 6),
                          Text(desc, style: AppTypography.featureBody),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: AppColors.teal, size: 24),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Footer section
class _FooterSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: const BoxDecoration(
        gradient: AppGradients.heroGradient,
        border: Border(
          top: BorderSide(color: Colors.white, width: 0.3),
        ),
      ),
      child: Column(
        children: [
          _TricolourStrip(),
          const SizedBox(height: 20),
          Text(
            '© 2026 School Platform · Made with ♥ in India · जय हिन्द',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () {},
                child: const Text(
                  'Privacy Policy',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () {},
                child: const Text(
                  'Terms of Service',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () {},
                child: const Text(
                  'Contact Us',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
