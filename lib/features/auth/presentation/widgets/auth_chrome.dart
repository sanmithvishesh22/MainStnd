import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';

/// Shared MainStnd auth visual language.
///
/// The Login screen is the single source of truth: every color, radius,
/// spacing, and decoration here matches it exactly. Signup consumes the
/// same pieces instead of duplicating styling.
class AuthColors {
  const AuthColors._();

  /// Primary background (#496791).
  static const background = AppColors.loginBackground;

  /// Cards (#2C2F38).
  static const card = AppColors.coal;

  /// Main accent (#FFCD00).
  static const accent = AppColors.amber;

  /// Text on the accent (#192230).
  static const onAccent = AppColors.ink;

  static const primaryText = Colors.white;

  /// Secondary text (light muted gray).
  static const muted = Color(0xFFB4BDC7);

  static const errorText = Color(0xFFFF8A80);

  /// Login input fill (single definition lives on [AppColors]).
  static const loginFieldFill = AppColors.fieldFill;

  /// Signup input fill.
  static const signupFieldFill = Color(0xFF6F8FB8);

  static const googleButton = Color(0xFFFEFEFE);
  static const googleText = Color(0xFF172033);
  static const googleBorder = Color(0xFFE2E8F0);
}

/// Status/navigation bars blend into the auth background.
const authOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: AuthColors.background,
  systemNavigationBarIconBrightness: Brightness.light,
);

/// Rounded input used by every auth field.
InputDecoration authFieldDecoration({
  required String hint,
  required Color fillColor,
  required bool focused,
  required IconData icon,
  Widget? suffix,
  EdgeInsetsGeometry? contentPadding,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AuthColors.muted),
    filled: true,
    fillColor: fillColor,
    prefixIcon: Icon(
      icon,
      color: focused ? AuthColors.accent : AuthColors.muted,
    ),
    suffixIcon: suffix,
    contentPadding:
        contentPadding ??
        const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.graphite),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AuthColors.accent, width: 1.5),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.graphite),
    ),
  );
}

/// Dark card shared by the auth forms.
BoxDecoration authCardDecoration() {
  return BoxDecoration(
    color: AuthColors.card,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.25),
        blurRadius: 24,
        offset: const Offset(0, 12),
      ),
    ],
  );
}

/// Yellow primary CTA (Sign in / Create account).
ButtonStyle authPrimaryButtonStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: AuthColors.accent,
    foregroundColor: AuthColors.onAccent,
    disabledBackgroundColor: AuthColors.accent.withValues(alpha: 0.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
  );
}

/// White Google-branded button.
ButtonStyle authGoogleButtonStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: AuthColors.googleButton,
    foregroundColor: AuthColors.googleText,
    disabledBackgroundColor: AuthColors.googleButton.withValues(alpha: 0.7),
    elevation: 2,
    shadowColor: Colors.black.withValues(alpha: 0.35),
    side: const BorderSide(color: AuthColors.googleBorder),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
  );
}

/// Small label above each auth field.
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AuthColors.primaryText,
      ),
    );
  }
}

/// Title + subtitle block (Welcome back / Create your account).
class AuthHeading extends StatelessWidget {
  const AuthHeading({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AuthColors.primaryText,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AuthColors.muted),
        ),
      ],
    );
  }
}

/// Single MainStnd branding area (logo + name + tagline).
///
/// [compact] tightens the internal gaps for taller screens (Signup) while
/// keeping logo size and typography identical. Defaults to the Login look.
class MainstndBrand extends StatelessWidget {
  const MainstndBrand({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _LogoBox(),
        SizedBox(height: compact ? 5 : 8),
        const Text(
          'MainStnd',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AuthColors.primaryText,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: compact ? 1 : 6),
        const Text(
          'Ride smarter. Maintain better.',
          style: TextStyle(fontSize: 13, color: AuthColors.muted),
        ),
      ],
    );
  }
}

class _LogoBox extends StatelessWidget {
  const _LogoBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AuthColors.accent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(
        Icons.two_wheeler,
        color: AuthColors.onAccent,
        size: 30,
      ),
    );
  }
}

/// Muted divider with a centered label.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AppColors.graphite)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or',
            style: TextStyle(color: AuthColors.muted, fontSize: 13),
          ),
        ),
        Expanded(child: Divider(color: AppColors.graphite)),
      ],
    );
  }
}

/// Centered error banner used by the auth forms.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AuthColors.errorText.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AuthColors.errorText.withValues(alpha: 0.35)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AuthColors.errorText, fontSize: 13),
      ),
    );
  }
}

/// Bottom account-switch link ("...? " muted + accent action).
class AuthBottomLink extends StatelessWidget {
  const AuthBottomLink({
    super.key,
    required this.leading,
    required this.actionLabel,
    required this.onPressed,
  });

