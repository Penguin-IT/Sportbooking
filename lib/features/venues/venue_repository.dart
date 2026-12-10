import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/session_api.dart';
import 'venue_model.dart';

class VenueRepository {
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static List<Venue>? _cache;
  static DateTime _cachedAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<Venue>> getAllVenues({
    bool includeInactive = false,
    bool refresh = false,
  }) async {
    final fresh =
        _cache != null &&
        DateTime.now().difference(_cachedAt) < const Duration(seconds: 20);
    if (refresh || !fresh) {
      final data = await bookingRequest('venues', {'scope': 'public'});
      _cache = [
        for (final item in data['rows'] as List)
          Venue.fromMap(Map<String, dynamic>.from(item as Map)),
      ];
      _cachedAt = DateTime.now();
    }
    final all = _cache!;
    return includeInactive ? List.of(all) : all.where((v) => v.active).toList();
  }

  Future<List<Venue>> getManagedVenues({required String scope}) async {
    final data = await bookingRequest('venues', {'scope': scope});
    return [
      for (final item in data['rows'] as List)
        Venue.fromMap(Map<String, dynamic>.from(item as Map)),
    ];
  }

  Future<List<Venue>> getVenuesBySport(String sport) async {
    final all = await getAllVenues();
    return all.where((v) => v.sport == sport).toList();
  }

  Future<Venue?> getVenueById(String id) async {
    for (final venue in await getAllVenues(includeInactive: true)) {
      if (venue.id == id) return venue;
    }
    return null;
  }

  Future<void> saveVenue(Venue venue, {String? ownerEmail}) async {
    final payload = <String, dynamic>{
      'id': venue.id,
      'name': venue.name,
      'address': venue.address,
      'sport': venue.sport,
      'courtType': venue.courtType,
      'courtCount': venue.courtCount,
      'pricePerHour': venue.pricePerHour,
      'description': venue.description,
      'amenities': venue.amenities,
      'latitude': venue.latitude,
      'longitude': venue.longitude,
      'imageUrl': venue.imageUrl,
    };
    if (ownerEmail != null) {
      payload['ownerEmail'] = ownerEmail;
    }
    await bookingRequest('venue_save', payload);
    _cache = null;
    changes.value++;
  }

  Future<void> approveVenue(String id, String status) async {
    await bookingRequest('venue_approve', {'id': id, 'status': status});
    _cache = null;
    changes.value++;
  }

  Future<void> toggleVenueActive(String id, bool active) async {
    await bookingRequest('venue_toggle', {'id': id, 'active': active});
    _cache = null;
    changes.value++;
  }

  Future<void> deleteVenue(String id) async {
    await bookingRequest('venue_delete', {'id': id});
    _cache = null;
    changes.value++;
  }

  Future<String> uploadVenueImage(Uint8List bytes, String ext) async {
    final data = await bookingRequest('upload_image', {
      'data': base64Encode(bytes),
      'ext': ext,
    });
    return data['url'] as String;
  }
}