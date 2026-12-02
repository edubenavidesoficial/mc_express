import 'package:flutter/material.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:mc_express/features/booking/data/service_requests_api.dart';
import 'package:mc_express/features/professional/presentation/widgets/professional_chrome.dart';
import 'package:url_launcher/url_launcher.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final _api = ServiceRequestsApi();
  bool _isCancelling = false;

  Future<void> _callProfessional(ServiceRequestDraft? draft) async {
    final phone = draft?.professionalPhone;
    if (phone == null || phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El número de teléfono aún no está disponible.'),
        ),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri);
  }

  Future<void> _openNavigationRoute(ServiceRequestDraft? draft) async {
    final String query;
    if (draft?.latitude != null && draft?.longitude != null) {
      query = '${draft!.latitude},${draft.longitude}';
    } else if (draft?.address != null && draft!.address!.trim().isNotEmpty) {
      query = Uri.encodeComponent(draft.address!.trim());
    } else {
      query = Uri.encodeComponent('Quito, Ecuador');
    }
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$query',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _cancelWithReason(
    ServiceRequestDraft? draft,
    String reason,
  ) async {
    if (draft?.requestId == null || _isCancelling) return;
    setState(() => _isCancelling = true);
    try {
      await _api.cancelRequest(requestId: draft!.requestId!, reason: reason);
      if (!mounted) return;
      final mode = await SessionStore.instance.activeMode;
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        mode == 'professional' ? AppRoutes.professionalRadar : AppRoutes.home,
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo cancelar la solicitud')),
      );
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  void _showCancelReasons(ServiceRequestDraft? draft) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final reasons = [
          'El tiempo de espera es muy largo',
          'Ubicación o detalle incorrecto',
          'Quiero cambiar el tipo de servicio',
          'Solicitud accidental',
        ];
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '¿Por qué quieres cancelar?',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton.filled(
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFF4F4F4),
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F4F4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${draft?.professionalName ?? 'Varios profesionales'} cerca de tu ubicación',
                    style: const TextStyle(
                      color: Color(0xFF6F6F6F),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final reason in reasons)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.black,
                    ),
                    title: Text(
                      reason,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _cancelWithReason(draft, reason),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft =
        ModalRoute.of(context)?.settings.arguments as ServiceRequestDraft?;
    final hasAssigned = draft?.professionalName != null;
    final categoryName = draft?.categoryName ?? 'Servicio Express';
    final contactName = draft?.professionalName ?? 'Asignando profesional...';
    final codeText = 'MC-${draft?.requestId ?? '--'}';
    final statusTitle = hasAssigned ? 'Trabajo Aceptado' : 'Buscando Técnico';
    final statusBanner = hasAssigned ? 'En Camino' : 'Buscando';

    return Scaffold(
      backgroundColor: const Color(0xFF040404),
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _TrackingAccentPainter()),
          ),
          SafeArea(
            child: Column(
              children: [
                // Top Header matching mockup: [←]  MC TRABAJO EXPRESS
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const McTrabajoLogo(),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C0C0A),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.yellow,
                                width: 1.8,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                    child: Column(
                      children: [
                        // 1. Trabajo Aceptado Pill Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0B09),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppTheme.yellow,
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.yellow.withValues(alpha: 0.2),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.assignment_turned_in_outlined,
                                color: AppTheme.yellow,
                                size: 38,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      statusTitle,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        height: 1.05,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.eco_rounded,
                                          color: Color(0xFFA8FF1E),
                                          size: 16,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Servicio: $categoryName · $codeText',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFA8FF1E),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: Colors.black,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 2. Professional Profile Card with Call & Chat buttons
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0B09),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppTheme.yellow.withValues(alpha: 0.85),
                              width: 1.6,
                            ),
                          ),
                          child: Row(
                            children: [
                              // Avatar with verified badge
                              SizedBox(
                                width: 80,
                                height: 80,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF1F1F1C),
                                          border: Border.all(
                                            color: AppTheme.yellow,
                                            width: 2.2,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.engineering_rounded,
                                          color: AppTheme.yellow,
                                          size: 42,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFA8FF1E),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.check_rounded,
                                          color: Colors.black,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 1.2,
                                height: 68,
                                color: Colors.white24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      contactName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.star_rounded,
                                          color: AppTheme.yellow,
                                          size: 18,
                                        ),
                                        SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            '4.94 · Verificado MC',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF9C30FF),
                                            Color(0xFF7B1FA2),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: const Text(
                                        'Profesional Platino',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CircleContactIcon(
                                    icon: Icons.call_rounded,
                                    color: Colors.white,
                                    onTap: hasAssigned
                                        ? () => _callProfessional(draft)
                                        : null,
                                  ),
                                  const SizedBox(height: 8),
                                  _CircleContactIcon(
                                    icon: Icons.sms_rounded,
                                    color: AppTheme.yellow,
                                    onTap: hasAssigned
                                        ? () => Navigator.of(context).pushNamed(
                                              AppRoutes.serviceChat,
                                              arguments: draft,
                                            )
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 3. Lime Green Status Banner: 🚗 | En Camino 📍
                        Container(
                          width: double.infinity,
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB4FF21),
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFB4FF21)
                                    .withValues(alpha: 0.35),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.directions_car_filled_rounded,
                                color: Colors.black,
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 1.6,
                                height: 30,
                                color: Colors.black.withValues(alpha: 0.65),
                              ),
                              Expanded(
                                child: Text(
                                  statusBanner,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 27,
                                    fontWeight: FontWeight.w900,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.location_on_rounded,
                                color: Colors.black,
                                size: 30,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 4. Stylized Dark Route Map with Glowing Yellow Path
                        _RouteMapPreview(
                          onFocusTap: () => _openNavigationRoute(draft),
                        ),
                        const SizedBox(height: 12),

                        // 5. ETA Bar: 🕒 Tiempo estimado de llegada | 15 min
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 7, 7, 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0A09),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: AppTheme.yellow,
                              width: 1.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Tiempo estimado de llegada',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                              Container(
                                width: 1.3,
                                height: 24,
                                margin: const EdgeInsets.symmetric(horizontal: 8),
                                color: Colors.white54,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.yellow,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text(
                                  '15 min',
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
                        ),
                        const SizedBox(height: 14),

                        // 6. Primary Yellow CTA: ▶ Comenzar Ruta
                        Container(
                          width: double.infinity,
                          height: 58,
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
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _openNavigationRoute(draft),
                              borderRadius: BorderRadius.circular(99),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.black,
                                    size: 36,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Comenzar Ruta',
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 25,
                                      fontWeight: FontWeight.w900,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 7. Secondary Actions: Finalizar Servicio + Cancelar
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).pushNamed(
                                      AppRoutes.servicePayment,
                                      arguments: draft,
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFB4FF21),
                                    foregroundColor: Colors.black,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.check_circle_rounded,
                                    size: 20,
                                  ),
                                  label: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'FINALIZAR SERVICIO',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  onPressed: _isCancelling
                                      ? null
                                      : () => _showCancelReasons(draft),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFFF6B63),
                                    side: const BorderSide(
                                      color: Color(0xFFFF6B63),
                                      width: 1.5,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  child: Text(
                                    _isCancelling ? '...' : 'CANCELAR',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleContactIcon extends StatelessWidget {
  const _CircleContactIcon({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFF141412),
          shape: BoxShape.circle,
          border: Border.all(
            color: onTap != null
                ? AppTheme.yellow
                : AppTheme.yellow.withValues(alpha: 0.3),
            width: 1.8,
          ),
        ),
        child: Icon(
          icon,
          color: onTap != null ? color : Colors.white38,
          size: 20,
        ),
      ),
    );
  }
}

