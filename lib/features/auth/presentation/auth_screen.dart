import 'package:flutter/material.dart';
import 'package:mc_express/core/network/api_exception.dart';
import 'package:mc_express/core/constants/app_assets.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/security/session_lock_service.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/branded_scaffold.dart';
import 'package:mc_express/features/auth/data/app_settings_api.dart';
import 'package:mc_express/features/auth/data/auth_api.dart';
import 'package:mc_express/features/profile/data/account_api.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _authApi = AuthApi();
  final _accountApi = AccountApi();
  final _settingsApi = AppSettingsApi();

  bool _isRegister = true;
  bool _isLoading = false;
  bool _readArgs = false;
  bool _isRecovery = false;
  bool _showForm = false;
  bool _recoveryCodeSent = false;
  String? _error;
  String _targetRole = 'client';
  int? _categoryId;
  String? _categoryName;
  late final Future<AppSettings> _settingsFuture;

  @override
  void initState() {
    super.initState();
    _settingsFuture = _settingsApi.publicSettings();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readArgs) return;
    _readArgs = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _targetRole = args['role']?.toString() ?? _targetRole;
      _categoryId = int.tryParse(args['category_id']?.toString() ?? '');
      _categoryName = args['category_name']?.toString();
      _isRegister = args['mode']?.toString() != 'login';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      if (_isRecovery) {
        if (!_recoveryCodeSent) {
          await _authApi.requestPasswordRecovery(
            email: _emailController.text.trim(),
          );
          if (!mounted) return;
          setState(() {
            _recoveryCodeSent = true;
            _error = 'Revisa tu correo e ingresa el código de seis dígitos.';
          });
          return;
        }
        await _authApi.resetPassword(
          email: _emailController.text.trim(),
          code: _codeController.text.trim(),
          newPassword: _passwordController.text,
        );
        if (!mounted) return;
        setState(() {
          _isRecovery = false;
          _recoveryCodeSent = false;
          _error = 'Contraseña actualizada. Ahora puedes ingresar.';
        });
        return;
      }
      if (_isRegister) {
        await _authApi.register(
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (_targetRole == 'professional' && _categoryId != null) {
          await _accountApi.registerProfessional(
            categoryId: _categoryId!,
            basePrice: 28,
            bio:
                'Profesional de ${_categoryName ?? 'MC Express'} disponible para solicitudes cercanas.',
          );
        }
      } else {
        await _authApi.login(
          identifier: _phoneController.text.trim(),
          password: _passwordController.text,
        );
      }
      if (!mounted) return;
      await _offerSessionLock();
      if (!mounted) return;
      final currentRole = await SessionStore.instance.userRole;
      if (!mounted) return;
      final openWorkerMode =
          _targetRole == 'professional' &&
          (_isRegister || currentRole == 'professional');
      await SessionStore.instance.setActiveMode(
        openWorkerMode ? 'professional' : 'client',
      );
      if (!mounted) return;
      if (openWorkerMode) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.professionalRadar,
          (route) => false,
        );
        return;
      }
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
    } on ApiException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'No se pudo conectar con el servidor');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _offerSessionLock() async {
    if (await SessionLockService.instance.isEnabled || !mounted) return;
    final enable = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF171716),
        title: const Text(
          'Guardar acceso seguro',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'Puedes mantener tu sesión y protegerla con Face ID, huella, rostro o PIN del teléfono cuando esté disponible.',
          style: TextStyle(
            color: AppTheme.mutedText,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Después'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Activar'),
          ),
        ],
      ),
    );
    if (enable == true) {
      await SessionLockService.instance.enable();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BrandedScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF10100F),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.yellow.withValues(alpha: .55)),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.yellow.withValues(alpha: .12),
                    blurRadius: 22,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Center(child: McWordmark()),
            ),
            const SizedBox(height: 42),
            if (_showForm || _isRecovery) ...[
              Text(
                _isRecovery
                    ? 'Recuperar contraseña'
                    : _isRegister
                    ? 'Crear cuenta'
                    : 'Ingresar',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isRecovery
                    ? 'Te enviaremos un código a tu correo registrado.'
                    : 'Conecta con profesionales reales cerca de tu ubicación.',
                style: const TextStyle(
                  color: AppTheme.mutedText,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  letterSpacing: 0,
                ),
              ),
            ],
            const SizedBox(height: 26),
            if (!_showForm && !_isRecovery)
              _AuthLanding(
                onPhoneOrEmail: () => setState(() => _showForm = true),
              )
            else ...[
            if (!_isRecovery && !_showForm)
              FutureBuilder<AppSettings>(
                future: _settingsFuture,
                builder: (context, snapshot) {
                  final settings = snapshot.data;
                  return _AuthOptions(
                    settings: settings,
                    isRegister: _isRegister,
                    targetRole: _targetRole,
                    categoryName: _categoryName,
                  );
                },
              ),
            const SizedBox(height: 18),
            if (_isRegister && !_isRecovery)
              _AuthField(
                controller: _nameController,
                label: 'Nombre completo',
                icon: Icons.person_rounded,
              ),
            if (_isRegister) const SizedBox(height: 14),
            if (_isRecovery)
              _AuthField(
                controller: _emailController,
                label: 'Correo registrado',
                icon: Icons.mail_rounded,
                keyboardType: TextInputType.emailAddress,
              )
            else
              _AuthField(
                controller: _phoneController,
                label: _isRegister
                    ? 'Número de teléfono'
                    : 'Correo electrónico o teléfono celular',
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
            const SizedBox(height: 14),
            if (_isRegister && !_isRecovery)
              _AuthField(
                controller: _emailController,
                label: 'Correo opcional',
                icon: Icons.mail_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
            if (_isRegister && !_isRecovery) const SizedBox(height: 14),
            if (_isRecovery && _recoveryCodeSent) ...[
              _AuthField(
                controller: _codeController,
                label: 'Código de recuperación',
                icon: Icons.pin_rounded,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 14),
            ],
            if (!_isRecovery || _recoveryCodeSent)
              _AuthField(
                controller: _passwordController,
                label: 'Contraseña',
                icon: Icons.lock_rounded,
                obscureText: true,
              ),
            if (_isRegister && !_isRecovery) ...[
              const SizedBox(height: 10),
              const Text(
                'Usa un número celular activo. Te enviaremos un código para verificarlo antes de completar tu registro.',
                style: TextStyle(color: AppTheme.mutedText, fontSize: 12, height: 1.3),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(
                  color: Color(0xFFFF5A52),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(height: 26),
            AppButton(
              label: _isLoading
                  ? 'CONECTANDO...'
                  : _isRecovery
                  ? (_recoveryCodeSent ? 'CAMBIAR CONTRASEÑA' : 'ENVIAR CÓDIGO')
                  : _isRegister
                  ? 'REGISTRARME'
                  : 'INGRESAR',
              onPressed: _isLoading ? null : _submit,
            ),
            const SizedBox(height: 14),
            if (!_isRecovery && !_isRegister)
              TextButton(
                onPressed: () => setState(() {
                  _isRecovery = true;
                  _error = null;
                }),
                child: const Text('¿OLVIDASTE TU CONTRASEÑA?'),
              ),
            AppButton(
              label: _isRecovery
                  ? 'VOLVER A INGRESAR'
                  : _isRegister
                  ? 'YA TENGO CUENTA'
                  : 'CREAR CUENTA',
              outlined: true,
              onPressed: () {
                setState(() {
                  if (_isRecovery) {
                    _isRecovery = false;
                    _recoveryCodeSent = false;
                  } else {
                    _isRegister = !_isRegister;
                  }
                  if (_isRegister && _targetRole == 'client') {
                    _targetRole = 'client';
                  }
                  _error = null;
                });
              },
            ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AuthLanding extends StatelessWidget {
  const _AuthLanding({required this.onPhoneOrEmail});

  final VoidCallback onPhoneOrEmail;

  Future<void> _showLegal(BuildContext context, String title, String body) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: AppTheme.yellow.withValues(alpha: .55)),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
        content: SingleChildScrollView(
          child: Text(body, style: const TextStyle(color: AppTheme.mutedText, height: 1.4)),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('ACEPTAR'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 292,
          child: Image.asset(AppAssets.authHero, fit: BoxFit.cover, alignment: Alignment.topCenter),
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Elige con confianza.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic),
      ),
      const Text(
        'Trabaja con seguridad.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.yellow, fontSize: 27, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic),
      ),
      const SizedBox(height: 12),
      const Text(
        'Establece tus condiciones, conecta con personas verificadas y consigue el servicio que necesitas.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white, fontSize: 14, height: 1.35, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 22),
      const _SocialButton(icon: Icons.facebook_rounded, label: 'Facebook'),
      const _SocialButton(icon: Icons.music_note_rounded, label: 'TikTok'),
      const _SocialButton(icon: Icons.g_mobiledata_rounded, label: 'Google'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: Divider(color: AppTheme.yellow.withValues(alpha: .8))),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Ó', style: TextStyle(color: AppTheme.yellow, fontWeight: FontWeight.w900, fontSize: 18))),
        Expanded(child: Divider(color: AppTheme.yellow.withValues(alpha: .8))),
      ]),
      const SizedBox(height: 12),
      AppButton(label: 'CONTINUAR CON TELÉFONO O CORREO', onPressed: onPhoneOrEmail),
      const SizedBox(height: 16),
      Text.rich(
        TextSpan(
          text: 'Al unirte a nuestra aplicación, aceptas nuestros ',
          children: [
            WidgetSpan(child: GestureDetector(onTap: () => _showLegal(context, 'Términos de uso', 'Estos términos regulan el uso de MC Trabajo Express, la publicación de solicitudes, la comunicación entre usuarios y las responsabilidades de cada cuenta.'), child: const Text('Términos de uso', style: TextStyle(color: AppTheme.yellow, decoration: TextDecoration.underline, fontWeight: FontWeight.w800)))),
            const TextSpan(text: ' y '),
            WidgetSpan(child: GestureDetector(onTap: () => _showLegal(context, 'Política de privacidad', 'MC Trabajo Express utiliza los datos necesarios para crear la cuenta, coordinar servicios, gestionar pagos y proteger la seguridad de la plataforma.'), child: const Text('Política de privacidad', style: TextStyle(color: AppTheme.yellow, decoration: TextDecoration.underline, fontWeight: FontWeight.w800)))),
          ],
        ),
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppTheme.mutedText, fontSize: 12, height: 1.35),
      ),
    ],
  );
}

class _AuthOptions extends StatelessWidget {
  const _AuthOptions({
    required this.settings,
    required this.isRegister,
    required this.targetRole,
    this.categoryName,
  });

  final AppSettings? settings;
  final bool isRegister;
  final String targetRole;
  final String? categoryName;

  @override
  Widget build(BuildContext context) {
    // Se muestran desde ahora para mantener la experiencia visual definida.
    // Cada proveedor informa que está en configuración hasta activar OAuth.
    final activeButtons = <Widget>[
      const _SocialButton(icon: Icons.facebook_rounded, label: 'Facebook'),
      const _SocialButton(icon: Icons.music_note_rounded, label: 'TikTok'),
      const _SocialButton(icon: Icons.g_mobiledata_rounded, label: 'Google'),
    ];

    if (!isRegister) {
      if (activeButtons.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...activeButtons,
          const SizedBox(height: 8),
          const Text(
            'También puedes ingresar con teléfono o correo.',
            style: TextStyle(
              color: AppTheme.mutedText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _IntentBadge(
          icon: targetRole == 'professional'
              ? Icons.engineering_rounded
              : Icons.person_rounded,
          text: targetRole == 'professional'
              ? 'Registro como profesional${categoryName == null ? '' : ' · $categoryName'}'
              : 'Registro como cliente',
        ),
        if (isRegister && settings?.phoneVerificationEnabled == true) ...[
          const SizedBox(height: 10),
          const _IntentBadge(
            icon: Icons.verified_user_rounded,
            text: 'Verificación telefónica activa',
          ),
        ],
        if (activeButtons.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...activeButtons,
          const SizedBox(height: 8),
          const Text(
            'Las redes están activadas en el panel. Falta conectar OAuth para producción.',
            style: TextStyle(
              color: AppTheme.mutedText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

class _IntentBadge extends StatelessWidget {
  const _IntentBadge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF181816),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.yellow.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.yellow),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final background = switch (label) {
      'Facebook' => const Color(0xFF1877F2),
      'Google' => Colors.white,
      'TikTok' => Colors.black,
      _ => const Color(0xFF10100F),
    };
    final foreground = label == 'Google' ? Colors.black : Colors.white;
    return Container(
      height: 50,
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
      color: background,
        borderRadius: BorderRadius.circular(8),
      border: Border.all(color: label == 'Google' ? Colors.white : Colors.transparent),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppTheme.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: AppTheme.yellow.withValues(alpha: .65)),
            ),
            title: const Text(
              'Servicio en configuración',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
            ),
            content: Text(
              'El acceso con $label estará disponible cuando terminemos de conectar su API de autenticación.',
              style: const TextStyle(color: AppTheme.mutedText, height: 1.35),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ENTENDIDO'),
              ),
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: label == 'Google' ? const Color(0xFF4285F4) : foreground),
            const SizedBox(width: 10),
            Text('Continuar con $label', style: TextStyle(color: foreground, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
}

class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  late bool _hidden;

  @override
  void initState() {
    super.initState();
    _hidden = widget.obscureText;
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      keyboardType: widget.keyboardType,
      obscureText: _hidden,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(color: AppTheme.mutedText),
        prefixIcon: Icon(widget.icon, color: AppTheme.yellow),
        suffixIcon: widget.obscureText
            ? IconButton(
                onPressed: () => setState(() => _hidden = !_hidden),
                icon: Icon(
                  _hidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: AppTheme.yellow,
                ),
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF181816),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppTheme.yellow, width: 2),
        ),
      ),
    );
  }
}
