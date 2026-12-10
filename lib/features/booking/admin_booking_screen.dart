import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import '../promotions/promotion_model.dart';
import '../promotions/promotion_repository.dart';
import '../venues/venue_image.dart';
import '../venues/venue_model.dart';
import '../venues/venue_repository.dart';
import 'booking_model.dart';
import 'booking_store.dart';
import '../../core/app_permissions.dart';

class AdminBookingScreen extends StatefulWidget {
  const AdminBookingScreen({
    super.key,
    required this.isAdmin,
    this.isOwner = false,
  });

  final bool isAdmin;
  final bool isOwner;

  @override
  State<AdminBookingScreen> createState() => _AdminBookingScreenState();
}

class _AdminBookingScreenState extends State<AdminBookingScreen> {
  String selectedFilter = 'Chờ xác nhận';
  List<Booking> _allBookings = [];
  List<Venue> _venues = [];
  List<Promotion> _promotions = [];
  List <dynamic>_users = [];

  final _venueRepo = VenueRepository();
  final _promoRepo = PromotionRepository();
  final _picker = ImagePicker();

  final List<String> _sportsList = const [
    'Bóng đá',
    'Cầu lông',
    'Tennis',
    'Bóng rổ',
    'Pickleball',
  ];

  bool _bookingsLoading = true;
  String? _bookingsError;

  bool get _canManage => widget.isAdmin || widget.isOwner;
  String get _scope => widget.isAdmin ? 'admin' : 'owner';

  @override
  void initState() {
    super.initState();
    if (_canManage) {
      _loadManagedData();
      BookingStore.changes.addListener(_reloadBookings);
      _reloadBookings();
    }
  }

  @override
  void dispose() {
    if (_canManage) {
      BookingStore.changes.removeListener(_reloadBookings);
    }
    super.dispose();
  }

  Future<void> _reloadBookings() async {
    if (!_canManage) return;
    try {
      final list = await BookingStore.getBookings(scope: _scope);
      if (!mounted) return;
      setState(() {
        _allBookings = list;
        _bookingsError = null;
        _bookingsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _bookingsError = errorText(e);
        _bookingsLoading = false;
      });
    }
  }

