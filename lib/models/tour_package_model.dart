class TourPackageModel {
  final String id;
  final String requestId; // Keep for legacy/request support
  final String userId;    // Keep for legacy/request support
  final String category;  // 'College', 'Family', 'Leisure'
  final String destination;
  final List<String> guideNames;
  final List<String> guideIds;
  final String hotel;
  final String transport;
  final String foodOptions;
  final double price;
  final String offers;    // Legacy text field
  final String imageUrl;
  final String description;
  final List<String> itinerary;
  final List<String> importantPlaces;
  final String status;
  final bool isOffer;
  final double discountPercentage;
  final int days;               // Total duration
  final List<String> conditions; // Age limits, restrictions, etc.

  // Convenience getters for backward compatibility
  String get guideName => guideNames.isNotEmpty ? guideNames.join(', ') : 'Unassigned';
  String get guideId => guideIds.isNotEmpty ? guideIds.first : '';

  TourPackageModel({
    required this.id,
    this.requestId = '',
    this.userId = '',
    required this.category,
    required this.destination,
    required this.guideNames,
    this.guideIds = const [],
    required this.hotel,
    required this.transport,
    required this.foodOptions,
    required this.price,
    this.offers = '',
    this.imageUrl = '',
    this.description = '',
    this.itinerary = const [],
    this.importantPlaces = const [],
    this.status = 'Available',
    this.isOffer = false,
    this.discountPercentage = 0.0,
    this.days = 3,
    this.conditions = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'requestId': requestId,
      'userId': userId,
      'category': category,
      'destination': destination,
      'guideNames': guideNames,
      'guideIds': guideIds,
      'hotel': hotel,
      'transport': transport,
      'foodOptions': foodOptions,
      'price': price,
      'offers': offers,
      'imageUrl': imageUrl,
      'description': description,
      'itinerary': itinerary,
      'importantPlaces': importantPlaces,
      'status': status,
      'isOffer': isOffer,
      'discountPercentage': discountPercentage,
      'days': days,
      'conditions': conditions,
    };
  }

  factory TourPackageModel.fromMap(Map<String, dynamic> map, String docId) {
    // Backward compatibility for single guide strings
    List<String> gNames = [];
    if (map['guideNames'] != null) {
      gNames = List<String>.from(map['guideNames']);
    } else if (map['guideName'] != null) {
      gNames = [map['guideName']];
    }

    List<String> gIds = [];
    if (map['guideIds'] != null) {
      gIds = List<String>.from(map['guideIds']);
    } else if (map['guideId'] != null) {
      gIds = [map['guideId']];
    }

    return TourPackageModel(
      id: docId,
      requestId: map['requestId'] ?? '',
      userId: map['userId'] ?? '',
      category: map['category'] ?? 'General',
      destination: map['destination'] ?? '',
      guideNames: gNames,
      guideIds: gIds,
      hotel: map['hotel'] ?? '',
      transport: map['transport'] ?? '',
      foodOptions: map['foodOptions'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      offers: map['offers'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      description: map['description'] ?? '',
      itinerary: List<String>.from(map['itinerary'] ?? []),
      importantPlaces: List<String>.from(map['importantPlaces'] ?? []),
      status: map['status'] ?? 'Available',
      isOffer: map['isOffer'] ?? false,
      discountPercentage: (map['discountPercentage'] ?? 0.0).toDouble(),
      days: (map['days'] ?? 3).toInt(),
      conditions: List<String>.from(map['conditions'] ?? []),
    );
  }

  TourPackageModel copyWith({
    String? id,
    String? requestId,
    String? userId,
    String? category,
    String? destination,
    List<String>? guideNames,
    List<String>? guideIds,
    String? hotel,
    String? transport,
    String? foodOptions,
    double? price,
    String? imageUrl,
    String? description,
    List<String>? itinerary,
    List<String>? importantPlaces,
    String? status,
    bool? isOffer,
    double? discountPercentage,
    int? days,
    List<String>? conditions,
  }) {
    return TourPackageModel(
      id: id ?? this.id,
      requestId: requestId ?? this.requestId,
      userId: userId ?? this.userId,
      category: category ?? this.category,
      destination: destination ?? this.destination,
      guideNames: guideNames ?? this.guideNames,
      guideIds: guideIds ?? this.guideIds,
      hotel: hotel ?? this.hotel,
      transport: transport ?? this.transport,
      foodOptions: foodOptions ?? this.foodOptions,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      description: description ?? this.description,
      itinerary: itinerary ?? this.itinerary,
      importantPlaces: importantPlaces ?? this.importantPlaces,
      status: status ?? this.status,
      isOffer: isOffer ?? this.isOffer,
      discountPercentage: discountPercentage ?? this.discountPercentage,
      days: days ?? this.days,
      conditions: conditions ?? this.conditions,
    );
  }
}
