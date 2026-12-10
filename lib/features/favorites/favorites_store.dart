import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../venues/venue_model.dart';
import '../venues/venue_repository.dart';
class FavoritesStore {
  FavoritesStore._();

  static final Set<String> _venueIds = {};
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<void> init() async {
    final db = await DatabaseHelper.instance.personalDatabase;
    final results = await db.query('favorites');
    _venueIds.clear();
    for (final row in results) {
      _venueIds.add(row['venueId'] as String);
    }
    changes.value++;
  }

  static bool isFavorite(Venue venue) {
    return _venueIds.contains(venue.id);
  }

  static Future<bool> toggle(Venue venue) async {
    final db = await DatabaseHelper.instance.personalDatabase;
    final bool added;

    if (_venueIds.contains(venue.id)) {
      _venueIds.remove(venue.id);
      await db.delete('favorites', where: 'venueId = ?', whereArgs: [venue.id]);
      added = false;
    } else {
      _venueIds.add(venue.id);
      await db.insert('favorites', {
        'venueId': venue.id,
        'createdAt': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      added = true;
    }

    changes.value++;
    return added;
  }

   static Future<List<Venue>> getFavorites() async {
    if (_venueIds.isEmpty) return [];
    final all = await VenueRepository().getAllVenues();
    return all.where((v) => _venueIds.contains(v.id)).toList();
  }
}