  Future<void> _loadManagedData() async {
    try {
      final venues = await _venueRepo.getManagedVenues(scope: _scope);
      List<Promotion> promos = [];
      List <dynamic>users = [];
      if (widget.isAdmin) {
        promos = await _promoRepo.getAdminPromotions();
        final userRes = await bookingRequest('users', {});
        users = [
          for (final item in userRes['rows'] as List)
            Map<String, dynamic>.from(item as Map),
        ];
      }
      if (!mounted) return;
      setState(() {
        _venues = venues;
        _promotions = promos;
        _users = users;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  List<Booking> get filteredBookings {
    if (selectedFilter == 'Tất cả') return _allBookings;
    return _allBookings.where((b) => b.status == selectedFilter).toList();
  }

  int get pendingCount =>
      _allBookings.where((b) => b.status == 'Chờ xác nhận').length;
  int get approvedCount =>
      _allBookings.where((b) => b.status == 'Đã xác nhận').length;
  int get cancelledCount =>
      _allBookings.where((b) => b.status == 'Đã hủy').length;

  int get approvedRevenue => _allBookings
      .where((b) => b.status == 'Đã xác nhận')
      .fold(0, (sum, b) => sum + b.totalPrice);

  String _formatPrice(int amount) {
    final digits = amount.toString();
    final result = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
      result.write(digits[i]);
    }
    return '$resultđ';
  }

  Future<void> _approveBooking(Booking booking) async {
    final messenger = ScaffoldMessenger.of(context);
    final bool ok;
    try {
      ok = await BookingStore.approve(booking.id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
      return;
    }
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa thể duyệt: đơn chưa thanh toán hoặc đã đổi trạng thái.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.green,
        content: Text('Đã duyệt đơn đặt sân ${booking.id} thành công.'),
      ),
    );
  }

  void _rejectBooking(Booking booking) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Từ chối / Hủy đơn đặt sân?'),
          content: Text(
            'Bạn có chắc muốn từ chối đơn mã ${booking.id} tại ${booking.venue.name}?\nKhung giờ ${booking.startTime} - ${booking.endTime} ngày ${booking.formattedDate} sẽ được mở lại.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: () async {
                final bool changed;
                try {
                  changed = await BookingStore.cancel(
                    booking.id,
                    byAdmin: true,
                  );
                } catch (e) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
                  return;
                }
                if (!changed) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Đơn đã thay đổi, không thể hủy.'),
                    ),
                  );
                  return;
                }
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Đã từ chối đơn đặt sân ${booking.id}.'),
                  ),
                );
              },
              child: const Text('Xác nhận từ chối'),
            ),
          ],
        );
      },
    );
  }

  void _showVenueDialog([Venue? existing]) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final courtTypeCtrl = TextEditingController(text: existing?.courtType ?? '');
    final countCtrl = TextEditingController(
      text: (existing?.courtCount ?? 1).toString(),
    );
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.pricePerHour.toString() : '',
    );
    final latCtrl = TextEditingController(
      text: (existing?.latitude ?? 10.7769).toString(),
    );
    final lngCtrl = TextEditingController(
      text: (existing?.longitude ?? 106.7009).toString(),
    );
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final ownerEmailCtrl = TextEditingController(
      text: existing?.ownerEmail ?? '',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final amenitiesCtrl = TextEditingController(
      text: existing != null
          ? existing.amenities.join(', ')
          : 'Bãi giữ xe, Nước uống',
    );
    String selectedSport = existing?.sport ?? _sportsList.first;
    bool uploading = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickAndUpload() async {
              final source = await showModalBottomSheet<ImageSource>(
                context: dialogContext,
                builder: (sheetCtx) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.camera_alt_outlined),
                        title: const Text('Chụp ảnh bằng Camera'),
                        onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
                      ),
                      ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: const Text('Chọn ảnh từ Thư viện'),
                        onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
                      ),
                    ],
                  ),
                ),
              );
              if (source == null || !dialogContext.mounted) return;

              final granted = source == ImageSource.camera
                  ? await AppPermissions.requestCamera(dialogContext)
                  : await AppPermissions.requestPhotos(dialogContext);
              if (!granted) return;

              final picked = await _picker.pickImage(
                source: source,
                maxWidth: 1280,
                imageQuality: 80,
              );
              if (picked == null) return;
              setDialogState(() => uploading = true);
              try {
                final bytes = await picked.readAsBytes();
                final parts = picked.name.split('.');
                final ext = parts.length > 1 ? parts.last : 'jpg';
                final url = await _venueRepo.uploadVenueImage(bytes, ext);
                imageCtrl.text = url;
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Đã tải ảnh lên máy chủ thành công.'),
                    ),
                  );
                }
              } catch (e) {
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text(errorText(e))),
                  );
                }
              } finally {
                if (dialogContext.mounted) {
                  setDialogState(() => uploading = false);
                }
              }
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              title: Text(
                existing == null
                    ? (widget.isAdmin
                          ? 'Thêm cụm sân mới'
                          : 'Đăng ký cụm sân mới')
                    : 'Cập nhật cụm sân',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Tên cụm sân *'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _sportsList.contains(selectedSport)
                          ? selectedSport
                          : _sportsList.first,
                      decoration: const InputDecoration(labelText: 'Môn thể thao'),
                      items: _sportsList
                          .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedSport = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: courtTypeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Loại mặt sân (VD: Sân 5 người) *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Địa chỉ (Quận/Huyện, TP.HCM) *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: countCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Số sân (1–20) *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Giá / giờ (VNĐ) *',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: latCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(labelText: 'Vĩ độ (Lat)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: lngCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            decoration: const InputDecoration(labelText: 'Kinh độ (Lng)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: imageCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Link ảnh sân (URL)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'Chọn ảnh từ thư viện',
                          onPressed: uploading ? null : pickAndUpload,
                          icon: uploading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.photo_library_outlined),
                        ),
                      ],
                    ),
                    if (widget.isAdmin) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: ownerEmailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email chủ sân quản lý (tùy chọn)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Mô tả giới thiệu'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amenitiesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tiện ích (ngăn cách bằng dấu phẩy)',
                      ),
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
                    final name = nameCtrl.text.trim();
                    final address = addressCtrl.text.trim();
                    final courtType = courtTypeCtrl.text.trim();
                    final count = int.tryParse(countCtrl.text.trim()) ?? 0;
                    final price = int.tryParse(priceCtrl.text.trim()) ?? 0;
                    final lat = double.tryParse(latCtrl.text.trim());
                    final lng = double.tryParse(lngCtrl.text.trim());

                    if (name.isEmpty ||
                        address.isEmpty ||
                        courtType.isEmpty ||
                        count < 1 ||
                        count > 20 ||
                        price < 1000 ||
                        lat == null ||
                        lng == null) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Vui lòng nhập đầy đủ tên, loại sân, địa chỉ, số sân (1–20), giá >= 1.000đ và tọa độ hợp lệ.',
                          ),
                        ),
                      );
                      return;
                    }

                    final amenities = amenitiesCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList();

                    final venue = Venue(
                      id: existing?.id ??
                          'venue_${DateTime.now().millisecondsSinceEpoch}',
                      name: name,
                      address: address,
                      sport: selectedSport,
                      courtType: courtType,
                      courtCount: count,
                      pricePerHour: price,
                      rating: existing?.rating ?? 4.8,
                      latitude: lat,
                      longitude: lng,
                      imageUrl: imageCtrl.text.trim(),
                      description: descCtrl.text.trim().isEmpty
                          ? 'Sân tiêu chuẩn, thoáng mát, phục vụ chu đáo.'
                          : descCtrl.text.trim(),
                      amenities: amenities.isEmpty
                          ? const ['Bãi giữ xe', 'Nước uống']
                          : amenities,
                    );

                    try {
                      await _venueRepo.saveVenue(
                        venue,
                        ownerEmail: widget.isAdmin
                            ? ownerEmailCtrl.text.trim()
                            : null,
                      );
                    } catch (e) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text(errorText(e))),
                        );
                      }
                      return;
                    }
                    await _loadManagedData();
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (mounted && !widget.isAdmin && existing == null) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppTheme.green,
                          content: Text(
                            'Đã gửi đăng ký sân. Chờ quản trị viên phê duyệt.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Lưu sân'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _approveVenue(Venue venue, String status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _venueRepo.approveVenue(venue.id, status);
      await _loadManagedData();
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: status == 'approved'
              ? AppTheme.green
              : Colors.red.shade700,
          content: Text(
            status == 'approved'
                ? 'Đã duyệt hiển thị "${venue.name}".'
                : 'Đã từ chối "${venue.name}".',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  void _confirmDeleteVenue(Venue venue) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Ẩn / Ngưng hoạt động sân?'),
          content: Text(
            'Bạn có chắc muốn tạm ngưng "${venue.name}" khỏi danh sách đặt sân?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await _venueRepo.deleteVenue(venue.id);
                } catch (e) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
                  return;
                }
                await _loadManagedData();
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
              },
              child: const Text('Tạm ngưng'),
            ),
          ],
        );
      },
    );
  }

  void _showPromotionDialog([Promotion? existing]) {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final percentCtrl = TextEditingController(
      text: (existing?.discountPercent ?? 15).toString(),
    );
    final maxDiscCtrl = TextEditingController(
      text: (existing?.maxDiscount ?? 50000).toString(),
    );
    final minOrderCtrl = TextEditingController(
      text: (existing?.minOrder ?? 150000).toString(),
    );
    final remainingDays = existing != null
        ? existing.expiryDate.difference(DateTime.now()).inDays.clamp(1, 365)
        : 30;
    final daysCtrl = TextEditingController(text: remainingDays.toString());
    final usesCtrl = TextEditingController(
      text: (existing?.perUser ?? 1).toString(),
    );
    String audience = existing?.audience ?? 'selected';

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Widget field(
              TextEditingController c,
              String label, {
              bool number = false,
              bool caps = false,
              bool readOnly = false,
            }) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: c,
                  readOnly: readOnly,
                  keyboardType: number ? TextInputType.number : null,
                  textCapitalization: caps
                      ? TextCapitalization.characters
                      : TextCapitalization.none,
                  decoration: InputDecoration(labelText: label),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              title: Text(
                existing == null ? 'Tạo mã ưu đãi mới' : 'Chỉnh sửa mã ưu đãi',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    field(codeCtrl, 'Mã code (VD: GIAM15) *', caps: true, readOnly: existing != null),
                    field(titleCtrl, 'Tiêu đề ưu đãi *'),
                    field(descCtrl, 'Mô tả chi tiết'),
                    field(percentCtrl, 'Phần trăm giảm (%) *', number: true),
                    field(maxDiscCtrl, 'Giảm tối đa (VNĐ) *', number: true),
                    field(minOrderCtrl, 'Tiền thuê sân tối thiểu (VNĐ)', number: true),
                    field(daysCtrl, 'Hiệu lực (số ngày từ hôm nay) *', number: true),
                    field(usesCtrl, 'Số lần mỗi khách được dùng *', number: true),
                    DropdownButtonFormField<String>(
                      initialValue: audience,
                      decoration: const InputDecoration(labelText: 'Đối tượng nhận mã'),
                      items: const [
                        DropdownMenuItem(value: 'selected', child: Text('Chỉ khách được cấp')),
                        DropdownMenuItem(value: 'all', child: Text('Tất cả khách')),
                      ],
                      onChanged: (v) => setDialogState(() => audience = v ?? 'selected'),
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
                    final code = codeCtrl.text.trim().toUpperCase();
                    final title = titleCtrl.text.trim();
                    final pct = int.tryParse(percentCtrl.text.trim()) ?? 0;
                    final maxD = int.tryParse(maxDiscCtrl.text.trim()) ?? 0;
                    final minO = int.tryParse(minOrderCtrl.text.trim()) ?? 0;
                    final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
                    final uses = int.tryParse(usesCtrl.text.trim()) ?? 0;

                    if (code.isEmpty || title.isEmpty || pct <= 0 || pct > 100 || maxD < 1000 || days <= 0 || uses <= 0) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập đầy đủ thông tin mã ưu đãi hợp lệ.'),
                        ),
                      );
                      return;
                    }

                    try {
                      await _promoRepo.savePromotion(
                        code: code,
                        title: title,
                        description: descCtrl.text.trim().isEmpty
                            ? 'Áp dụng cho tất cả các cụm sân trên hệ thống.'
                            : descCtrl.text.trim(),
                        percent: pct,
                        maxDiscount: maxD,
                        minOrder: minO,
                        expires: DateTime.now().add(Duration(days: days)),
                        audience: audience,
                        perUser: uses,
                      );
                    } catch (e) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text(errorText(e))),
                        );
                      }
                      return;
                    }
                    await _loadManagedData();
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Lưu mã'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showGrantDialog(Promotion promo) {
    final emailCtrl = TextEditingController();
    final usesCtrl = TextEditingController(text: promo.perUser.toString());
    final emails = _users
        .map((u) => (u['email'] as String? ?? '').trim())
        .where((e) => e.isNotEmpty)
        .toList();

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Cấp mã ${promo.code} cho khách'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (emails.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Chọn nhanh tài khoản đã đăng ký',
                    ),
                    items: emails
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) emailCtrl.text = val;
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email khách *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: usesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Số lần được dùng *'),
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
                final email = emailCtrl.text.trim();
                final uses = int.tryParse(usesCtrl.text.trim()) ?? 0;
                if (email.isEmpty || uses <= 0) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Nhập email và số lượt hợp lệ.')),
                  );
                  return;
                }
                try {
                  await _promoRepo.grant(promo.code, email, uses);
                } catch (e) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(errorText(e))),
                    );
                  }
                  return;
                }
                await _loadManagedData();
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.green,
                      content: Text('Đã cấp mã ${promo.code} cho $email.'),
                    ),
                  );
                }
              },
              child: const Text('Cấp mã'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _toggleOwnerRole(Map<String, dynamic> user) async {
    final messenger = ScaffoldMessenger.of(context);
    final currentRole = user['role'] as String? ?? 'customer';
    final nextRole = currentRole == 'owner' ? 'customer' : 'owner';
    try {
      await bookingRequest('set_role', {'userId': user['id'], 'role': nextRole});
      await _loadManagedData();
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.green,
          content: Text(
            nextRole == 'owner'
                ? 'Đã cấp quyền Chủ sân cho ${user['email']}.'
                : 'Đã chuyển ${user['email']} về Khách hàng.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canManage) {
      return const Scaffold(
        body: Center(child: Text('Tài khoản này không có quyền quản lý.')),
      );
    }

    final tabs = widget.isAdmin
        ? const [
            Tab(text: 'Duyệt đơn'),
            Tab(text: 'Quản lý sân'),
            Tab(text: 'Mã ưu đãi'),
            Tab(text: 'Người dùng'),
          ]
        : const [
            Tab(text: 'Duyệt đơn'),
            Tab(text: 'Sân của tôi'),
          ];

    final views = widget.isAdmin
        ? [_buildBookingsTab(), _buildVenuesTab(), _buildPromotionsTab(), _buildUsersTab()]
        : [_buildBookingsTab(), _buildVenuesTab()];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          backgroundColor: AppTheme.background,
          title: Text(
            widget.isAdmin ? 'Quản trị hệ thống (Admin)' : 'Kênh Đối tác Chủ sân',
            style: const TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
          ),
          bottom: TabBar(
            isScrollable: widget.isAdmin,
            tabAlignment: widget.isAdmin ? TabAlignment.start : TabAlignment.fill,
            labelColor: AppTheme.green,
            unselectedLabelColor: AppTheme.muted,
            indicatorColor: AppTheme.green,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            tabs: tabs,
          ),
        ),
        body: TabBarView(children: views),
      ),
    );
  }

  Widget _buildBookingsTab() {
    final bookings = filteredBookings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.navy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.isAdmin
                              ? 'THỐNG KÊ ĐƠN TOÀN HỆ THỐNG'
                              : 'THỐNG KÊ ĐƠN SÂN CỦA BẠN',
                          style: const TextStyle(
                            color: Color(0xFF8FD5A9),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(
                          'Tổng: ${_allBookings.length} đơn',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _statItem('Chờ duyệt', pendingCount.toString(), const Color(0xFFFFD166)),
                        _statItem('Đã duyệt', approvedCount.toString(), const Color(0xFF8FD5A9)),
                        _statItem('Đã hủy', cancelledCount.toString(), const Color(0xFFFF8A80)),
                      ],
                    ),
                    const Divider(height: 22, color: Colors.white24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Doanh thu đã xác nhận:',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        Text(
                          _formatPrice(approvedRevenue),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('Chờ xác nhận ($pendingCount)', 'Chờ xác nhận'),
                    const SizedBox(width: 8),
                    _filterChip('Tất cả (${_allBookings.length})', 'Tất cả'),
                    const SizedBox(width: 8),
                    _filterChip('Đã xác nhận ($approvedCount)', 'Đã xác nhận'),
                    const SizedBox(width: 8),
                    _filterChip('Đã hủy ($cancelledCount)', 'Đã hủy'),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_bookingsError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _bookingsError!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                  ),
                ),
                TextButton(onPressed: _reloadBookings, child: const Text('Thử lại')),
              ],
            ),
          ),
        Expanded(
          child: _bookingsLoading && _allBookings.isEmpty
              ? const Center(child: CircularProgressIndicator(color: AppTheme.green))
              : bookings.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: bookings.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) => _adminBookingCard(bookings[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildVenuesTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => _showVenueDialog(),
            icon: const Icon(Icons.add),
            label: Text(
              widget.isAdmin
                  ? 'Thêm cụm sân thể thao mới'
                  : 'Đăng ký cụm sân mới (Chờ duyệt)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_venues.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Text(
              widget.isAdmin
                  ? 'Chưa có cụm sân nào trên hệ thống.'
                  : 'Bạn chưa quản lý cụm sân nào. Bấm nút phía trên để đăng ký sân mới.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ),
        for (final venue in _venues)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VenueImage(
                      venue: venue,
                      width: 64,
                      height: 64,
                      borderRadius: BorderRadius.circular(12),
                      iconSize: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  venue.name,
                                  style: const TextStyle(
                                    color: AppTheme.navy,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              _approvalBadge(venue),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${venue.sport} · ${venue.courtType} · ${venue.courtCount} sân',
                            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            venue.address,
                            style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                          ),
                          if (venue.ownerEmail.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Chủ sân: ${venue.ownerEmail}',
                              style: const TextStyle(
                                color: AppTheme.navy,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (venue.isApproved) ...[
                      Switch(
                        value: venue.active,
                        activeTrackColor: AppTheme.green,
                        onChanged: (val) async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await _venueRepo.toggleVenueActive(venue.id, val);
                            await _loadManagedData();
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(errorText(e))),
                            );
                          }
                        },
                      ),
                      Text(
                        venue.active ? 'Đang mở' : 'Tạm ngưng',
                        style: TextStyle(
                          color: venue.active ? AppTheme.green : AppTheme.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (widget.isAdmin && venue.isPending) ...[
                      TextButton(
                        onPressed: () => _approveVenue(venue, 'rejected'),
                        style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
                        child: const Text('Từ chối'),
                      ),
                      FilledButton(
                        onPressed: () => _approveVenue(venue, 'approved'),
                        style: FilledButton.styleFrom(backgroundColor: AppTheme.green),
                        child: const Text('Duyệt sân'),
                      ),
                    ] else ...[
                      IconButton(
                        tooltip: 'Sửa thông tin sân',
                        onPressed: () => _showVenueDialog(venue),
                        icon: const Icon(Icons.edit_outlined, color: AppTheme.navy),
                      ),
                      IconButton(
                        tooltip: 'Tạm ngưng sân',
                        onPressed: () => _confirmDeleteVenue(venue),
                        icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _approvalBadge(Venue venue) {
    Color bg = const Color(0xFFE5EFE6);
    Color fg = AppTheme.green;
    if (venue.isPending) {
      bg = const Color(0xFFFFF3D9);
      fg = const Color(0xFF91610A);
    } else if (venue.isRejected) {
      bg = const Color(0xFFFCE8E6);
      fg = Colors.red.shade800;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(
        venue.approvalLabel,
        style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _buildPromotionsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => _showPromotionDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Tạo mã ưu đãi mới', style: TextStyle(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final promo in _promotions)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: promo.isActive
                            ? const Color(0xFFE5EFE6)
                            : const Color(0xFFF1F3F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        promo.code,
                        style: TextStyle(
                          color: promo.isActive ? AppTheme.green : AppTheme.muted,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Chỉnh sửa mã ưu đãi',
                      onPressed: () => _showPromotionDialog(promo),
                      icon: const Icon(Icons.edit_outlined, color: AppTheme.navy),
                    ),
                    IconButton(
                      tooltip: 'Cấp mã cho khách theo email',
                      onPressed: () => _showGrantDialog(promo),
                      icon: const Icon(Icons.person_add_alt_1_outlined, color: AppTheme.green),
                    ),
                    Switch(
                      value: promo.isActive,
                      activeTrackColor: AppTheme.green,
                      onChanged: (val) async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await _promoRepo.toggleActive(promo.code, val);
                        } catch (e) {
                          messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
                          return;
                        }
                        await _loadManagedData();
                      },
                    ),
                    IconButton(
                      tooltip: 'Xóa mã ưu đãi',
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await _promoRepo.deletePromotion(promo.code);
                        } catch (e) {
                          messenger.showSnackBar(SnackBar(content: Text(errorText(e))));
                          return;
                        }
                        await _loadManagedData();
                      },
                      icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  promo.title,
                  style: const TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Giảm ${promo.discountPercent}% (tối đa ${_formatPrice(promo.maxDiscount)}) · Đơn từ ${_formatPrice(promo.minOrder)} · HSD: ${promo.formattedExpiry}',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  '${promo.audience == 'all' ? 'Tất cả khách' : 'Khách được cấp'} · ${promo.perUser} lượt/khách · ${promo.granted} khách nhận · ${promo.usedTotal} lượt đã dùng',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildUsersTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        const Text(
          'Cấp quyền Đối tác Chủ sân trực tiếp cho tài khoản đã đăng nhập app (không cần chỉnh sửa Firebase).',
          style: TextStyle(color: AppTheme.muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        for (final user in _users)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE7EBE5)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFEAF2EB),
                  child: Icon(
                    user['role'] == 'admin'
                        ? Icons.admin_panel_settings
                        : (user['role'] == 'owner' ? Icons.storefront : Icons.person_outline),
                    color: AppTheme.green,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['email'] as String? ?? '',
                        style: const TextStyle(
                          color: AppTheme.navy,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user['role'] == 'admin'
                            ? 'Quản trị viên hệ thống'
                            : (user['role'] == 'owner'
                                  ? 'Chủ sân · ${user['venueCount'] ?? 0} cụm sân'
                                  : 'Khách hàng'),
                        style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (user['role'] != 'admin')
                  OutlinedButton(
                    onPressed: () => _toggleOwnerRole(user),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: user['role'] == 'owner'
                          ? Colors.red.shade700
                          : AppTheme.green,
                      side: BorderSide(
                        color: user['role'] == 'owner'
                            ? Colors.red.shade200
                            : AppTheme.green,
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(
                      user['role'] == 'owner' ? 'Hạ quyền' : 'Cấp Chủ sân',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _filterChip(String displayLabel, String value) {
    final isSelected = selectedFilter == value;
    return ChoiceChip(
      label: Text(displayLabel),
      selected: isSelected,
      onSelected: (_) => setState(() => selectedFilter = value),
      selectedColor: AppTheme.green,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : AppTheme.navy,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      side: BorderSide(color: isSelected ? AppTheme.green : const Color(0xFFE2E8E1)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _adminBookingCard(Booking booking) {
    final isPending = booking.status == 'Chờ xác nhận';
    final isApproved = booking.status == 'Đã xác nhận';
    final isCancelled = booking.status == 'Đã hủy';

    Color badgeBg = const Color(0xFFFFF3D9);
    Color badgeText = const Color(0xFF91610A);
    if (isApproved) {
      badgeBg = const Color(0xFFE5EFE6);
      badgeText = AppTheme.green;
    } else if (isCancelled) {
      badgeBg = const Color(0xFFFCE8E6);
      badgeText = Colors.red.shade800;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7EBE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.venue.name,
                      style: const TextStyle(color: AppTheme.navy, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Mã đơn: ${booking.id}',
                      style: const TextStyle(color: AppTheme.muted, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(9)),
                child: Text(
                  booking.status,
                  style: TextStyle(color: badgeText, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: Color(0xFFE7EBE5), height: 1),
          ),
          if (booking.customerEmail.isNotEmpty) ...[
            _detailRow(Icons.person_outline, 'Khách đặt', booking.customerEmail),
            const SizedBox(height: 10),
          ],
          _detailRow(Icons.calendar_today_outlined, 'Ngày chơi', booking.formattedDate),
          const SizedBox(height: 10),
          _detailRow(Icons.access_time, 'Khung giờ', '${booking.startTime} - ${booking.endTime} (${booking.durationHours} giờ)'),
          const SizedBox(height: 10),
          _detailRow(Icons.sports, 'Loại sân', '${booking.venue.sport} · ${booking.venue.courtType}'),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Tổng thanh toán', style: TextStyle(color: AppTheme.muted, fontSize: 13)),
              Text(
                booking.formattedPrice,
                style: const TextStyle(color: AppTheme.green, fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          Text('Sân ${booking.court} · ${booking.paymentLabel}'),
          if (booking.services.isNotEmpty)
            Text('Dịch vụ: ${booking.services.keys.join(', ')}'),
          if (isPending) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () => _rejectBooking(booking),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade200),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Từ chối', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: () => _approveBooking(booking),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Duyệt đặt sân', style: TextStyle(fontWeight: FontWeight.w700)),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (isApproved) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton(
                onPressed: () => _rejectBooking(booking),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Hủy đơn đã duyệt', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.green),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 12))),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(color: AppTheme.navy, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFFE7EFE8),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.fact_check_outlined, size: 36, color: AppTheme.green),
            ),
            const SizedBox(height: 18),
            const Text(
              'Không có đơn đặt sân nào',
              style: TextStyle(color: AppTheme.navy, fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Hiện chưa có đơn đặt sân nào thuộc trạng thái "$selectedFilter".',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}