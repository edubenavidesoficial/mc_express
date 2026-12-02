import 'dart:convert';
import 'dart:io';

import 'package:mc_express/core/network/api_client.dart';
import 'package:mc_express/core/storage/session_store.dart';
import 'package:mc_express/features/booking/data/service_request_draft.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';

class ServiceRequestsApi {
  ServiceRequestsApi({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<int> createRequest(ServiceRequestDraft draft) async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) {
      throw Exception('Inicia sesion para solicitar un servicio');
    }
    final location = await _resolveLocation(draft);
    String? photoData;
    if (draft.photoPath != null && draft.photoPath!.isNotEmpty) {
      final file = File(draft.photoPath!);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.length <= 5 * 1024 * 1024) {
          photoData = base64Encode(bytes);
        }
      }
    }
    String? videoData;
    if (draft.videoPath != null && draft.videoPath!.isNotEmpty) {
      final file = File(draft.videoPath!);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.length <= 15 * 1024 * 1024) {
          videoData = base64Encode(bytes);
        }
      }
    }
    final data =
        await _client.post('/services/requests', {
              'client_id': userId,
              'category_id': draft.categoryId,
              'professional_id': draft.professionalId,
              'description':
                  draft.description ??
                  'Solicitud de ${draft.categoryName} creada desde la app.',
              'address': location.address,
              'latitude': location.latitude,
              'longitude': location.longitude,
              'estimated_price': draft.estimatedPrice,
              'photo_data': ?photoData,
              'video_data': ?videoData,
            })
            as Map<String, dynamic>;
    return data['id'] as int;
  }

  Future<_RequestLocation> _resolveLocation(ServiceRequestDraft draft) async {
    if (draft.latitude != null && draft.longitude != null) {
      return _RequestLocation(
        latitude: draft.latitude!,
        longitude: draft.longitude!,
        address: draft.address ?? 'Ubicación indicada por el cliente',
      );
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Activa la ubicación para enviar la solicitud.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Autoriza la ubicación para enviar la solicitud.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    var address = 'Ubicación actual del cliente';
    try {
      final places = await geocoding.Geocoding().placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (places.isNotEmpty) {
        final place = places.first;
        address = [place.street, place.locality, place.administrativeArea]
            .whereType<String>()
            .where((part) => part.trim().isNotEmpty)
            .join(', ');
      }
    } catch (_) {}
    return _RequestLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      address: address,
    );
  }

  Future<List<ServiceRequestDto>> listMine() async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) return const [];
    final data =
        await _client.get(
              '/services/requests',
              query: {'client_id': userId.toString()},
            )
            as List<dynamic>;
    return data
        .map((item) => ServiceRequestDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ServiceRequestDto> detail(int requestId) async {
    final data =
        await _client.get('/services/requests/$requestId')
            as Map<String, dynamic>;
    return ServiceRequestDto.fromJson(data);
  }

  Future<List<ServiceOfferDto>> offers(int requestId) async {
    try {
      final data =
          await _client.get('/services/requests/$requestId/offers')
              as List<dynamic>;
      final offers = data
          .map((item) => ServiceOfferDto.fromJson(item as Map<String, dynamic>))
          .toList();
      return offers.isEmpty ? demoServiceOffers : offers;
    } catch (_) {
      return demoServiceOffers;
    }
  }

  Future<ServiceRequestDto> acceptOffer({
    required int requestId,
    required int professionalId,
    required double amount,
  }) async {
    final data =
        await _client.post('/services/requests/$requestId/accept-offer', {
              'professional_id': professionalId,
              'amount': amount,
            })
            as Map<String, dynamic>;
    return ServiceRequestDto.fromJson(data);
  }

  Future<void> cancelRequest({
    required int requestId,
    required String reason,
  }) async {
    await _client.post('/services/requests/$requestId/cancel', {
      'reason': reason,
    });
  }

  Future<List<ServiceMessageDto>> messages(int requestId) async {
    final data =
        await _client.get('/services/requests/$requestId/messages')
            as List<dynamic>;
    return data
        .map((item) => ServiceMessageDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> sendMessage({
    required int requestId,
    required String body,
    String messageType = 'text',
    String? photoUrl,
    String? photoData,
    String? photoName,
  }) async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) throw Exception('Inicia sesion para enviar mensajes');
    await _client.post('/services/requests/$requestId/messages', {
      'sender_user_id': userId,
      'message_type': messageType,
      'body': body,
      'photo_url': photoUrl,
      'photo_data': photoData,
      'photo_name': photoName,
    });
  }

  Future<double> walletBalance() async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) return 0;
    final data =
        await _client.get('/services/wallet/$userId') as Map<String, dynamic>;
    return double.tryParse(data['balance'].toString()) ?? 0;
  }

  Future<List<WalletTransactionDto>> walletTransactions() async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) return const [];
    final data =
        await _client.get('/services/wallet/$userId/transactions')
            as List<dynamic>;
    return data
        .map(
          (item) => WalletTransactionDto.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<WalletTransactionDto> rechargeWallet({
    required double amount,
    required String paymentMethod,
    required String reference,
    String? proofData,
  }) async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) throw Exception('Inicia sesion para recargar');
    final data =
        await _client.post('/services/wallet/recharge', {
              'user_id': userId,
              'amount': amount,
              'payment_method': paymentMethod,
              'reference': reference,
              'proof_data': proofData,
            })
            as Map<String, dynamic>;
    return WalletTransactionDto.fromJson(data);
  }

  Future<void> payWithWallet({
    required int requestId,
    required double amount,
  }) async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) throw Exception('Inicia sesion para pagar');
    await _client.post('/services/wallet/pay', {
      'user_id': userId,
      'service_request_id': requestId,
      'amount': amount,
    });
  }

  Future<void> registerPayment({
    required int requestId,
    required double amount,
    required String method,
    String status = 'paid',
  }) async {
    await _client.post('/services/requests/$requestId/payments', {
      'amount': amount,
      'method': method,
      'status': status,
    });
  }

  Future<void> review({
    required int requestId,
    required int professionalId,
    required int rating,
    String? comment,
  }) async {
    final userId = await SessionStore.instance.userId;
    if (userId == null) throw Exception('Inicia sesion para calificar');
    await _client.post('/services/requests/$requestId/reviews', {
      'client_id': userId,
      'professional_id': professionalId,
      'rating': rating,
      'comment': comment,
    });
  }
}

