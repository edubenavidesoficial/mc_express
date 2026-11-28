import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:mc_express/core/routes/app_routes.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/core/theme/app_theme.dart';
import 'package:mc_express/core/widgets/my_qr_sheet.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:mc_express/features/search/data/professionals_api.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _ambato = gmaps.LatLng(-1.2491, -78.6168);
  final _searchController = TextEditingController();
  final _professionalsApi = ProfessionalsApi();
  gmaps.GoogleMapController? _mapController;
  late Future<List<CategoryDto>> _categories;
  late Future<List<ProfessionalDto>> _professionals;
  gmaps.LatLng _clientLocation = _ambato;
  String _serviceLocation = 'Detectando ubicación…';
  bool _isLocating = true;
  bool _qrPaymentEnabled = false;
  bool _isProfessional = false;

  @override
  void initState() {
    super.initState();
    _categories = _professionalsApi.categories();
    _professionals = _professionalsApi.list();
    _loadPreferences();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCurrentLocation());
  }

  Future<void> _loadPreferences() async {
    final qrEnabled = await SessionStore.instance.qrPaymentEnabled;
    final role = await SessionStore.instance.userRole;
    if (!mounted) return;
    setState(() {
      _qrPaymentEnabled = qrEnabled;
      _isProfessional = role == 'professional';
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search([String? value]) {
    final query = (value ?? _searchController.text).trim();
    Navigator.of(context).pushNamed(
      AppRoutes.professionals,
      arguments: query.isEmpty ? null : query,
    );
  }

  void _selectCategory(CategoryDto category) {
    if (category.id == 0) {
      _search(category.name);
      return;
    }
    final draft = ServiceRequestDraft(
      categoryId: category.id,
      categoryName: category.name,
    );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF181816),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white38,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              category.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Elige cómo quieres solicitar este servicio.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.mutedText, fontSize: 14),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(
                  context,
                ).pushNamed(AppRoutes.bookingSummary, arguments: draft);
              },
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('CREAR SOLICITUD'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.yellow,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(50),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(
                  context,
                ).pushNamed(AppRoutes.professionals, arguments: draft);
              },
              icon: const Icon(Icons.people_alt_rounded),
              label: const Text('VER PROFESIONALES CERCA DE MÍ'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.yellow,
                side: const BorderSide(color: AppTheme.yellow),
                minimumSize: const Size.fromHeight(50),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('El servicio de ubicación está desactivado.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('No autorizaste el acceso a la ubicación.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final location = gmaps.LatLng(position.latitude, position.longitude);
      var label = 'Tu ubicación actual';
      try {
        final placemarks = await geocoding.Geocoding(
          locale: const Locale('es', 'EC'),
        ).placemarkFromCoordinates(position.latitude, position.longitude);
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          label =
              _firstNonEmpty([
                place.locality,
                place.subAdministrativeArea,
                place.administrativeArea,
              ]) ??
              label;
        }
      } catch (_) {
        // GPS data remains useful even if the device cannot resolve the city.
      }

      if (!mounted) return;
      setState(() {
        _clientLocation = location;
        _serviceLocation = label;
        _isLocating = false;
      });
      _mapController?.animateCamera(
        gmaps.CameraUpdate.newLatLngZoom(location, 14.8),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _serviceLocation = 'Ubicación no disponible';
        _isLocating = false;
      });
    }
  }

  String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppTheme.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: _DarkCityMap(
              center: _ambato,
              clientLocation: _clientLocation,
              professionals: _professionals,
              onMapCreated: (controller) {
                _mapController = controller;
                if (!_isLocating) {
                  controller.animateCamera(
                    gmaps.CameraUpdate.newLatLngZoom(_clientLocation, 14.8),
                  );
                }
              },
            ),
          ),
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Positioned(
                  top: 18,
                  left: 18,
                  child: _RoundMapButton(
                    icon: Icons.menu_rounded,
                    onTap: () async {
                      await Navigator.of(context).pushNamed(AppRoutes.account);
                      _loadPreferences();
                    },
                  ),
                ),
                if (_isProfessional)
                  Positioned(
                    top: 18,
                    right: 18,
                    child: Material(
                      color: AppTheme.yellow,
                      borderRadius: BorderRadius.circular(99),
                      elevation: 8,
                      child: InkWell(
                        onTap: () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.professionalDashboard),
                        borderRadius: BorderRadius.circular(99),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.work_rounded,
                                color: Colors.black,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Modo profesional',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 115,
                  left: 0,
                  right: 0,
                  child: _ServiceLocation(
                    locationName: _serviceLocation,
                    isLocating: _isLocating,
                  ),
                ),
                Positioned(
                  right: 18,
                  bottom: 390 + bottomInset,
                  child: _RoundMapButton(
                    icon: Icons.navigation_rounded,
                    onTap: _loadCurrentLocation,
                  ),
                ),
                Positioned(
                  right: 18,
                  bottom: 322 + bottomInset,
                  child: _qrPaymentEnabled
                      ? Material(
                          color: AppTheme.yellow,
                          borderRadius: BorderRadius.circular(99),
                          elevation: 10,
                          shadowColor: AppTheme.yellow.withValues(alpha: 0.55),
                          child: InkWell(
                            onTap: () => showMyPaymentQrSheet(
                              context,
                              onPreferenceChanged: _loadPreferences,
                            ),
                            borderRadius: BorderRadius.circular(99),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    color: Colors.black,
                                    size: 22,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Ver mi código QR',
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : _RoundMapButton(
                          icon: Icons.qr_code_2_rounded,
                          onTap: () => showMyPaymentQrSheet(
                            context,
                            onPreferenceChanged: _loadPreferences,
                          ),
                        ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _DiscoverSheet(
              controller: _searchController,
              categories: _categories,
              onSearch: _search,
              onSelectCategory: _selectCategory,
            ),
          ),
          Positioned(
            left: 18,
            // Mantener el asistente sobre el mapa para no cubrir las categorías.
            bottom: 390 + bottomInset,
            child: _AiAssistantButton(onTap: () => _showAssistant(context)),
          ),
        ],
      ),
    );
  }

  void _showAssistant(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171715),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(22, 18, 22, 24 + MediaQuery.paddingOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(backgroundColor: AppTheme.yellow, child: Icon(Icons.auto_awesome_rounded, color: Colors.black)),
            const SizedBox(width: 12),
            const Expanded(child: Text('Asistente MC Express', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900))),
          ]),
          const SizedBox(height: 14),
          const Text('¡Hola! Puedo ayudarte a encontrar profesionales, crear una solicitud y revisar tus servicios más rápido.', style: TextStyle(color: AppTheme.mutedText, fontSize: 15, height: 1.35)),
          const SizedBox(height: 18),
          _AssistantAction(icon: Icons.search_rounded, label: 'Buscar un profesional', onTap: () { Navigator.pop(context); Navigator.pushNamed(context, AppRoutes.professionals); }),
          _AssistantAction(icon: Icons.campaign_rounded, label: 'Mandar una solicitud', onTap: () { Navigator.pop(context); Navigator.pushNamed(context, AppRoutes.quoteRequest); }),
          _AssistantAction(icon: Icons.help_outline_rounded, label: '¿Qué opciones tengo?', onTap: () => showDialog(context: context, builder: (_) => const AlertDialog(title: Text('Puedo ayudarte'), content: Text('Busca por oficio, revisa perfiles, solicita cotizaciones, conversa con tu profesional y consulta el estado de tus servicios.')))),
        ]),
      ),
    );
  }
}

