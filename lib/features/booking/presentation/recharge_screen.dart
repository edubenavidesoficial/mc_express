import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/branded_scaffold.dart';
import 'package:mc_express/features/booking/data/service_requests_api.dart';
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
  Widget build(BuildContext context) => BrandedScaffold(
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Center(child: McWordmark(compact: false)),
          const SizedBox(height: 40),
          const Center(
            child: Text(
              'RECARGAR CUENTA',
              style: TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: FutureBuilder<double>(
              future: _balanceFuture,
              builder: (context, snapshot) => Column(
                children: [
                  const Text(
                    'Saldo actual',
                    style: TextStyle(color: AppTheme.mutedText, fontSize: 18),
                  ),
                  Text(
                    '\$${(snapshot.data ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: AppTheme.yellow,
                      fontSize: 54,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            'Método de pago',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          _PaymentMethodsBox(
            selected: _method,
            onSelected: (method) => setState(() => _method = method),
          ),
          const SizedBox(height: 20),
          _RechargeAmountBox(amount: _amount),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final amount in [20.0, 50.0, 100.0]) ...[
                Expanded(
                  child: _AmountChip(
                    amount: amount,
                    selected: _amount == amount,
                    onTap: (value) => setState(() => _amount = value),
                  ),
                ),
                if (amount != 100) const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 30),
          _WalletQrCard(
            showQr: _showQr,
            saved: _qrSaved,
            onToggle: () => setState(() => _showQr = !_showQr),
            onSave: () async {
              await SessionStore.instance.saveWalletQrPreference(true);
              if (mounted) setState(() => _qrSaved = true);
            },
          ),
          const SizedBox(height: 20),
          AppButton(
            label: _saving ? 'GUARDANDO...' : 'CONFIRMAR RECARGA',
            onPressed: _saving ? null : _openVerificationSheet,
          ),
          const SizedBox(height: 12),
          const Text(
            'La recarga no se acredita automáticamente: se mostrará como En proceso hasta ser aprobada.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
          ),
          const AppBottomNav(currentIndex: 1),
        ],
      ),
    ),
  );
}

enum _RechargeMethod { transfer, card }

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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF171716),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppTheme.yellow.withValues(alpha: .45)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.qr_code_2_rounded, color: AppTheme.yellow),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'QR para recibir pagos',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Muéstralo al finalizar un trabajo para recibir pagos directamente en tu billetera MC Express.',
          style: TextStyle(color: AppTheme.mutedText, height: 1.3),
        ),
        const SizedBox(height: 14),
        if (showQr) ...[
          Center(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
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
          OutlinedButton.icon(
            onPressed: onSave,
            icon: Icon(saved ? Icons.check_rounded : Icons.bookmark_rounded),
            label: Text(saved ? 'QR GUARDADO' : 'GUARDAR MI QR'),
          ),
        ] else
          AppButton(label: 'MOSTRAR MI QR', onPressed: onToggle),
        if (showQr)
          TextButton(
            onPressed: onToggle,
            child: const Text('Omitir por ahora'),
          ),
      ],
    ),
  );
}

class _PaymentMethodsBox extends StatelessWidget {
  const _PaymentMethodsBox({required this.selected, required this.onSelected});
  final _RechargeMethod selected;
  final ValueChanged<_RechargeMethod> onSelected;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MethodItem(
          icon: Icons.account_balance_rounded,
          label: 'Transferencia',
          selected: selected == _RechargeMethod.transfer,
          onTap: () => onSelected(_RechargeMethod.transfer),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _MethodItem(
          icon: Icons.credit_card_rounded,
          label: 'Banco Guayaquil',
          selected: selected == _RechargeMethod.card,
          onTap: () => onSelected(_RechargeMethod.card),
        ),
      ),
    ],
  );
}

class _MethodItem extends StatelessWidget {
  const _MethodItem({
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
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      height: 96,
      decoration: BoxDecoration(
        color: selected
            ? AppTheme.yellow.withValues(alpha: 0.14)
            : const Color(0xFF20201D),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: selected ? AppTheme.yellow : Colors.white24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: selected ? AppTheme.yellow : Colors.white70,
            size: 34,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class _RechargeAmountBox extends StatelessWidget {
  const _RechargeAmountBox({required this.amount});
  final double amount;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFF20201D),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      'Monto a recargar: \$${amount.toStringAsFixed(2)}',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 21,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.amount,
    required this.selected,
    required this.onTap,
  });
  final double amount;
  final bool selected;
  final ValueChanged<double> onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onTap(amount),
    borderRadius: BorderRadius.circular(8),
    child: Container(
      height: 58,
      decoration: BoxDecoration(
        color: selected ? AppTheme.yellow : const Color(0xFF20201D),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        '\$${amount.toStringAsFixed(0)}',
        style: TextStyle(
          color: selected ? Colors.black : AppTheme.yellow,
          fontSize: 20,
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  );
}