class _RouteMapPreview extends StatelessWidget {
  const _RouteMapPreview({required this.onFocusTap});

  final VoidCallback onFocusTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.72,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF17181A),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.yellow, width: 1.8),
          boxShadow: [
            BoxShadow(
              color: AppTheme.yellow.withValues(alpha: 0.18),
              blurRadius: 16,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _CityRoutePainter()),
            ),
            // Origin green home pin
            const Positioned(
              left: 20,
              bottom: 30,
              child: _OriginPin(),
            ),
            // Vehicle icon along route
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 0,
              child: Align(
                alignment: const Alignment(-0.1, 0.08),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.directions_car_filled_rounded,
                    color: Colors.black,
                    size: 24,
                  ),
                ),
              ),
            ),
            // Destination red pin
            const Positioned(
              right: 26,
              top: 16,
              child: Icon(
                Icons.location_on_rounded,
                color: Color(0xFFFF3B30),
                size: 46,
              ),
            ),
            // Bottom-right GPS focus button
            Positioned(
              right: 10,
              bottom: 10,
              child: InkWell(
                onTap: onFocusTap,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0A09),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.yellow, width: 1.8),
                  ),
                  child: const Icon(
                    Icons.my_location_rounded,
                    color: Colors.white,
                    size: 20,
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

class _OriginPin extends StatelessWidget {
  const _OriginPin();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: const BoxDecoration(
        color: Color(0xFFA8FF1E),
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.home_rounded,
        color: Colors.black,
        size: 22,
      ),
    );
  }
}

class _CityRoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Subtle dark park polygons
    final parkPaint = Paint()..color = const Color(0xFF1D4D23).withValues(alpha: 0.72);
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.16, size.height * 0.04)
        ..lineTo(size.width * 0.28, size.height * 0.08)
        ..lineTo(size.width * 0.24, size.height * 0.22)
        ..lineTo(size.width * 0.13, size.height * 0.18)
        ..close(),
      parkPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.62, size.height * 0.65)
        ..lineTo(size.width * 0.76, size.height * 0.60)
        ..lineTo(size.width * 0.78, size.height * 0.88)
        ..lineTo(size.width * 0.60, size.height * 0.92)
        ..close(),
      parkPaint,
    );

    // Subtle city grid roads
    final roadPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= 5; i++) {
      final y = size.height * (i / 6);
      canvas.drawLine(Offset(0, y + 12), Offset(size.width, y - 14), roadPaint);
    }
    for (var i = 1; i <= 6; i++) {
      final x = size.width * (i / 7);
      canvas.drawLine(Offset(x - 16, 0), Offset(x + 24, size.height), roadPaint);
    }

    // Glowing yellow navigation route
    final route = Path()
      ..moveTo(size.width * 0.12, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.66,
        size.width * 0.48,
        size.height * 0.52,
      )
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height * 0.38,
        size.width * 0.86,
        size.height * 0.36,
      );

    canvas.drawPath(
      route,
      Paint()
        ..color = AppTheme.yellow.withValues(alpha: 0.32)
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      route,
      Paint()
        ..color = AppTheme.yellow
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TrackingAccentPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final topCorner = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.12, 0)
      ..lineTo(0, size.height * 0.07)
      ..close();
    canvas.drawPath(topCorner, Paint()..color = AppTheme.yellow);

    final bottomCorner = Path()
      ..moveTo(size.width * 0.72, size.height)
      ..lineTo(size.width, size.height * 0.93)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(bottomCorner, Paint()..color = AppTheme.yellow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