class _AiAssistantButton extends StatelessWidget {
  const _AiAssistantButton({required this.onTap});
  final VoidCallback onTap;
  @override Widget build(BuildContext context) => FloatingActionButton(
    heroTag: 'mc-ai', onPressed: onTap, backgroundColor: AppTheme.yellow, foregroundColor: Colors.black,
    child: const Icon(Icons.auto_awesome_rounded),
  );
}

class _AssistantAction extends StatelessWidget {
  const _AssistantAction({required this.icon, required this.label, required this.onTap});
  final IconData icon; final String label; final VoidCallback onTap;
  @override Widget build(BuildContext context) => ListTile(onTap: onTap, contentPadding: EdgeInsets.zero, leading: Icon(icon, color: AppTheme.yellow), title: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)), trailing: const Icon(Icons.chevron_right, color: Colors.white54));
}

class _DarkCityMap extends StatelessWidget {
  const _DarkCityMap({
    required this.center,
    required this.clientLocation,
    required this.professionals,
    required this.onMapCreated,
  });
  final gmaps.LatLng center;
  final gmaps.LatLng clientLocation;
  final Future<List<ProfessionalDto>> professionals;
  final ValueChanged<gmaps.GoogleMapController> onMapCreated;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProfessionalDto>>(
      future: professionals,
      builder: (context, snapshot) {
        final available = snapshot.data ?? const <ProfessionalDto>[];
        return gmaps.GoogleMap(
          initialCameraPosition: gmaps.CameraPosition(
            target: center,
            zoom: 14.3,
          ),
          onMapCreated: onMapCreated,
          myLocationButtonEnabled: false,
          compassEnabled: false,
          zoomControlsEnabled: false,
          style: _darkMapStyle,
          markers: {
            gmaps.Marker(
              markerId: const gmaps.MarkerId('client'),
              position: clientLocation,
              icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                gmaps.BitmapDescriptor.hueAzure,
              ),
            ),
            ...available
                .where(
                  (item) => item.latitude != null && item.longitude != null,
                )
                .map(
                  (item) => gmaps.Marker(
                    markerId: gmaps.MarkerId('professional-${item.id}'),
                    position: gmaps.LatLng(item.latitude!, item.longitude!),
                    icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                      gmaps.BitmapDescriptor.hueYellow,
                    ),
                    infoWindow: gmaps.InfoWindow(title: item.category),
                  ),
                ),
          },
        );
      },
    );
  }
}

