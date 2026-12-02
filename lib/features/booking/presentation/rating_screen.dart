import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:mc_express/features/booking/data/service_requests_api.dart';

class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key});

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  final _api = ServiceRequestsApi();
  final _commentController = TextEditingController();
  int _rating = 5;
  bool _saving = false;
  bool _isProfessionalMode = false;

  @override
  void initState() {
    super.initState();
    SessionStore.instance.activeMode.then((mode) {
      if (!mounted) return;
      setState(() => _isProfessionalMode = mode == 'professional');
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit(ServiceRequestDraft? draft) async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    if (draft?.requestId != null && draft?.professionalId != null) {
      setState(() => _saving = true);
      try {
        await _api.review(
          requestId: draft!.requestId!,
          professionalId: draft.professionalId!,
          rating: _rating,
          comment: _commentController.text.trim().isEmpty
              ? 'Calificación enviada desde la app'
              : _commentController.text.trim(),
        );
      } catch (_) {
        // Still allow finishing cleanly even if the server is temporarily unavailable.
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(AppRoutes.goodbye, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final draft =
        ModalRoute.of(context)?.settings.arguments as ServiceRequestDraft?;
    final targetLabel = _isProfessionalMode
        ? 'a este cliente?'
        : (draft?.professionalName != null
              ? 'a ${draft!.professionalName}?'
              : 'a este profesional?');

    return Scaffold(
      backgroundColor: const Color(0xFF030303),
      body: Stack(
        children: [
          // Background: subtle honeycomb + top-left / bottom-right golden streaks
          Positioned.fill(
            child: CustomPaint(painter: McFinishedBackdropPainter()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 36,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Hero MC Handshake Emblem
                      const McFinishedEmblem(),
                      const SizedBox(height: 22),

                      // ¡TRABAJO FINALIZADO!
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                              letterSpacing: 0.4,
                            ),
                            children: [
                              TextSpan(
                                text: '¡TRABAJO ',
                                style: TextStyle(color: Colors.white),
                              ),
                              TextSpan(
                                text: 'FINALIZADO!',
                                style: TextStyle(color: AppTheme.yellow),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const McLightningDivider(),
                      const SizedBox(height: 18),

                      // ¿Cómo calificas a ...?
                      RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                          children: [
                            const TextSpan(
                              text: '¿Cómo ',
                              style: TextStyle(color: Colors.white),
                            ),
                            const TextSpan(
                              text: 'calificas ',
                              style: TextStyle(
                                color: AppTheme.yellow,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            TextSpan(
                              text: targetLabel,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 5 Large Glowing Stars
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 4,
                        children: [
                          for (var index = 1; index <= 5; index++)
                            GestureDetector(
                              onTap: () => setState(() => _rating = index),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 4,
                                ),
                                child: Icon(
                                  index <= _rating
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  color: index == 4 && index <= _rating
                                      ? const Color(0xFFFFB300)
                                      : AppTheme.yellow,
                                  size: 48,
                                  shadows: index <= _rating
                                      ? [
                                          Shadow(
                                            color: AppTheme.yellow.withValues(
                                              alpha: 0.6,
                                            ),
                                            blurRadius: 14,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Glowing Neon Yellow Comment Box with Edit Icon
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 112),
                        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF070706),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppTheme.yellow,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.yellow.withValues(alpha: 0.35),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _commentController,
                                maxLines: 4,
                                minLines: 3,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  hintText: 'Deja un comentario breve...',
                                  hintStyle: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(top: 6, left: 8),
                              child: Icon(
                                Icons.edit_outlined,
                                color: Colors.white70,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Community Trust Message matching mockup
                      const Text(
                        '¡Tu calificación es muy importante\npara fortalecer la confianza',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          const Text(
                            'en',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.yellow,
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.yellow.withValues(alpha: 0.4),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: const Text(
                              'nuestra comunidad!',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const McLightningDivider(),
                      const SizedBox(height: 24),

                      // Primary CTA Button: FINALIZAR
                      Container(
                        width: double.infinity,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFEE32), Color(0xFFFFC800)],
                          ),
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.yellow.withValues(alpha: 0.45),
                              blurRadius: 18,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _saving ? null : () => _submit(draft),
                            borderRadius: BorderRadius.circular(99),
                            child: Center(
                              child: Text(
                                _saving ? 'GUARDANDO...' : 'FINALIZAR',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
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
        ],
      ),
    );
  }
}

class McFinishedEmblem extends StatelessWidget {
  const McFinishedEmblem({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 150,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.yellow.withValues(alpha: 0.35),
                    blurRadius: 42,
                    spreadRadius: 8,
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MC',
                  style: TextStyle(
                    color: AppTheme.yellow,
                    fontSize: 64,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    height: 0.88,
                    shadows: [
                      Shadow(
                        color: AppTheme.yellow.withValues(alpha: 0.7),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Icon(
                  Icons.handshake_rounded,
                  color: AppTheme.yellow,
                  size: 56,
                ),
                const SizedBox(height: 4),
                Transform.rotate(
                  angle: -0.05,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.yellow, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.yellow.withValues(alpha: 0.4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: const Text(
                      'TRABAJO EXPRESS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class McLightningDivider extends StatelessWidget {
  const McLightningDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.transparent, AppTheme.yellow],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.bolt_rounded, color: AppTheme.yellow, size: 22),
        ),
        Expanded(
          child: Container(
            height: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.yellow, Colors.transparent],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class McFinishedBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final hexPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppTheme.yellow.withValues(alpha: 0.16);

    const double radius = 26;
    final double h = math.sqrt(3) * radius;
    for (double y = -h; y < size.height + h; y += h) {
      final int row = (y / h).round();
      for (double x = -radius; x < size.width + radius; x += radius * 3) {
        final double cx = x + (row.isEven ? 0 : radius * 1.5);
        final inTopRight = cx > size.width * 0.65 && y < size.height * 0.35;
        final inBottomLeft = cx < size.width * 0.35 && y > size.height * 0.68;
        if (!inTopRight && !inBottomLeft) continue;
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final angle = math.pi / 6 + i * math.pi / 3;
          final pt = Offset(
            cx + radius * math.cos(angle),
            y + radius * math.sin(angle),
          );
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, hexPaint);
      }
    }

    // Bottom golden decorative wave ribbon
    final wave = Path()
      ..moveTo(size.width * 0.25, size.height)
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height - 42,
        size.width,
        size.height - 34,
      )
      ..lineTo(size.width, size.height - 18)
      ..quadraticBezierTo(
        size.width * 0.64,
        size.height - 24,
        size.width * 0.38,
        size.height,
      )
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = AppTheme.yellow.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
