import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/branded_scaffold.dart';
import 'package:mc_express/core/widgets/my_qr_sheet.dart';
import 'package:mc_express/features/auth/data/app_settings_api.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:mc_express/features/booking/data/service_requests_api.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/features/profile/data/account_api.dart';

class ServicePaymentScreen extends StatefulWidget {
  const ServicePaymentScreen({super.key});

  @override
  State<ServicePaymentScreen> createState() => _ServicePaymentScreenState();
}

class _ServicePaymentScreenState extends State<ServicePaymentScreen> {
  static final _bankPaymentUri = Uri.parse(
    'https://pagos.bancoguayaquil.com/payment/852793',
  );
  final _api = ServiceRequestsApi();
  final _settingsApi = AppSettingsApi();
  final _accountApi = AccountApi();
  final _notesController = TextEditingController();
  late final Future<AppSettings> _settingsFuture;
  String _selectedMethod = 'cash';
  bool _saving = false;

  Future<Map<String, String>?> _paymentAccount() async {
    try {
      final remote = await _accountApi.paymentAccount();
      if (remote['configured'] == true) {
        return {'bank': remote['bank'].toString(), 'account': remote['account'].toString()};
      }
    } catch (_) {
      // Conserva el respaldo local si el servidor está temporalmente fuera de línea.
    }
    final bank = await SessionStore.instance.paymentBank;
    final account = await SessionStore.instance.paymentAccount;
    if (bank == null || account == null) return null;
    return {'bank': bank, 'account': account};
  }

