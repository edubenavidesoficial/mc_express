import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/branded_scaffold.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:mc_express/features/search/data/professionals_api.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class QuoteRequestScreen extends StatefulWidget {
  const QuoteRequestScreen({super.key});

  @override
  State<QuoteRequestScreen> createState() => _QuoteRequestScreenState();
}

class _QuoteRequestScreenState extends State<QuoteRequestScreen> {
  final _serviceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _speech = stt.SpeechToText();
  final _picker = ImagePicker();
  final _professionalsApi = ProfessionalsApi();

  List<CategoryDto> _categories = const [];
  ServiceRequestDraft? _incomingDraft;
  int? _resolvedCategoryId;
  String? _aiDetectedCategory;
  bool _argsRead = false;
  XFile? _photo;
  XFile? _video;
  String? _listeningTarget; // 'service' | 'description'

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await _professionalsApi.categories();
      if (!mounted) return;
      setState(() => _categories = list);
      if (_resolvedCategoryId == null && _serviceController.text.isNotEmpty) {
        _matchCategoryFromText(_serviceController.text, updateField: false);
      }
    } catch (_) {}
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsRead) return;
    _argsRead = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is ServiceRequestDraft) {
      _incomingDraft = args;
      if (args.categoryId > 0) {
        _resolvedCategoryId = args.categoryId;
      }
      if (args.categoryName.trim().isNotEmpty) {
        _serviceController.text = args.categoryName.trim();
      }
      if (args.description != null && args.description!.trim().isNotEmpty) {
        _descriptionController.text = args.description!.trim();
      }
    }
  }

  Future<void> _toggleVoice(String target) async {
    if (_listeningTarget != null) {
      await _speech.stop();
      if (mounted) setState(() => _listeningTarget = null);
      return;
    }
    final ready = await _speech.initialize();
    if (!ready) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Activa el permiso de micrófono para dictar tu solicitud.',
            ),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _listeningTarget = target);
    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(localeId: 'es_EC'),
      onResult: (result) {
        final spoken = result.recognizedWords.trim();
        if (spoken.isEmpty || !mounted) return;
        if (target == 'service') {
          _descriptionController.text = spoken;
          _descriptionController.selection = TextSelection.collapsed(
            offset: _descriptionController.text.length,
          );
          final matched = _matchCategoryFromText(spoken, updateField: true);
          if (matched == null) {
            _serviceController.text = spoken;
            _serviceController.selection = TextSelection.collapsed(
              offset: _serviceController.text.length,
            );
          }
        } else {
          _descriptionController.text = spoken;
          _descriptionController.selection = TextSelection.collapsed(
            offset: _descriptionController.text.length,
          );
          if (_serviceController.text.trim().isEmpty) {
            _matchCategoryFromText(spoken, updateField: true);
          }
        }
        setState(() {});
      },
    );
  }

  CategoryDto? _matchCategoryFromText(
    String rawText, {
    required bool updateField,
  }) {
    final text = _normalize(rawText);
    if (text.isEmpty || _categories.isEmpty) return null;

    // 1. Direct name match against loaded backend categories
    for (final cat in _categories) {
      final normCat = _normalize(cat.name);
      if (normCat.isEmpty) continue;
      final root = normCat.length > 5 ? normCat.substring(0, 5) : normCat;
      if (text.contains(normCat) || text.contains(root)) {
        _resolvedCategoryId = cat.id;
        _aiDetectedCategory = cat.name;
        if (updateField) {
          _serviceController.text = cat.name;
        }
        return cat;
      }
    }

    // 2. Semantic keyword inference (AI-style intent mapping)
    const intentKeywords = <String, List<String>>{
      'plom': [
        'agua',
        'fuga',
        'tubo',
        'tuberia',
        'llave',
        'lavabo',
        'inodoro',
        'bano',
        'desague',
        'caneria',
        'goteo',
        'grifo',
      ],
      'electr': [
        'luz',
        'corto',
        'cortocircuito',
        'toma',
        'tomacorriente',
        'enchufe',
        'cable',
        'breaker',
        'lampara',
        'foco',
        'interruptor',
        'ducha electrica',
      ],
      'pint': ['pared', 'pintura', 'brocha', 'rodillo', 'fachada', 'cuarto'],
      'alban': [
        'cemento',
        'ladrillo',
        'bloque',
        'piso',
        'ceramica',
        'techo',
        'pared',
        'muro',
        'obra',
      ],
      'jardin': [
        'cesped',
        'pasto',
        'planta',
        'arbol',
        'podar',
        'patio',
        'hierba',
      ],
      'limp': [
        'limpiar',
        'aseo',
        'barrer',
        'trapear',
        'departamento',
        'oficina',
        'vidrios',
        'muebles',
      ],
      'mecan': [
        'carro',
        'auto',
        'moto',
        'llanta',
        'bateria',
        'motor',
        'freno',
        'aceite',
      ],
      'mariach': ['serenata', 'musica', 'cancion', 'fiesta', 'cumpleanos'],
      'barb': ['cabello', 'pelo', 'barba', 'corte', 'afeitar'],
      'manic': ['unas', 'manicura', 'pedicura', 'esmalte'],
      'cerraj': ['llave', 'chapa', 'puerta', 'cerradura', 'candado'],
      'carpint': ['madera', 'puerta', 'mueble', 'closet', 'repisa', 'mesa'],
    };

    for (final entry in intentKeywords.entries) {
      final matchedKeyword = entry.value.any((kw) => text.contains(kw));
      if (!matchedKeyword) continue;
      for (final cat in _categories) {
        if (_normalize(cat.name).contains(entry.key)) {
          _resolvedCategoryId = cat.id;
          _aiDetectedCategory = cat.name;
          if (updateField) {
            _serviceController.text = cat.name;
          }
          return cat;
        }
      }
    }
    return null;
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .trim();
  }

  Future<void> _pickPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 78,
      maxWidth: 1600,
    );
    if (picked != null && mounted) {
      setState(() => _photo = picked);
    }
  }

  Future<void> _recordVideo() async {
    final picked = await _picker.pickVideo(
      source: ImageSource.camera,
      maxDuration: const Duration(seconds: 20),
    );
    if (picked == null || !mounted) return;
    final sizeBytes = await picked.length();
    if (!mounted) return;
    if (sizeBytes > 15 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El video supera 15 MB. Graba un clip corto de hasta 20 segundos.',
          ),
        ),
      );
      return;
    }
    setState(() => _video = picked);
  }

  double _estimatedPrice() {
    final len = _descriptionController.text.trim().length;
    if (len > 120) return 45;
    if (len > 45) return 30;
    return 20;
  }

  void _continueToCreate() {
    final serviceText = _serviceController.text.trim();
    final descText = _descriptionController.text.trim();
    if (_resolvedCategoryId == null || _resolvedCategoryId == 0) {
      _matchCategoryFromText('$serviceText $descText', updateField: false);
    }
    final fallbackCategory = _categories.isNotEmpty
        ? _categories.first
        : const CategoryDto(id: 1, name: 'Servicio general', icon: 'build');
    final categoryId = (_resolvedCategoryId != null && _resolvedCategoryId! > 0)
        ? _resolvedCategoryId!
        : fallbackCategory.id;
    final categoryName = serviceText.isNotEmpty
        ? serviceText
        : (_aiDetectedCategory ?? fallbackCategory.name);
    final finalDescription = descText.isNotEmpty
        ? descText
        : 'Solicitud de $categoryName creada desde la app.';

    final draft = ServiceRequestDraft(
      categoryId: categoryId,
      categoryName: categoryName,
      description: finalDescription,
      estimatedPrice: _estimatedPrice(),
      photoPath: _photo?.path,
      videoPath: _video?.path,
    );
    Navigator.of(context).pushNamed(AppRoutes.bookingSummary, arguments: draft);
  }

  @override
  void dispose() {
    _speech.stop();
    _serviceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCategoryFlow =
        _incomingDraft != null && _incomingDraft!.categoryId > 0;
    return BrandedScaffold(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const Center(child: McWordmark(compact: true)),
            const SizedBox(height: 26),
            Text(
              isCategoryFlow ? 'Crear solicitud' : 'Solicitar cotización',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                height: 1,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Habla o describe el trabajo, adjunta foto o video y recibe propuestas al instante.',
              style: TextStyle(
                color: AppTheme.mutedText,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.35,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 20),

            // Tipo de servicio WITH AI Microphone button
            _QuoteField(
              icon: Icons.build_rounded,
              label: 'Tipo de servicio (o dicta con IA)',
              controller: _serviceController,
              listening: _listeningTarget == 'service',
              onMicTap: () => _toggleVoice('service'),
              onChanged: (val) {
                _matchCategoryFromText(val, updateField: false);
                setState(() {});
              },
            ),
            if (_aiDetectedCategory != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.yellow.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.yellow.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.yellow,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'IA detectó: $_aiDetectedCategory',
                        style: const TextStyle(
                          color: AppTheme.yellow,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Description Field
            _LargeQuoteField(
              controller: _descriptionController,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),

            // Action Buttons: HABLAR | TOMAR FOTO | GRABAR VIDEO
            Row(
              children: [
                Expanded(
                  child: _MediaActionButton(
                    icon: _listeningTarget == 'description'
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    label: _listeningTarget == 'description'
                        ? 'DETENER'
                        : 'HABLAR',
                    active: _listeningTarget == 'description',
                    onTap: () => _toggleVoice('description'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MediaActionButton(
                    icon: Icons.camera_alt_rounded,
                    label: _photo == null ? 'FOTO' : 'CAMBIAR',
                    active: _photo != null,
                    onTap: _pickPhoto,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MediaActionButton(
                    icon: Icons.videocam_rounded,
                    label: _video == null ? 'VIDEO' : 'LISTO',
                    active: _video != null,
                    onTap: _recordVideo,
                  ),
                ),
              ],
            ),

            // Live Photo Preview
            if (_photo != null) ...[
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF171716),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.yellow.withValues(alpha: 0.65),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Image.file(
                      File(_photo!.path),
                      width: double.infinity,
                      height: 190,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'Foto del trabajo · 24h en S3',
                          style: TextStyle(
                            color: AppTheme.yellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton.filled(
                        onPressed: () => setState(() => _photo = null),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.72),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Video Attachment Preview
            if (_video != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF171716),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.yellow.withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppTheme.yellow.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.play_circle_fill_rounded,
                        color: AppTheme.yellow,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Video adjunto listo',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Los trabajadores podrán verlo · Se elimina de S3 en 24h.',
                            style: const TextStyle(
                              color: AppTheme.mutedText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _video = null),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),
            _EstimateCard(description: _descriptionController.text),
            const SizedBox(height: 16),
            AppButton(
              label: isCategoryFlow ? 'CREAR SOLICITUD' : 'BUSCAR PROFESIONAL',
              onPressed: _continueToCreate,
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaActionButton extends StatelessWidget {
  const _MediaActionButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: active
            ? AppTheme.yellow.withValues(alpha: 0.16)
            : Colors.transparent,
        foregroundColor: AppTheme.yellow,
        side: BorderSide(
          color: active ? AppTheme.yellow : AppTheme.yellow.withValues(alpha: 0.7),
          width: active ? 1.8 : 1.2,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: Icon(icon, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}

class _QuoteField extends StatelessWidget {
  const _QuoteField({
    required this.icon,
    required this.label,
    required this.controller,
    required this.listening,
    required this.onMicTap,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final TextEditingController controller;
  final bool listening;
  final VoidCallback onMicTap;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF181816),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: listening
              ? AppTheme.yellow
              : Colors.white.withValues(alpha: 0.1),
          width: listening ? 1.8 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.yellow, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.mutedText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 3),
                TextField(
                  controller: controller,
                  onChanged: onChanged,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Ej. Reparación, instalación, mantenimiento',
                    hintStyle: TextStyle(color: AppTheme.mutedText),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            onPressed: onMicTap,
            tooltip: 'Dictar servicio con IA',
            style: IconButton.styleFrom(
              backgroundColor: listening
                  ? const Color(0xFFFF453A)
                  : AppTheme.yellow,
              foregroundColor: listening ? Colors.white : Colors.black,
            ),
            icon: Icon(
              listening ? Icons.stop_rounded : Icons.mic_rounded,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class _LargeQuoteField extends StatelessWidget {
  const _LargeQuoteField({
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 138,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF20201D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        maxLines: 5,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          height: 1.35,
          letterSpacing: 0,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          hintText: 'Describe el trabajo que necesitas',
          hintStyle: TextStyle(color: AppTheme.mutedText),
        ),
      ),
    );
  }
}

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.description});
  final String description;
  @override
  Widget build(BuildContext context) {
    final complexity = description.length > 120
        ? 'alta'
        : description.length > 45
        ? 'media'
        : 'básica';
    final estimate = complexity == 'alta'
        ? 45
        : complexity == 'media'
        ? 30
        : 20;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF171716),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.yellow.withValues(alpha: .3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_graph_rounded, color: AppTheme.yellow),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Estimación inicial MC: \$$estimate – \$${estimate + 18} según distancia, tiempo y dificultad.',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
