import 'dart:convert';

import 'package:flutter/material.dart';

class Venue {
  final String id;
  final String name;
  final String address;
  final String sport;
  final String courtType;
  final int courtCount;
  final int pricePerHour;
  final double rating;
  final String description;
  final List<String> amenities;
  final bool active;
  final double latitude;
  final double longitude;
  final String imageUrl;
  final String ownerId;
  final String ownerEmail;
  final String approvalStatus;

  const Venue({
    required this.id,
    required this.name,
    required this.address,
    required this.sport,
    required this.courtType,
    this.courtCount = 1,
    required this.pricePerHour,
    required this.rating,
    required this.description,
    required this.amenities,
    this.active = true,
    this.latitude = 10.7769,
    this.longitude = 106.7009,
    this.imageUrl = '',
    this.ownerId = '',
    this.ownerEmail = '',
    this.approvalStatus = 'approved',
  });

  bool get isApproved => approvalStatus == 'approved';
  bool get isPending => approvalStatus == 'pending';
  bool get isRejected => approvalStatus == 'rejected';

  String get approvalLabel => switch (approvalStatus) {
    'approved' => 'Đã duyệt',
    'pending' => 'Chờ duyệt',
    'rejected' => 'Từ chối',
    _ => approvalStatus,
  };

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'sport': sport,
      'courtType': courtType,
      'courtCount': courtCount,
      'pricePerHour': pricePerHour,
      'rating': rating,
      'description': description,
      'amenities': jsonEncode(amenities),
      'latitude': latitude,
      'longitude': longitude,
      'imageUrl': imageUrl,
      'ownerId': ownerId,
      'ownerEmail': ownerEmail,
      'approvalStatus': approvalStatus,
    };
  }

  factory Venue.fromMap(Map<String, dynamic> map) {
    List<String> parsedAmenities = [];
    if (map['amenities'] is String) {
      try {
        final decoded = jsonDecode(map['amenities'] as String);
        if (decoded is List) {
          parsedAmenities = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        parsedAmenities = [];
      }
    } else if (map['amenities'] is List) {
      parsedAmenities = (map['amenities'] as List)
          .map((e) => e.toString())
          .toList();
    }

    return Venue(
      id: map['id'] as String,
      name: map['name'] as String,
      address: map['address'] as String,
      sport: map['sport'] as String,
      courtCount: map['courtCount'] as int? ?? 1,
      courtType: map['courtType'] as String,
      pricePerHour: map['pricePerHour'] as int,
      rating: (map['rating'] as num).toDouble(),
      description: map['description'] as String,
      amenities: parsedAmenities,
      active: map['active'] as bool? ?? true,
      latitude: (map['latitude'] as num?)?.toDouble() ?? 10.7769,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 106.7009,
      imageUrl: map['imageUrl'] as String? ?? '',
      ownerId: map['ownerId'] as String? ?? '',
      ownerEmail: map['ownerEmail'] as String? ?? '',
      approvalStatus: map['approvalStatus'] as String? ?? 'approved',
    );
  }

  String get formattedPrice {
    final digits = pricePerHour.toString();
    final result = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        result.write('.');
      }
      result.write(digits[i]);
    }

    return '$resultđ';
  }
}

IconData sportIcon(String sport) {
  return switch (sport) {
    'Bóng đá' => Icons.sports_soccer,
    'Bóng rổ' => Icons.sports_basketball,
    'Tennis' => Icons.sports_tennis,
    'Cầu lông' => Icons.sports_tennis,
    'Pickleball' => Icons.sports_handball,
    _ => Icons.sports,
  };
}