const demoServiceOffers = <ServiceOfferDto>[
  ServiceOfferDto(professionalId: 9001, professionalName: 'Danilo M.', professionalPhone: '0990000001', rating: 4.9, totalJobs: 128, offeredPrice: 28, etaMinutes: 12, latitude: -1.2447, longitude: -78.6251, distanceKm: 3.2),
  ServiceOfferDto(professionalId: 9002, professionalName: 'María P.', professionalPhone: '0990000002', rating: 4.8, totalJobs: 94, offeredPrice: 30, etaMinutes: 15, latitude: -1.2538, longitude: -78.6104, distanceKm: 4.1),
  ServiceOfferDto(professionalId: 9003, professionalName: 'Carlos R.', professionalPhone: '0990000003', rating: 4.7, totalJobs: 76, offeredPrice: 25, etaMinutes: 18, latitude: -1.2386, longitude: -78.6172, distanceKm: 5.0),
];

class _RequestLocation {
  const _RequestLocation({
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  final double latitude;
  final double longitude;
  final String address;
}

class ServiceRequestDto {
  const ServiceRequestDto({
    required this.id,
    required this.status,
    required this.category,
    required this.description,
    required this.address,
    required this.createdAt,
    this.professionalId,
    this.professionalName,
    this.professionalPhone,
    this.estimatedPrice,
    this.latitude,
    this.longitude,
  });

  final int id;
  final String status;
  final String category;
  final String description;
  final String address;
  final String createdAt;
  final int? professionalId;
  final String? professionalName;
  final String? professionalPhone;
  final double? estimatedPrice;
  final double? latitude;
  final double? longitude;

  factory ServiceRequestDto.fromJson(Map<String, dynamic> json) {
    return ServiceRequestDto(
      id: json['id'] as int,
      status: json['status'].toString(),
      category: json['category'].toString(),
      description: json['description'].toString(),
      address: json['address'].toString(),
      createdAt: json['created_at'].toString(),
      professionalId: json['professional_id'] as int?,
      professionalName: json['professional_name']?.toString(),
      professionalPhone: json['professional_phone']?.toString(),
      estimatedPrice: json['estimated_price'] == null
          ? null
          : double.tryParse(json['estimated_price'].toString()),
      latitude: json['latitude'] == null
          ? null
          : double.tryParse(json['latitude'].toString()),
      longitude: json['longitude'] == null
          ? null
          : double.tryParse(json['longitude'].toString()),
    );
  }
}

class ServiceOfferDto {
  const ServiceOfferDto({
    required this.professionalId,
    required this.professionalName,
    required this.rating,
    required this.totalJobs,
    required this.offeredPrice,
    required this.etaMinutes,
    this.professionalPhone,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  final int professionalId;
  final String professionalName;
  final String? professionalPhone;
  final double rating;
  final int totalJobs;
  final double offeredPrice;
  final int etaMinutes;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  factory ServiceOfferDto.fromJson(Map<String, dynamic> json) {
    return ServiceOfferDto(
      professionalId: json['professional_id'] as int,
      professionalName: json['professional_name'].toString(),
      professionalPhone: json['professional_phone']?.toString(),
      rating: double.tryParse(json['rating'].toString()) ?? 0,
      totalJobs: int.tryParse(json['total_jobs'].toString()) ?? 0,
      offeredPrice: double.tryParse(json['offered_price'].toString()) ?? 0,
      etaMinutes: int.tryParse(json['eta_minutes'].toString()) ?? 0,
      latitude: json['latitude'] == null
          ? null
          : double.tryParse(json['latitude'].toString()),
      longitude: json['longitude'] == null
          ? null
          : double.tryParse(json['longitude'].toString()),
      distanceKm: json['distance_km'] == null
          ? null
          : double.tryParse(json['distance_km'].toString()),
    );
  }
}

class ServiceMessageDto {
  const ServiceMessageDto({
    required this.id,
    required this.senderUserId,
    required this.senderName,
    required this.messageType,
    required this.body,
    required this.createdAt,
    this.photoUrl,
  });

  final int id;
  final int senderUserId;
  final String senderName;
  final String messageType;
  final String body;
  final String? photoUrl;
  final String createdAt;

  factory ServiceMessageDto.fromJson(Map<String, dynamic> json) {
    return ServiceMessageDto(
      id: json['id'] as int,
      senderUserId: json['sender_user_id'] as int,
      senderName: json['sender_name'].toString(),
      messageType: json['message_type'].toString(),
      body: (json['body'] ?? '').toString(),
      photoUrl: json['photo_url']?.toString(),
      createdAt: json['created_at'].toString(),
    );
  }
}

class WalletTransactionDto {
  const WalletTransactionDto({
    required this.id,
    required this.amount,
    required this.type,
    required this.status,
    required this.createdAt,
    this.reference,
    this.paymentMethod,
    this.proofUrl,
    this.adminNote,
  });

  final int id;
  final double amount;
  final String type;
  final String status;
  final String createdAt;
  final String? reference;
  final String? paymentMethod;
  final String? proofUrl;
  final String? adminNote;

  factory WalletTransactionDto.fromJson(Map<String, dynamic> json) {
    return WalletTransactionDto(
      id: json['id'] as int,
      amount: double.tryParse(json['amount'].toString()) ?? 0,
      type: json['type'].toString(),
      status: json['status'].toString(),
      reference: json['reference']?.toString(),
      paymentMethod: json['payment_method']?.toString(),
      proofUrl: json['proof_url']?.toString(),
      adminNote: json['admin_note']?.toString(),
      createdAt: json['created_at'].toString(),
    );
  }
}
