class TourRequestModel {
  final String id;
  final String userId;
  final String userName;
  final String destination;
  final int members;
  final DateTime startDate;
  final DateTime endDate;
  final int durationDays;
  final String foodPreference;
  final String transportPreference;
  final String hotelPreference;
  final String status;
  final String createdAt;
  final String? assignedGuideId;
  final String? adminFeedback;

  TourRequestModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.destination,
    required this.members,
    required this.startDate,
    required this.endDate,
    this.durationDays = 3,
    required this.foodPreference,
    required this.transportPreference,
    this.hotelPreference = 'Standard',
    required this.createdAt,
    this.status = 'Pending',
    this.assignedGuideId,
    this.adminFeedback,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'place': destination,
      'members': members,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'durationDays': durationDays,
      'food': foodPreference,
      'transport': transportPreference,
      'hotel': hotelPreference,
      'status': status,
      'createdAt': createdAt,
      'assignedGuideId': assignedGuideId,
      'adminFeedback': adminFeedback,
    };
  }

  factory TourRequestModel.fromMap(Map<String, dynamic> map, String docId) {
    return TourRequestModel(
      id: docId,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? 'Unknown',
      destination: map['place'] ?? '',
      members: map['members'] ?? 1,
      startDate: DateTime.tryParse(map['startDate'] ?? '') ?? DateTime.now(),
      endDate: DateTime.tryParse(map['endDate'] ?? '') ?? DateTime.now(),
      durationDays: (map['durationDays'] ?? 3).toInt(),
      foodPreference: map['food'] is bool 
          ? (map['food'] == true ? 'Included' : 'None')
          : (map['food']?.toString() ?? 'None'),
      transportPreference: map['transport'] ?? 'Non-AC',
      hotelPreference: map['hotel'] ?? 'Standard',
      status: map['status'] ?? 'Pending',
      createdAt: map['createdAt'] ?? DateTime.now().toIso8601String(),
      assignedGuideId: map['assignedGuideId'],
      adminFeedback: map['adminFeedback'],
    );
  }
}