  final String leading;
  final String actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          leading,
          style: const TextStyle(color: AuthColors.muted, fontSize: 14),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            actionLabel,
            style: const TextStyle(
              color: AuthColors.accent,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}

/// Full-screen auth scaffold: continuous background, two partially
/// off-screen spinning wheels behind a responsive centered column.
///
/// [children] is the column content; screens place [Spacer]s inside it to
/// distribute leftover viewport height (they collapse to zero when the
/// content overflows and scrolls).
class AuthScreenShell extends StatelessWidget {
  const AuthScreenShell({
    super.key,
    required this.wheelAnimation,
    required this.children,
  });

  final Animation<double> wheelAnimation;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Responsive wheel size: scales with the shortest side so the
    // partially-off-screen placement works on small and large phones.
    final wheelSize = (MediaQuery.sizeOf(context).shortestSide * 0.72).clamp(
      200.0,
      320.0,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: authOverlayStyle,
      // Own Scaffold: pushed routes (Signup) have no ancestor Scaffold or
      // Material, which TextField/IconButton require. The default
      // dark-theme Scaffold background is overridden to keep one
      // continuous auth background.
      child: Scaffold(
        backgroundColor: AuthColors.background,
        body: Stack(
          children: [
            // Decorative background wheels: partially off-screen,
            // behind the content, never blocking input.
            Positioned(
              top: -wheelSize * 0.42,
              right: -wheelSize * 0.42,
              child: SpinningWheel(animation: wheelAnimation, size: wheelSize),
            ),
            Positioned(
              bottom: -wheelSize * 0.46,
              left: -wheelSize * 0.46,
              child: SpinningWheel(
                animation: wheelAnimation,
                size: wheelSize * 1.15,
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: LayoutBuilder(
                    builder: (context, viewport) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: viewport.maxHeight,
                        ),
                        // Fills the viewport so Spacers distribute leftover
                        // height instead of leaving one dead zone above the
                        // navigation bar.
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One decorative motorcycle wheel: slow infinite rotation driven by the
/// screen's shared controller. Wrapped in low opacity so it stays a
/// background accent; only this subtree rebuilds on tick.
class SpinningWheel extends StatelessWidget {
  const SpinningWheel({super.key, required this.animation, required this.size});

  final Animation<double> animation;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.38,
      child: RotationTransition(
        turns: animation,
        child: CustomPaint(
          size: Size.square(size),
          painter: const WheelPainter(),
        ),
      ),
    );
  }
}

/// Minimalist wheel: outer rim, inner rim, thin spokes, small amber hub.
/// Muted MainStnd tones; subtle by design.
class WheelPainter extends CustomPainter {
  const WheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.07
      ..color = AppColors.coal;
    canvas.drawCircle(center, radius * 0.93, rim);

    final innerRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.025
      ..color = AppColors.coal;
    canvas.drawCircle(center, radius * 0.72, innerRim);

    final spoke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.02
      ..color = AppColors.graphite;
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * radius * 0.14,
        center + direction * radius * 0.70,
        spoke,
      );
    }

    final disc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.02
      ..color = AppColors.graphite;
    canvas.drawCircle(center, radius * 0.3, disc);

    canvas.drawCircle(center, radius * 0.07, Paint()..color = AppColors.amber);
  }

  @override
  bool shouldRepaint(WheelPainter oldDelegate) => false;
}

/// Official-style multicolor Google "G" painted locally (no new
/// dependency): four arcs plus the horizontal bar.
class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(size: Size(24, 24), painter: GoogleGLogoPainter());
  }
}

class GoogleGLogoPainter extends CustomPainter {
  const GoogleGLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final stroke = side * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      side - stroke,
      side - stroke,
    );
    Paint segment(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt
      ..color = color;

    const degree = math.pi / 180;
    // Right side (blue), bottom (green), lower-left (yellow), top (red).
    canvas.drawArc(
      rect,
      -60 * degree,
      150 * degree,
      false,
      segment(const Color(0xFF4285F4)),
    );
    canvas.drawArc(
      rect,
      90 * degree,
      60 * degree,
      false,
      segment(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      150 * degree,
      60 * degree,
      false,
      segment(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      210 * degree,
      90 * degree,
      false,
      segment(const Color(0xFFEA4335)),
    );

    // Horizontal bar from the center to the right edge.
    final barHeight = stroke * 0.95;
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2 + side * 0.13, size.height / 2),
        width: side * 0.52,
        height: barHeight,
      ),
      Radius.circular(barHeight / 2),
    );
    canvas.drawRRect(bar, Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(GoogleGLogoPainter oldDelegate) => false;
}
