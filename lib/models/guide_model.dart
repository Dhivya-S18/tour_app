class GuideModel {
  final String id;
  final String name;
  final String specialty;
  final String phone;
  final double rating;
  final bool isAvailable;
  final int experience;
  final String status;

  GuideModel({
    required this.id,
    required this.name,
    required this.specialty,
    required this.phone,
    this.rating = 5.0,
    this.isAvailable = true,
    this.experience = 0,
    this.status = 'Active',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'specialty': specialty,
      'phone': phone,
      'rating': rating,
      'isAvailable': isAvailable,
      'experience': experience,
      'status': status,
    };
  }

  factory GuideModel.fromMap(Map<String, dynamic> map, String docId) {
    return GuideModel(
      id: docId,
      name: map['name'] ?? '',
      specialty: map['specialty'] ?? '',
      phone: map['phone'] ?? '',
      rating: (map['rating'] ?? 5.0).toDouble(),
      isAvailable: map['isAvailable'] ?? true,
      experience: map['experience'] ?? 0,
      status: map['status'] ?? 'Active',
    );
  }
}
