import '../../features/booking/booking_options.dart';

import 'dart:convert';
import 'dart:async';
import '../session_api.dart';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/venues/venue_data.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('sport_booking.db');
    return _database!;
  }

  final Map<String, Future<Database>> _personal = {};

  Future<Database> get personalDatabase {
    final id = auth.currentUser?.uid;
    if (id == null) throw StateError('Bạn cần đăng nhập.');
    return _personal.putIfAbsent(id, () => _initDB('sport_user_$id.db'));
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onUpgrade: (db, old, next) async {
        if (old < 2) await _bookingV2(db);
      },
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE venues (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        address TEXT NOT NULL,
        sport TEXT NOT NULL,
        courtType TEXT NOT NULL,
        pricePerHour INTEGER NOT NULL,
        rating REAL NOT NULL,
        description TEXT NOT NULL,
        amenities TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE favorites (
        venueId TEXT PRIMARY KEY,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE bookings (
        id TEXT PRIMARY KEY,
        venueId TEXT NOT NULL,
        bookingDate TEXT NOT NULL,
        startTime TEXT NOT NULL,
        durationHours INTEGER NOT NULL,
        totalPrice INTEGER NOT NULL,
        createdAt TEXT NOT NULL,
        status TEXT NOT NULL,
        FOREIGN KEY (venueId) REFERENCES venues (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE user_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        phone TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE addresses (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        fullAddress TEXT NOT NULL,
        isDefault INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE promotions (
        id TEXT PRIMARY KEY,
        code TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        discountPercent INTEGER NOT NULL,
        maxDiscount INTEGER NOT NULL,
        minOrder INTEGER NOT NULL,
        expiryDate TEXT NOT NULL,
        isActive INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        isRead INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    final batch = db.batch();

    for (final venue in initialVenues) {
      batch.insert('venues', {
        'id': venue.id,
        'name': venue.name,
        'address': venue.address,
        'sport': venue.sport,
        'courtType': venue.courtType,
        'pricePerHour': venue.pricePerHour,
        'rating': venue.rating,
        'description': venue.description,
        'amenities': jsonEncode(venue.amenities),
      });
    }

    batch.insert('user_profile', {
      'id': 1,
      'name': 'Người dùng SportBooking',
      'email': 'user@example.com',
      'phone': 'Chưa cập nhật',
    });

    batch.insert('app_settings', {
      'key': 'notifications_enabled',
      'value': 'true',
    });

   

    batch.insert('notifications', {
      'id': 'notif_welcome',
      'title': 'Chào mừng bạn đến với SportBooking!',
      'body': 'Khám phá các cụm sân thể thao và đặt lịch nhanh chóng.',
      'createdAt': DateTime.now().toIso8601String(),
      'isRead': 0,
    });

    await batch.commit(noResult: true);
    await _bookingV2(db);
  }

  Future<void> _bookingV2(Database db) async {
    await db.execute(
      'ALTER TABLE venues ADD COLUMN courtCount INTEGER NOT NULL DEFAULT 1',
    );
    await db.execute("""UPDATE venues SET courtCount=CASE id
      WHEN 'venue_001' THEN 3 WHEN 'venue_002' THEN 3 WHEN 'venue_003' THEN 2
      WHEN 'venue_004' THEN 2 WHEN 'venue_005' THEN 4 ELSE 1 END""");
    for (final column in [
      'court INTEGER NOT NULL DEFAULT 1',
      "services TEXT NOT NULL DEFAULT '{}'",
      "payment TEXT NOT NULL DEFAULT 'cash'",
      "accessKey TEXT NOT NULL DEFAULT ''",
      "coupon TEXT NOT NULL DEFAULT ''",
    ]) {
      await db.execute('ALTER TABLE bookings ADD COLUMN $column');
    }
    await db.execute(
      'CREATE INDEX booking_calendar ON bookings(venueId,court,bookingDate)',
    );
    await db.insert('notifications', {
      'id': 'booking_rules_v2',
      'title': 'Quy định đặt và đổi lịch sân',
      'body': bookingRules,
      'createdAt': DateTime.now().toIso8601String(),
      'isRead': 0,
    });
  }
}
