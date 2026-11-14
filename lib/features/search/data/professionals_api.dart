import 'package:mc_express/core/network/api_client.dart';

class CategoryDto {
  const CategoryDto({required this.id, required this.name, this.icon});

  final int id;
  final String name;
  final String? icon;

  factory CategoryDto.fromJson(Map<String, dynamic> json) {
    return CategoryDto(
      id: json['id'] as int,
      name: json['name'].toString(),
      icon: json['icon']?.toString(),
    );
  }
}

class ProfessionalDto {
  const ProfessionalDto({
    required this.id,
    required this.categoryId,
    required this.fullName,
    required this.category,
    required this.rating,
    required this.totalJobs,
    required this.basePrice,
    this.latitude,
    this.longitude,
  });

  final int id;
  final int categoryId;
  final String fullName;
  final String category;
  final String rating;
  final int totalJobs;
  final String basePrice;
  final double? latitude;
  final double? longitude;

  factory ProfessionalDto.fromJson(Map<String, dynamic> json) {
    return ProfessionalDto(
      id: json['id'] as int,
      categoryId: json['category_id'] as int,
      fullName: json['full_name'].toString(),
      category: json['category'].toString(),
      rating: json['rating'].toString(),
      totalJobs: json['total_jobs'] as int,
      basePrice: json['base_price'].toString(),
      latitude: json['latitude'] == null
          ? null
          : double.tryParse(json['latitude'].toString()),
      longitude: json['longitude'] == null
          ? null
          : double.tryParse(json['longitude'].toString()),
    );
  }
}

class ProfessionalsApi {
  ProfessionalsApi({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<List<CategoryDto>> categories() async {
    final data = await _client.get('/services/categories') as List<dynamic>;
    return data
        .map((item) => CategoryDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProfessionalDto>> list({int? categoryId}) async {
    try {
      final data =
          await _client.get(
                '/services/professionals',
                query: {'category_id': categoryId?.toString()},
              )
              as List<dynamic>;
      final professionals = data
        .map((item) => ProfessionalDto.fromJson(item as Map<String, dynamic>))
        .toList();
      return professionals.isEmpty ? demoProfessionals : professionals;
    } catch (_) {
      return demoProfessionals;
    }
  }
}

/// Datos locales para que el mapa siga siendo demostrable mientras el catálogo
/// real está vacío o el backend no está disponible.
const demoProfessionals = <ProfessionalDto>[
  ProfessionalDto(id: 9001, categoryId: 1, fullName: 'Danilo M.', category: 'Electricista', rating: '4.9', totalJobs: 128, basePrice: '18.00', latitude: -1.2447, longitude: -78.6251),
  ProfessionalDto(id: 9002, categoryId: 2, fullName: 'María P.', category: 'Plomera', rating: '4.8', totalJobs: 94, basePrice: '20.00', latitude: -1.2538, longitude: -78.6104),
  ProfessionalDto(id: 9003, categoryId: 3, fullName: 'Carlos R.', category: 'Pintor', rating: '4.7', totalJobs: 76, basePrice: '16.00', latitude: -1.2386, longitude: -78.6172),
];
