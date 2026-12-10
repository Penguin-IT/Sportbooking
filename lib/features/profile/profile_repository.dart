import 'package:sqflite/sqflite.dart';
import '../../core/database/database_helper.dart';
import 'user_profile_model.dart';
import 'address_model.dart';
import '../../core/session_api.dart';

class ProfileRepository {
    Future<UserProfile> getProfile() async {
    final db = await DatabaseHelper.instance.personalDatabase;
    final maps = await db.query('user_profile', where: 'id = 1', limit: 1);
    final stored = maps.isEmpty
        ? const UserProfile(
            name: 'Người dùng SportBooking',
            email: 'user@example.com',
            phone: 'Chưa cập nhật',
          )
        : UserProfile.fromMap(maps.first);
    
    final accountEmail = auth.currentUser?.email;
    if (accountEmail == null || accountEmail.isEmpty) return stored;
    return UserProfile(
      name: stored.name,
      email: accountEmail,
      phone: stored.phone,
    );
  }

  Future<void> updateProfile(UserProfile profile) async {
    final db = await DatabaseHelper.instance.personalDatabase;
    await db.update(
      'user_profile',
      profile.toMap(),
      where: 'id = 1',
    );
  }

  Future<List<UserAddress>> getAddresses() async {
    final db = await DatabaseHelper.instance.personalDatabase;
    final maps = await db.query('addresses', orderBy: 'isDefault DESC');
    return maps.map((e) => UserAddress.fromMap(e)).toList();
  }

  Future<void> saveAddress(UserAddress address) async {
    final db = await DatabaseHelper.instance.personalDatabase;
    await db.transaction((txn) async {
      if (address.isDefault) {
        await txn.update('addresses', {'isDefault': 0});
      }
      await txn.insert(
        'addresses',
        address.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> deleteAddress(String id) async {
    final db = await DatabaseHelper.instance.personalDatabase;
    await db.delete('addresses', where: 'id = ?', whereArgs: [id]);
  }
}