const _darkMapStyle = '''[
  {"elementType":"geometry","stylers":[{"color":"#161616"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#bdbdbd"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#161616"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#303030"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#050505"}]},
  {"featureType":"poi","stylers":[{"visibility":"off"}]}
]''';

class _RoundMapButton extends StatelessWidget {
  const _RoundMapButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF202020),
    shape: const CircleBorder(),
    elevation: 10,
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 58,
        height: 58,
        child: Icon(icon, color: Colors.white, size: 31),
      ),
    ),
  );
}

class _ServiceLocation extends StatelessWidget {
  const _ServiceLocation({
    required this.locationName,
    required this.isLocating,
  });

  final String locationName;
  final bool isLocating;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.fromLTRB(15, 11, 10, 11),
      decoration: BoxDecoration(
        color: const Color(0xFF1D1D1D),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Punto de servicio',
                style: TextStyle(color: Color(0xFFBDBDBD), fontSize: 14),
              ),
              Text(
                locationName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          SizedBox(width: 22),
          isLocating
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: AppTheme.yellow,
                    strokeWidth: 2.5,
                  ),
                )
              : const Icon(
                  Icons.my_location_rounded,
                  color: Colors.white,
                  size: 24,
                ),
        ],
      ),
    ),
  );
}

class _DiscoverSheet extends StatelessWidget {
  const _DiscoverSheet({
    required this.controller,
    required this.categories,
    required this.onSearch,
    required this.onSelectCategory,
  });
  final TextEditingController controller;
  final Future<List<CategoryDto>> categories;
  final ValueChanged<String> onSearch;
  final ValueChanged<CategoryDto> onSelectCategory;
  @override
  Widget build(BuildContext context) => Container(
    height: 365 + MediaQuery.paddingOf(context).bottom,
    padding: EdgeInsets.fromLTRB(
      18,
      9,
      18,
      14 + MediaQuery.paddingOf(context).bottom,
    ),
    decoration: const BoxDecoration(
      color: Color(0xFF111111),
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    child: Column(
      children: [
        Container(
          width: 42,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFF858585),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 13),
        SizedBox(
          height: 104,
          child: _CategoryCarousel(
            categories: categories,
            onSelect: onSelectCategory,
          ),
        ),
        const SizedBox(height: 15),
        TextField(
          controller: controller,
          onSubmitted: onSearch,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF242424),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: Colors.white,
              size: 32,
            ),
            suffixIcon: IconButton(
              icon: const Icon(
                Icons.arrow_forward_rounded,
                color: AppTheme.yellow,
              ),
              onPressed: () => onSearch(controller.text),
            ),
            hintText: '¿Qué servicio necesitas?',
            hintStyle: const TextStyle(
              color: Color(0xFFD6D6D6),
              fontSize: 19,
              fontWeight: FontWeight.w600,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _RecentSearches(),
      ],
    ),
  );
}

class _CategoryCarousel extends StatelessWidget {
  const _CategoryCarousel({required this.categories, required this.onSelect});
  final Future<List<CategoryDto>> categories;
  final ValueChanged<CategoryDto> onSelect;
  static const _fallback = [
    CategoryDto(id: 0, name: 'Albañil'),
    CategoryDto(id: 0, name: 'Electricista'),
    CategoryDto(id: 0, name: 'Plomero'),
    CategoryDto(id: 0, name: 'Pintor'),
  ];
  @override
  Widget build(BuildContext context) => FutureBuilder<List<CategoryDto>>(
    future: categories,
    builder: (context, snapshot) {
      final items = snapshot.data?.isNotEmpty == true
          ? snapshot.data!
          : _fallback;
      return ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) => _CategoryTile(
          category: items[index],
          onTap: () => onSelect(items[index]),
        ),
      );
    },
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});
  final CategoryDto category;
  final VoidCallback onTap;
  IconData get _icon {
    final name = category.name.toLowerCase();
    if (name.contains('elect')) return Icons.electric_bolt_rounded;
    if (name.contains('plom')) return Icons.plumbing_rounded;
    if (name.contains('pint')) return Icons.format_paint_rounded;
    return Icons.engineering_rounded;
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      width: 106,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF252525),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(child: Icon(_icon, size: 49, color: AppTheme.yellow)),
          ),
          Text(
            category.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const Text(
            '●  Cerca',
            style: TextStyle(color: Color(0xFFBDBDBD), fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches();
  @override
  Widget build(BuildContext context) => const Column(
    children: [
      _RecentRow(title: 'Servicio cerca de tu ubicación', subtitle: 'Ambato'),
      SizedBox(height: 15),
      _RecentRow(
        title: 'Cotiza un servicio personalizado',
        subtitle: 'Describe lo que necesitas',
      ),
    ],
  );
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.history_rounded, color: Color(0xFFBDBDBD), size: 30),
      const SizedBox(width: 17),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFFBDBDBD), fontSize: 15),
            ),
          ],
        ),
      ),
    ],
  );
}
