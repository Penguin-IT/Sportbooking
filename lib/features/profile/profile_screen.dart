import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'user_profile_model.dart';
import 'profile_repository.dart';
import 'addresses_screen.dart';
import 'help_screen.dart';
import '../notifications/notifications_screen.dart';
import '../booking/admin_booking_screen.dart';
import '../../core/session_api.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.isAdmin, this.isOwner = false});
  final bool isAdmin;
  final bool isOwner;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _repository = ProfileRepository();
  UserProfile _profile = const UserProfile(
    name: 'Người dùng SportBooking',
    email: 'user@example.com',
    phone: 'Chưa cập nhật',
  );

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final data = await _repository.getProfile();
    if (!mounted) return;
    setState(() {
      _profile = data;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Tài khoản',
          style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.navy,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _profile.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _profile.email,
                        style: const TextStyle(
                          color: Color(0xFFD1DDD5),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                       Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: Color(0xFF8FD5A9),
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            widget.isAdmin
                                ? 'Quản trị viên hệ thống'
                                : (widget.isOwner
                                      ? 'Đối tác Chủ sân'
                                      : 'Thành viên SportBooking'),
                            style: const TextStyle(
                              color: Color(0xFF8FD5A9),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const Text(
            'TÀI KHOẢN CỦA BẠN',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          _menuCard([
            _MenuItem(
              icon: Icons.person_outline,
              title: 'Thông tin cá nhân',
              subtitle: 'Tên, email và số điện thoại',
              onTap: _editProfile,
            ),
            _MenuItem(
              icon: Icons.location_on_outlined,
              title: 'Địa chỉ của tôi',
              subtitle: 'Quản lý địa chỉ liên hệ',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddressesScreen()),
                );
              },
            ),
          ]),
          if (widget.isAdmin) ...[
            const SizedBox(height: 24),
            const Text(
              'QUẢN TRỊ HỆ THỐNG (ADMIN)',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            _menuCard([
              _MenuItem(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Bảng điều khiển Quản trị viên',
                subtitle:
                    'Duyệt sân mới, đơn đặt, voucher & phân quyền chủ sân',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminBookingScreen(
                        isAdmin: true,
                        isOwner: false,
                      ),
                    ),
                  );
                },
              ),
            ]),
          ] else if (widget.isOwner) ...[
            const SizedBox(height: 24),
            const Text(
              'KÊNH ĐỐI TÁC CHỦ SÂN',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            _menuCard([
              _MenuItem(
                icon: Icons.storefront_outlined,
                title: 'Quản lý cụm sân & Duyệt đơn',
                subtitle: 'Xác nhận đơn đặt sân và cập nhật sân của bạn',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminBookingScreen(
                        isAdmin: false,
                        isOwner: true,
                      ),
                    ),
                  );
                },
              ),
            ]),
          ],
          const SizedBox(height: 24),
          const Text(
            'HỖ TRỢ VÀ CÀI ĐẶT',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          _menuCard([
            _MenuItem(
              icon: Icons.notifications_none,
              title: 'Thông báo',
              subtitle: 'Cập nhật lịch đặt và ưu đãi',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                );
              },
            ),
            _MenuItem(
              icon: Icons.help_outline,
              title: 'Trợ giúp',
              subtitle: 'Câu hỏi thường gặp và hỗ trợ',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                );
              },
            ),
            _MenuItem(
              icon: Icons.info_outline,
              title: 'Về SportBooking',
              subtitle: 'Ứng dụng đặt sân thể thao',
              onTap: _showAbout,
            ),
          ]),

          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _showLogout,
            icon: const Icon(Icons.logout, size: 19),
            label: const Text('Đăng xuất'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              side: BorderSide(color: Colors.red.shade200),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text(
              'SPORTBOOKING • DEMO VERSION',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuCard(List<_MenuItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBE5)),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 7,
              ),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2EB),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(items[i].icon, color: AppTheme.green, size: 21),
              ),
              title: Text(
                items[i].title,
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  items[i].subtitle,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
              ),
              trailing: const Icon(Icons.chevron_right, color: AppTheme.muted),
              onTap: items[i].onTap,
            ),
            if (i < items.length - 1)
              const Divider(
                height: 1,
                indent: 72,
                endIndent: 16,
                color: Color(0xFFE7EBE5),
              ),
          ],
        ],
      ),
    );
  }

  void _editProfile() {
    final messenger = ScaffoldMessenger.of(context);
    final nameController = TextEditingController(text: _profile.name);
    final emailController = TextEditingController(text: _profile.email);
    final phoneController = TextEditingController(
      text: _profile.phone == 'Chưa cập nhật' ? '' : _profile.phone,
    );

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Thông tin cá nhân'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Họ và tên'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  readOnly: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (email đăng nhập, không đổi tại đây)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Số điện thoại'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.green),
              onPressed: () async {
                final newName = nameController.text.trim();
                final newEmail = emailController.text.trim();

                if (newName.isEmpty || newEmail.isEmpty) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Tên và email không được để trống.'),
                    ),
                  );
                  return;
                }

                final updated = UserProfile(
                  name: newName,
                  email: newEmail,
                  phone: phoneController.text.trim().isEmpty
                      ? 'Chưa cập nhật'
                      : phoneController.text.trim(),
                );

                await _repository.updateProfile(updated);
                if (!mounted) return;

                setState(() {
                  _profile = updated;
                });

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Lưu thay đổi'),
            ),
          ],
        );
      },
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'SportBooking',
      applicationVersion: '1.0.0 Demo',
      applicationLegalese: 'Ứng dụng đặt sân thể thao.',
    );
  }

  Future<void> _showLogout() async {
    try {
      await auth.signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa đăng xuất được. Hãy thử lại.')),
      );
    }
  }
}

class _MenuItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
