import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mc_express/core/notifications/app_notification_monitor.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/branded_scaffold.dart';
import 'package:mc_express/features/booking/data/service_requests_api.dart';
import 'package:mc_express/features/professional/presentation/widgets/professional_chrome.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class RechargeScreen extends StatefulWidget {
  const RechargeScreen({super.key});

  @override
  State<RechargeScreen> createState() => _RechargeScreenState();
}

class _RechargeScreenState extends State<RechargeScreen> {
  static final _bankPaymentUri = Uri.parse(
    'https://pagos.bancoguayaquil.com/payment/852793',
  );
  final _api = ServiceRequestsApi();
  late Future<double> _balanceFuture;
  double _amount = 20;
  _RechargeMethod _method = _RechargeMethod.transfer;
  bool _saving = false;
  bool _showQr = false;
  bool _qrSaved = false;

  @override
  void initState() {
    super.initState();
    _balanceFuture = _api.walletBalance();
  }

  Future<void> _submit(String reference, XFile? proof) async {
    setState(() => _saving = true);
    try {
      String? proofData;
      if (proof != null) {
        final bytes = await proof.readAsBytes();
        if (bytes.length > 3 * 1024 * 1024) {
          throw StateError(
            'El comprobante supera 3 MB. Selecciona una imagen más liviana.',
          );
        }
        proofData = base64Encode(bytes);
      }
      await _api.rechargeWallet(
        amount: _amount,
        paymentMethod: _method.name,
        reference: reference,
        proofData: proofData,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openVerificationSheet() async {
    final reference = TextEditingController();
    final picker = ImagePicker();
    XFile? proof;
    String? error;
    var submitting = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF181816),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            22,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _method == _RechargeMethod.transfer
                    ? 'Datos de transferencia'
                    : 'Datos de pago con tarjeta',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Recarga de \$${_amount.toStringAsFixed(2)}. Administración verificará el pago antes de acreditar el saldo.',
                style: const TextStyle(color: AppTheme.mutedText, fontSize: 14),
              ),
              if (_method == _RechargeMethod.card) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF242421),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppTheme.yellow.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.verified_user_rounded,
                            color: AppTheme.yellow,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Pago seguro Banco Guayaquil',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Completa el pago seguro y regresa para ingresar su referencia.',
                        style: TextStyle(
                          color: AppTheme.mutedText,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: submitting
                            ? null
                            : () async {
                                final opened = await launchUrl(
                                  _bankPaymentUri,
                                  mode: LaunchMode.inAppBrowserView,
                                );
                                if (!opened) {
                                  setSheetState(
                                    () => error =
                                        'No se pudo abrir el pago seguro de Banco Guayaquil.',
                                  );
                                }
                              },
                        child: const Text('ABRIR PAGO SEGURO'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              TextField(
                controller: reference,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: _method == _RechargeMethod.transfer
                      ? 'Número de transferencia'
                      : 'Código o referencia de pago',
                  labelStyle: const TextStyle(color: AppTheme.mutedText),
                  filled: true,
                  fillColor: const Color(0xFF252525),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: submitting
                    ? null
                    : () async {
                        final image = await picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 80,
                          maxWidth: 1600,
                        );
                        if (image != null) setSheetState(() => proof = image);
                      },
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(
                  proof == null
                      ? _method == _RechargeMethod.transfer
                            ? 'ADJUNTAR COMPROBANTE *'
                            : 'ADJUNTAR COMPROBANTE (OPCIONAL)'
                      : 'COMPROBANTE ADJUNTADO',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: const TextStyle(color: Color(0xFFFF6B6B))),
              ],
              const SizedBox(height: 18),
              AppButton(
                label: submitting ? 'ENVIANDO...' : 'ENVIAR A VALIDACIÓN',
                onPressed: submitting
                    ? null
                    : () async {
                        if (reference.text.trim().isEmpty ||
                            (_method == _RechargeMethod.transfer &&
                                proof == null)) {
                          setSheetState(
                            () => error = _method == _RechargeMethod.transfer
                                ? 'Ingresa el número y adjunta el comprobante.'
                                : 'Ingresa la referencia del pago.',
                          );
                          return;
                        }
                        setSheetState(() => submitting = true);
                        try {
                          await _submit(reference.text.trim(), proof);
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                          if (!mounted) return;
                          await _showSubmittedDialog();
                          if (mounted) {
                            setState(
                              () => _balanceFuture = _api.walletBalance(),
                            );
                          }
                          if (mounted) {
                            Navigator.of(
                              this.context,
                            ).pushNamed(AppRoutes.history);
                          }
                        } catch (exception) {
                          setSheetState(
                            () => error = exception.toString().isEmpty
                                ? 'No se pudo enviar la solicitud. Inténtalo nuevamente.'
                                : exception.toString(),
                          );
                        } finally {
                          if (sheetContext.mounted) {
                            setSheetState(() => submitting = false);
                          }
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
    reference.dispose();
  }

  Future<void> _showSubmittedDialog() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppTheme.yellow.withValues(alpha: .65)),
      ),
      title: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFF62D62F),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 48,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'RECARGA ENVIADA',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
      content: const Text(
        'Recibimos tu comprobante. Administración verificará el pago y actualizará tu saldo cuando lo apruebe.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.mutedText, height: 1.35),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.yellow,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('VER HISTORIAL'),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040404),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.5),
                  radius: 1.15,
                  colors: [
                    AppTheme.yellow.withValues(alpha: 0.14),
                    const Color(0xFF070706),
                    const Color(0xFF020202),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Header: yellow back arrow, MC Trabajo Express logo, bell
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                  child: SizedBox(
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 48),
                          child: McTrabajoLogo(),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppTheme.yellow,
                              size: 28,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: ValueListenableBuilder<int>(
                            valueListenable:
                                AppNotificationMonitor.instance.unreadCount,
                            builder: (context, count, _) => IconButton(
                              onPressed: () {
                                AppNotificationMonitor.instance.markAllRead();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Notificaciones revisadas.',
                                    ),
                                  ),
                                );
                              },
                              icon: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  const Icon(
                                    Icons.notifications_none_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                  if (count > 0)
                                    const Positioned(
                                      top: 1,
                                      right: 1,
                                      child: CircleAvatar(
                                        radius: 4.5,
                                        backgroundColor: Color(0xFFFF2D2D),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Golden curved accent wave
                SizedBox(
                  width: double.infinity,
                  height: 18,
                  child: CustomPaint(painter: _GoldenWavePainter()),
                ),

                // Main Scrollable Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Subtle compact title + current balance bar
                        FutureBuilder<double>(
                          future: _balanceFuture,
                          builder: (context, snapshot) {
                            final balance = snapshot.data ?? 0;
                            return Row(
                              children: [
                                const Text(
                                  'RECARGAR CUENTA',
                                  style: TextStyle(
                                    color: AppTheme.mutedText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF151513),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: AppTheme.yellow.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    'Saldo: \$${balance.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: AppTheme.yellow,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),

                        // Section 1: Método de pago
                        const Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              color: AppTheme.yellow,
                              size: 26,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Método de pago',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _PaymentMethodsBox(
                          selected: _method,
                          onSelected: (method) =>
                              setState(() => _method = method),
                        ),
                        const SizedBox(height: 20),

                        // Section 2: Monto a recargar: $20.00
                        _RechargeAmountHeader(amount: _amount),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final amount in [20.0, 50.0, 100.0]) ...[
                              Expanded(
                                child: _AmountPill(
                                  amount: amount,
                                  selected: _amount == amount,
                                  onTap: (value) =>
                                      setState(() => _amount = value),
                                ),
                              ),
                              if (amount != 100) const SizedBox(width: 10),
                            ],
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Section 3: QR para recibir pagos
                        _WalletQrCard(
                          showQr: _showQr,
                          saved: _qrSaved,
                          onToggle: () => setState(() => _showQr = !_showQr),
                          onSave: () async {
                            await SessionStore.instance.saveWalletQrPreference(
                              true,
                            );
                            if (mounted) setState(() => _qrSaved = true);
                          },
                        ),
                        const SizedBox(height: 16),

                        // Primary CTA: CONFIRMAR RECARGA
                        _GlowPillButton(
                          icon: Icons.account_balance_wallet_outlined,
                          label: _saving ? 'GUARDANDO...' : 'CONFIRMAR RECARGA',
                          onPressed: _saving ? null : _openVerificationSheet,
                        ),
                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            'La recarga no se acredita automáticamente:\nse mostrará como En proceso hasta ser aprobada.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Styled Bottom Nav matching mockup
                const _WalletBottomNav(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _RechargeMethod { transfer, card }

class _GoldenWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.25,
        -size.height * 0.15,
        size.width * 0.52,
        size.height * 0.6,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 1.15,
        size.width,
        size.height * 0.25,
      )
      ..lineTo(size.width, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 1.25,
        size.width * 0.5,
        size.height * 0.78,
      )
      ..quadraticBezierTo(
        size.width * 0.24,
        size.height * 0.25,
        0,
        size.height * 0.9,
      )
      ..close();

    final glowPaint = Paint()
      ..color = AppTheme.yellow.withValues(alpha: 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, glowPaint);

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFFFD523),
          Color(0xFFFFEA66),
          Color(0xFFE5A800),
          Color(0xFFFFD523),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PaymentMethodsBox extends StatelessWidget {
  const _PaymentMethodsBox({required this.selected, required this.onSelected});
  final _RechargeMethod selected;
  final ValueChanged<_RechargeMethod> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MethodCard(
          icon: Icons.account_balance_rounded,
          label: 'Transferencia',
          selected: selected == _RechargeMethod.transfer,
          onTap: () => onSelected(_RechargeMethod.transfer),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _MethodCard(
          icon: Icons.credit_card_rounded,
          label: 'Banco Guayaquil',
          selected: selected == _RechargeMethod.card,
          onTap: () => onSelected(_RechargeMethod.card),
        ),
      ),
    ],
  );
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 102,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1A1809) : const Color(0xFF141413),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppTheme.yellow : Colors.white24,
            width: selected ? 2 : 1.2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.yellow.withValues(alpha: 0.45),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            if (selected)
              const Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.yellow,
                  size: 22,
                ),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: selected ? AppTheme.yellow : Colors.white,
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RechargeAmountHeader extends StatelessWidget {
  const _RechargeAmountHeader({required this.amount});
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.monetization_on_outlined,
          color: AppTheme.yellow,
          size: 26,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                ),
                children: [
                  const TextSpan(
                    text: 'Monto a recargar: ',
                    style: TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: '\$${amount.toStringAsFixed(2)}',
                    style: const TextStyle(color: AppTheme.yellow),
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

class _AmountPill extends StatelessWidget {
  const _AmountPill({
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final double amount;
  final bool selected;
  final ValueChanged<double> onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onTap(amount),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFEE32), Color(0xFFFFC800)],
                )
              : null,
          color: selected ? null : const Color(0xFF0E0E0D),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppTheme.yellow
                : AppTheme.yellow.withValues(alpha: 0.65),
            width: 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.yellow.withValues(alpha: 0.45),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Text(
          '\$${amount.toStringAsFixed(0)}',
          style: TextStyle(
            color: selected ? Colors.black : AppTheme.yellow,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _WalletQrCard extends StatelessWidget {
  const _WalletQrCard({
    required this.showQr,
    required this.saved,
    required this.onToggle,
    required this.onSave,
  });

  final bool showQr;
  final bool saved;
  final VoidCallback onToggle;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      glowIntensity: 0.22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.qr_code_2_rounded,
                          color: AppTheme.yellow,
                          size: 28,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'QR para recibir pagos',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Muéstralo al finalizar un trabajo para recibir pagos directamente en tu billetera MC Trabajo Express.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Tilted mini-phone QR illustration matching mockup
              Transform.rotate(
                angle: 0.2,
                child: Container(
                  width: 68,
                  height: 102,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0A09),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.yellow, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.yellow.withValues(alpha: 0.35),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 18,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: Colors.white30,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.qr_code_2_rounded,
                          color: Colors.black,
                          size: 38,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 24,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: AppTheme.yellow.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (showQr) ...[
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: FutureBuilder<int?>(
                  future: SessionStore.instance.userId,
                  builder: (context, snapshot) => QrImageView(
                    data:
                        'mc-express://wallet/receive/${snapshot.data ?? 'account'}',
                    size: 180,
                    version: QrVersions.auto,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onSave,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.yellow,
                      side: const BorderSide(color: AppTheme.yellow),
                    ),
                    icon: Icon(
                      saved ? Icons.check_rounded : Icons.bookmark_rounded,
                    ),
                    label: Text(saved ? 'QR GUARDADO' : 'GUARDAR MI QR'),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: onToggle,
                  child: const Text(
                    'Ocultar',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ] else
            _GlowPillButton(
              icon: Icons.qr_code_2_rounded,
              label: 'MOSTRAR MI QR',
              height: 48,
              onPressed: onToggle,
            ),
        ],
      ),
    );
  }
}

class _GlowPillButton extends StatelessWidget {
  const _GlowPillButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.height = 54,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFEE32), Color(0xFFFFC800)],
        ),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [
          BoxShadow(
            color: AppTheme.yellow.withValues(alpha: 0.42),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(99),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.black, size: 24),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletBottomNav extends StatelessWidget {
  const _WalletBottomNav();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A09),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(28),
          bottom: Radius.circular(22),
        ),
        border: Border(
          top: BorderSide(
            color: AppTheme.yellow.withValues(alpha: 0.45),
            width: 1.4,
          ),
        ),
      ),
      child: Row(
        children: [
          _WalletNavItem(
            icon: Icons.home_rounded,
            label: 'Inicio',
            selected: false,
            onTap: () => Navigator.of(
              context,
            ).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false),
          ),
          _WalletNavItem(
            icon: Icons.account_balance_wallet_rounded,
            label: 'Billetera',
            selected: true,
            onTap: () {},
          ),
          _WalletNavItem(
            icon: Icons.assignment_outlined,
            label: 'Historial',
            selected: false,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.history),
          ),
          _WalletNavItem(
            icon: Icons.person_rounded,
            label: 'Cuenta',
            selected: false,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.account),
          ),
        ],
      ),
    );
  }
}

class _WalletNavItem extends StatelessWidget {
  const _WalletNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? AppTheme.yellow : Colors.white,
              size: 26,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppTheme.yellow : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            if (selected)
              Container(
                width: 44,
                height: 3,
                decoration: BoxDecoration(
                  color: AppTheme.yellow,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.yellow.withValues(alpha: 0.7),
                      blurRadius: 8,
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: 3),
          ],
        ),
      ),
    );
  }
}
