class ServiceRequestModel {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String serviceType;
  final String address;
  final String assignedAt;
  final String date;
  final String time;
  final String status;
  final double estimatedFee;
  final String? description;
  final String? priority;
  final String? assignedTechnicianId;
  final String? assignedTechnicianName;
  final List<Map<String, dynamic>>? serviceDetails; // Added for detailed service information
  final DateTime createdAt;
  final DateTime updatedAt;

  ServiceRequestModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.serviceType,
    required this.address,
    required this.assignedAt,
    required this.date,
    required this.time,
    required this.status,
    required this.estimatedFee,
    this.description,
    this.priority,
    this.assignedTechnicianId,
    this.assignedTechnicianName,
    this.serviceDetails,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ServiceRequestModel.fromMap(Map<String, dynamic> map, String id) {
    return ServiceRequestModel(
      id: id,
      customerId: map['customerId'] ?? '',
      customerName: map['customerName'] ?? '',
      customerPhone: map['customerPhone'] ?? '',
      serviceType: map['serviceType'] ?? '',
      address: map['address'] ?? '',
      assignedAt: map['assignedAt'] ?? '',
      date: map['date'] ?? '',
      time: map['time'] ?? '',
      status: map['status'] ?? '',
      estimatedFee: _parseDouble(map['estimatedFee']),
      description: map['description'],
      priority: map['priority'],
      assignedTechnicianId: map['assignedTechnicianId'],
      assignedTechnicianName: map['assignedTechnicianName'],
      serviceDetails: map['serviceDetails'] != null
          ? List<Map<String, dynamic>>.from(map['serviceDetails'])
          : null,
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'serviceType': serviceType,
      'address': address,
      'assignedAt': assignedAt,
      'date': date,
      'time': time,
      'status': status,
      'estimatedFee': estimatedFee,
      'description': description,
      'priority': priority,
      'assignedTechnicianId': assignedTechnicianId,
      'assignedTechnicianName': assignedTechnicianName,
      'serviceDetails': serviceDetails,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static double _parseDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  ServiceRequestModel copyWith({
    String? id,
    String? customerId,
    String? customerName,
    String? customerPhone,
    String? serviceType,
    String? address,
    String? assignedAt,
    String? date,
    String? time,
    String? status,
    double? estimatedFee,
    String? description,
    String? priority,
    String? assignedTechnicianId,
    String? assignedTechnicianName,
    List<Map<String, dynamic>>? serviceDetails,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ServiceRequestModel(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      serviceType: serviceType ?? this.serviceType,
      address: address ?? this.address,
      assignedAt: assignedAt ?? this.assignedAt,
      date: date ?? this.date,
      time: time ?? this.time,
      status: status ?? this.status,
      estimatedFee: estimatedFee ?? this.estimatedFee,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      assignedTechnicianId: assignedTechnicianId ?? this.assignedTechnicianId,
      assignedTechnicianName: assignedTechnicianName ?? this.assignedTechnicianName,
      serviceDetails: serviceDetails ?? this.serviceDetails,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
} 