import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sport_booking/features/venues/venue_map_screen.dart';

import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import '../booking/admin_booking_screen.dart';
import '../booking/booking_store.dart';
import '../booking/my_bookings_screen.dart';
import '../favorites/favorites_screen.dart';
import '../favorites/favorites_store.dart';
import '../notifications/notification_repository.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_screen.dart';
import '../promotions/promotions_screen.dart';
import '../venues/venue_detail_screen.dart';
import '../venues/venue_image.dart';
import '../venues/venue_model.dart';
import '../venues/venue_repository.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.isAdmin,
    this.isOwner = false,
  });

  final bool isAdmin;
  final bool isOwner;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedCategory = 0;
  int selectedTab = 0;
  final _venueRepo = VenueRepository();
  List<Venue> _allVenues = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String? _loadError;
  final _notifRepo = NotificationRepository();
  int _unread = 0;
  Timer? _unreadTimer;

  final categories = const [
    ('Tất cả', Icons.sports),
    ('Bóng đá', Icons.sports_soccer),
    ('Cầu lông', Icons.sports_tennis),
    ('Tennis', Icons.sports_tennis),
    ('Bóng rổ', Icons.sports_basketball),
    ('Pickleball', Icons.sports_handball),
  ];

  @override
  void initState() {
    super.initState();
    _loadVenues();
    _loadUnread();
    VenueRepository.changes.addListener(_loadVenues);
    BookingStore.goToTab.addListener(_goToRequestedTab);
    _unreadTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _loadUnread(),
    );
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    VenueRepository.changes.removeListener(_loadVenues);
    BookingStore.goToTab.removeListener(_goToRequestedTab);
    super.dispose();
  }

  void _goToRequestedTab() {
    final tab = BookingStore.goToTab.value;
    if (tab < 0 || !mounted) return;
    BookingStore.goToTab.value = -1;
    setState(() => selectedTab = tab);
  }

  Future<void> _loadUnread() async {
    try {
      final count = await _notifRepo.unreadCount();
      if (!mounted) return;
      setState(() => _unread = count);
    } catch (_) {
      // Mất mạng tạm thời: giữ nguyên số cũ.
    }
  }

  Future<void> _loadVenues() async {
    try {
      final list = await _venueRepo.getAllVenues(refresh: true);
      if (!mounted) return;
      setState(() {
        _allVenues = list;
        _loadError = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = errorText(e);
        _isLoading = false;
      });
    }
  }

  List<Venue> get filteredVenues {
    final selectedSport = categories[selectedCategory].$1;
    return _allVenues.where((v) {
      final matchSport = selectedSport == 'Tất cả' || v.sport == selectedSport;
      final matchQuery =
          _searchQuery.isEmpty ||
          v.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          v.address.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchSport && matchQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: selectedTab,
          children: [
            _buildHome(),
            const MyBookingsScreen(),
            const VenuesMapScreen(),
            const FavoritesScreen(),
            ProfileScreen(isAdmin: widget.isAdmin, isOwner: widget.isOwner),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (index) {
          setState(() => selectedTab = index);
        },
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE1EEE5),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Lịch đặt',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Bản đồ',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'Yêu thích',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }

  Widget _buildHome() {
    final venues = filteredVenues;
    final canManage = widget.isAdmin || widget.isOwner;

    return RefreshIndicator(
      color: AppTheme.green,
      onRefresh: () async {
        await Future.wait([_loadVenues(), _loadUnread()]);
      },
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SPORTBOOKING',
                            style: TextStyle(
                              color: AppTheme.green,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'Sẵn sàng ra sân?',
                            style: TextStyle(
                              color: AppTheme.navy,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Tìm sân tốt, chơi hết mình.',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        );
                        _loadUnread();
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE7EBE5),
                              ),
                            ),
                            child: const Icon(
                              Icons.notifications_none,
                              color: AppTheme.navy,
                            ),
                          ),
                          if (_unread > 0)
                            Positioned(
                              right: -4,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade600,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _unread > 9 ? '9+' : '$_unread',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (canManage) ...[
                      const SizedBox(width: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminBookingScreen(
                                isAdmin: widget.isAdmin,
                                isOwner: widget.isOwner,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE7EBE5)),
                          ),
                          child: Icon(
                            widget.isAdmin
                                ? Icons.admin_panel_settings_outlined
                                : Icons.storefront_outlined,
                            color: AppTheme.green,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE4E9E2)),
                  ),
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: const InputDecoration(
                      icon: Icon(Icons.search, color: AppTheme.green),
                      hintText: 'Tìm tên sân, khu vực...',
                      hintStyle: TextStyle(color: AppTheme.muted, fontSize: 14),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle(
                  'Môn thể thao',
                  'Xem bản đồ',
                  onAction: () => setState(() => selectedTab = 2),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final category = categories[index];
                      final selected = selectedCategory == index;

                      return GestureDetector(
                        onTap: () => setState(() => selectedCategory = index),
                        child: SizedBox(
                          width: 76,
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.green
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: selected
                                        ? AppTheme.green
                                        : const Color(0xFFE4E9E2),
                                  ),
                                ),
                                child: Icon(
                                  category.$2,
                                  color: selected
                                      ? Colors.white
                                      : AppTheme.navy,
                                  size: 25,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                category.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppTheme.green
                                      : AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 27),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppTheme.navy,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -20,
                        bottom: -24,
                        child: Icon(
                          Icons.sports_soccer,
                          size: 125,
                          color: Colors.white.withValues(alpha: 0.07),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF315B43),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'ƯU ĐÃI DÀNH CHO BẠN',
                              style: TextStyle(
                                color: Color(0xFFD8F0DF),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 15),
                          const Text(
                            'Thêm trận hay,\nbớt lo chi phí.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 9),
                          const Text(
                            'Khám phá sân phù hợp với đội của bạn.',
                            style: TextStyle(
                              color: Color(0xFFD0D9D2),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PromotionsScreen(),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFDDEBDD),
                              foregroundColor: AppTheme.navy,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            child: const Text(
                              'Khám phá ngay',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                _sectionTitle(
                  'Gợi ý cho bạn',
                  'Xem tất cả',
                  onAction: () => setState(() => selectedCategory = 0),
                ),
                const SizedBox(height: 15),
                if (_isLoading)
                  const Center(
                    child: CircularProgressIndicator(color: AppTheme.green),
                  )
                else if (venues.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE7EBE5)),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.sports,
                          size: 40,
                          color: AppTheme.muted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _loadError ??
                              'Chưa có dữ liệu sân cho môn "${categories[selectedCategory].$1}"',
                          style: const TextStyle(
                            color: AppTheme.muted,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (_loadError != null)
                          TextButton(
                            onPressed: _loadVenues,
                            child: const Text('Thử lại'),
                          ),
                      ],
                    ),
                  )
                else
                  ...venues.map(
                    (venue) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _venueCard(venue),
                    ),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'Hệ thống SportBooking · Đồng bộ trực tuyến theo thời gian thực.',
                  style: TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String action, {VoidCallback? onAction}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        GestureDetector(
          onTap: onAction,
          child: Text(
            action,
            style: const TextStyle(
              color: AppTheme.green,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _venueCard(Venue venue) {
    final isFav = FavoritesStore.isFavorite(venue);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => VenueDetailScreen(venue: venue)),
          ).then((_) => setState(() {}));
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE7EBE5)),
          ),
          child: Row(
            children: [
              VenueImage(
                venue: venue,
                width: 88,
                height: 100,
                borderRadius: BorderRadius.circular(14),
                iconSize: 38,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.star,
                          size: 15,
                          color: Color(0xFFE6A23C),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          venue.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            color: AppTheme.navy,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Thêm hoặc bỏ yêu thích',
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          padding: EdgeInsets.zero,
                          onPressed: () async {
                            await FavoritesStore.toggle(venue);
                            setState(() {});
                          },
                          icon: Icon(
                            isFav ? Icons.favorite : Icons.favorite_border,
                            color: isFav ? Colors.redAccent : AppTheme.muted,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      venue.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${venue.sport} · ${venue.courtType}',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: AppTheme.muted,
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            venue.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${venue.formattedPrice}/giờ',
                      style: const TextStyle(
                        color: AppTheme.green,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}