  @override
  void initState() {
    super.initState();
    _settingsFuture = _settingsApi.publicSettings();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft =
        ModalRoute.of(context)?.settings.arguments as ServiceRequestDraft?;
    final amount = draft?.estimatedPrice ?? 0;
    return BrandedScaffold(
      child: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            const Text(
              'MC',
              style: TextStyle(
                color: AppTheme.yellow,
                fontSize: 58,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 54),
            const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'PAGO DEL SERVICIO',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
            ),
            const SizedBox(height: 36),
            _AmountLine(amount: amount),
            const SizedBox(height: 30),
            FutureBuilder<Map<String, String>?>(
              future: _paymentAccount(),
              builder: (context, snapshot) {
                final paymentAccount = snapshot.data;
                if (paymentAccount == null) return const SizedBox.shrink();
                return _PaymentAccountCard(bank: paymentAccount['bank']!, account: paymentAccount['account']!, amount: amount);
              },
            ),
            const SizedBox(height: 18),
            FutureBuilder<AppSettings>(
              future: _settingsFuture,
              builder: (context, snapshot) {
                final settings = snapshot.data;
                return _PaymentMethodPicker(
                  selectedMethod: _selectedMethod,
                  settings: settings,
                  onChanged: (method) {
                    setState(() => _selectedMethod = method);
                    if (method == 'qr') {
                      SessionStore.instance.saveQrPaymentEnabled(true);
                    }
                  },
                );
              },
            ),
            if (_selectedMethod == 'qr') ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF171715),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.yellow.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.qr_code_2_rounded,
                          color: AppTheme.yellow,
                          size: 28,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cobro rápido con código QR',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tu botón "Ver mi código QR" quedará activo también en la pantalla principal del mapa.',
                      style: TextStyle(
                        color: AppTheme.mutedText,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () =>
                          showMyPaymentQrSheet(context, amount: amount),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.yellow,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('VER MI CÓDIGO QR'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 34),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Observaciones sobre el pago',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              height: 130,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF22221F),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.topLeft,
              child: TextField(
                controller: _notesController,
                maxLines: 4,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Ej. pago aprobado, transferencia recibida...',
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 26),
            AppButton(
              label: 'PAGAR CON SALDO',
              outlined: true,
              onPressed: () {
                Navigator.of(
                  context,
                ).pushNamed(AppRoutes.balancePayment, arguments: draft);
              },
            ),
            const SizedBox(height: 18),
            AppButton(
              label: _saving ? 'GUARDANDO...' : _buttonLabel(_selectedMethod),
              onPressed: _saving
                  ? null
                  : () async {
                      if (_selectedMethod.startsWith('card_')) {
                        await _openBankPayment(draft, amount);
                        return;
                      }
                      final navigator = Navigator.of(context);
                      if (draft?.requestId != null) {
                        setState(() => _saving = true);
                        await _api.registerPayment(
                          requestId: draft!.requestId!,
                          amount: amount,
                          method: _selectedMethod,
                        );
                      }
                      if (!mounted) return;
                      navigator.pushNamed(AppRoutes.rating, arguments: draft);
                    },
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'REGRESAR AL TRABAJO',
              outlined: true,
              onPressed: () {
                Navigator.of(
                  context,
                ).pushNamed(AppRoutes.tracking, arguments: draft);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _buttonLabel(String method) {
    return switch (method) {
      'qr' => 'CONFIRMAR PAGO CON QR',
      'card_credit' => 'COBRAR CON CRÉDITO',
      'card_debit' => 'COBRAR CON DÉBITO',
      'transfer' => 'REGISTRAR TRANSFERENCIA',
      'digital_wallet' => 'REGISTRAR BILLETERA',
      _ => 'PAGO RECIBIDO',
    };
  }

  Future<void> _openBankPayment(
    ServiceRequestDraft? draft,
    double amount,
  ) async {
    if (draft?.requestId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Primero crea la solicitud de servicio.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.registerPayment(
        requestId: draft!.requestId!,
        amount: amount,
        method: _selectedMethod,
        status: 'pending',
      );
      final opened = await launchUrl(
        _bankPaymentUri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (!mounted) return;
      if (!opened) {
        throw Exception('No se pudo abrir el pago seguro.');
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pago pendiente de confirmación'),
          content: const Text(
            'Completa el pago en Banco Guayaquil. El servicio se actualizará cuando recibamos la confirmación segura del banco.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.tracking, arguments: draft);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _PaymentAccountCard extends StatelessWidget {
  const _PaymentAccountCard({required this.bank, required this.account, required this.amount});
  final String bank, account;
  final double amount;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFFF4F3EE), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Pagar al conductor \$${amount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.black, fontSize: 24, fontWeight: FontWeight.w900)), const SizedBox(height: 18), Row(children: [const Icon(Icons.account_balance_rounded, color: Colors.black, size: 38), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(account, style: const TextStyle(color: Colors.black, fontSize: 22, fontWeight: FontWeight.w800)), Text(bank, style: const TextStyle(color: Colors.black87, fontSize: 18))]))]), const SizedBox(height: 18), SizedBox(width: double.infinity, child: FilledButton(onPressed: () async { await Clipboard.setData(ClipboardData(text: 'Banco: $bank\nCuenta: $account\nValor: \$${amount.toStringAsFixed(2)}')); if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos de transferencia copiados.'))); }, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB9F20D), foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 18)), child: const Text('COPIAR DATOS DE LA TRANSFERENCIA', style: TextStyle(fontWeight: FontWeight.w900))))]));
}

class _PaymentMethodPicker extends StatelessWidget {
  const _PaymentMethodPicker({
    required this.selectedMethod,
    required this.settings,
    required this.onChanged,
  });

  final String selectedMethod;
  final AppSettings? settings;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final methods = <_PaymentMethod>[
      if (settings?.cashPaymentsEnabled != false)
        const _PaymentMethod('cash', 'Efectivo', Icons.payments_rounded),
      if (settings?.transferPaymentsEnabled != false)
        const _PaymentMethod(
          'transfer',
          'Transferencia',
          Icons.account_balance_rounded,
        ),
      if (settings?.cardPaymentsEnabled != false) ...[
        const _PaymentMethod('card_debit', 'Débito', Icons.credit_card_rounded),
        const _PaymentMethod('card_credit', 'Crédito', Icons.add_card_rounded),
      ],
      const _PaymentMethod(
        'qr',
        'Código QR',
        Icons.qr_code_2_rounded,
      ),
      const _PaymentMethod(
        'digital_wallet',
        'Billetera digital',
        Icons.wallet_rounded,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Método de cobro',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: methods
              .map(
                (method) => ChoiceChip(
                  selected: selectedMethod == method.value,
                  onSelected: (_) => onChanged(method.value),
                  avatar: Icon(
                    method.icon,
                    size: 18,
                    color: selectedMethod == method.value
                        ? AppTheme.black
                        : AppTheme.yellow,
                  ),
                  label: Text(method.label),
                  selectedColor: AppTheme.yellow,
                  backgroundColor: const Color(0xFF171716),
                  labelStyle: TextStyle(
                    color: selectedMethod == method.value
                        ? AppTheme.black
                        : Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                  side: BorderSide(
                    color: selectedMethod == method.value
                        ? AppTheme.yellow
                        : Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              )
              .toList(),
        ),
        if (selectedMethod.startsWith('card_')) ...[
          const SizedBox(height: 12),
          const Text(
            'El cobro con tarjeta queda registrado. Para cobrar automáticamente falta conectar la pasarela bancaria.',
            style: TextStyle(
              color: AppTheme.mutedText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}

class _PaymentMethod {
  const _PaymentMethod(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;
}

class _AmountLine extends StatelessWidget {
  const _AmountLine({required this.amount});

  final double amount;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
          children: [
            const TextSpan(text: 'Monto total: '),
            TextSpan(
              text: '\$${amount.toStringAsFixed(2)}',
              style: const TextStyle(
                color: AppTheme.yellow,
                fontSize: 54,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
