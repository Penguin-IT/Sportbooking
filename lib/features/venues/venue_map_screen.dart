import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_permissions.dart';
import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import 'venue_detail_screen.dart';
import 'venue_image.dart';
import 'venue_model.dart';
import 'venue_repository.dart';

class VenuesMapScreen extends StatefulWidget {
  const VenuesMapScreen({super.key, this.initialVenue});

  final Venue? initialVenue;

  @override
  State<VenuesMapScreen> createState() => _VenuesMapScreenState();
}

class _VenuesMapScreenState extends State<VenuesMapScreen> {
  static const _hcmcCenter = LatLng(10.7769, 106.6800);

  final _venueRepo = VenueRepository();
  final _mapController = MapController();

  List<Venue> _venues = [];
  Venue? _selected;
  LatLng? _myLocation;
  String _selectedSport = 'Tất cả';
  bool _loading = true;
  bool _locating = false;
  String? _error;

  final _sports = const [
    'Tất cả',
    'Bóng đá',
    'Cầu lông',
    'Tennis',
    'Bóng rổ',
    'Pickleball',
  ];

  @override
  void initState() {
    super.initState();
    _selected = widget.initialVenue;
    _loadVenues();
    VenueRepository.changes.addListener(_loadVenues);
  }

  @override
  void dispose() {
    VenueRepository.changes.removeListener(_loadVenues);
    super.dispose();
  }

  Future<void> _loadVenues() async {
    try {
      final list = await _venueRepo.getAllVenues(refresh: true);
      if (!mounted) return;
      setState(() {
        _venues = list;
        _error = null;
        _loading = false;
        if (_selected != null) {
          final match = list.where((v) => v.id == _selected!.id);
          _selected = match.isNotEmpty
              ? match.first
              : (list.isNotEmpty ? list.first : null);
        } else if (list.isNotEmpty) {
          _selected = list.first;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _locateMe() async {
    if (_locating) return;

    final granted = await AppPermissions.requestLocation(context);
    if (!granted || !mounted) return;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng bật Dịch vụ vị trí (GPS) trên thiết bị.'),
        ),
      );
      await Geolocator.openLocationSettings();
      return;
    }

    setState(() => _locating = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _myLocation = point);
      _mapController.move(point, 14.5);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa lấy được tọa độ GPS. Hãy kiểm tra vị trí trên thiết bị.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  String? _distanceLabel(Venue venue) {
    if (_myLocation == null) return null;
    final meters = Geolocator.distanceBetween(
      _myLocation!.latitude,
      _myLocation!.longitude,
      venue.latitude,
      venue.longitude,
    );
    if (meters < 1000) return 'Cách bạn ${meters.round()} m';
    return 'Cách bạn ${(meters / 1000).toStringAsFixed(1)} km';
  }

  List<Venue> get _filteredVenues {
    if (_selectedSport == 'Tất cả') return _venues;
    return _venues.where((v) => v.sport == _selectedSport).toList();
  }

  void _focusVenue(Venue venue) {
    setState(() => _selected = venue);
    _mapController.move(LatLng(venue.latitude, venue.longitude), 15);
  }

  Future<void> _openDirections(Venue venue) async {
    final params = <String, String>{
      'api': '1',
      'destination': '${venue.latitude},${venue.longitude}',
    };
    if (_myLocation != null) {
      params['origin'] = '${_myLocation!.latitude},${_myLocation!.longitude}';
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) throw StateError('Không mở được chỉ đường.');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được ứng dụng bản đồ chỉ đường.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final venues = _filteredVenues;
    final initialCenter = widget.initialVenue != null
        ? LatLng(widget.initialVenue!.latitude, widget.initialVenue!.longitude)
        : _hcmcCenter;
    final initialZoom = widget.initialVenue != null ? 15.0 : 12.2;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Bản đồ sân thể thao',
          style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại vị trí sân',
            onPressed: _loadVenues,
            icon: const Icon(Icons.refresh, color: AppTheme.navy),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: initialZoom,
              minZoom: 5,
              maxZoom: 18,
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.sportbooking.app',
              ),
              MarkerLayer(
                markers: [
                  if (_myLocation != null)
                    Marker(
                      point: _myLocation!,
                      width: 44,
                      height: 44,
                      child: const _UserLocationDot(),
                    ),
                  for (final venue in venues)
                    Marker(
                      point: LatLng(venue.latitude, venue.longitude),
                      width: 112,
                      height: 60,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () => _focusVenue(venue),
                        child: _VenuePin(
                          venue: venue,
                          selected: _selected?.id == venue.id,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _sports.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final sport = _sports[index];
                  final active = _selectedSport == sport;
                  return ChoiceChip(
                    label: Text(sport),
                    selected: active,
                    onSelected: (_) {
                      setState(() {
                        _selectedSport = sport;
                        final list = _filteredVenues;
                        if (list.isNotEmpty) {
                          _selected = list.first;
                          _mapController.move(
                            LatLng(list.first.latitude, list.first.longitude),
                            13.5,
                          );
                        } else {
                          _selected = null;
                        }
                      });
                    },
                    selectedColor: AppTheme.green,
                    backgroundColor: Colors.white,
                    elevation: 2,
                    labelStyle: TextStyle(
                      color: active ? Colors.white : AppTheme.navy,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                      color: active ? AppTheme.green : const Color(0xFFE2E8E1),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            right: 14,
            top: 66,
            child: Column(
              children: [
                _zoomButton(Icons.add, () {
                  final cam = _mapController.camera;
                  _mapController.move(cam.center, (cam.zoom + 1).clamp(5, 18));
                }),
                const SizedBox(height: 8),
                _zoomButton(Icons.remove, () {
                  final cam = _mapController.camera;
                  _mapController.move(cam.center, (cam.zoom - 1).clamp(5, 18));
                }),
                const SizedBox(height: 8),
                _zoomButton(
                  Icons.my_location,
                  _locateMe,
                  busy: _locating,
                  highlight: _myLocation != null,
                ),
                const SizedBox(height: 8),
                _zoomButton(Icons.location_city_outlined, () {
                  _mapController.move(_hcmcCenter, 12.2);
                }),
              ],
            ),
          ),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: AppTheme.green),
            ),
          if (_error != null && !_loading)
            Positioned(
              top: 64,
              left: 16,
              right: 68,
              child: Material(
                elevation: 2,
                borderRadius: BorderRadius.circular(12),
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Colors.red.shade800, fontSize: 12),
                  ),
                ),
              ),
            ),
          // Thẻ xem nhanh sân đang chọn
          if (_selected != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: _SelectedVenueCard(
                venue: _selected!,
                distanceText: _distanceLabel(_selected!),
                onDetail: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VenueDetailScreen(venue: _selected!),
                    ),
                  );
                },
                onDirection: () => _openDirections(_selected!),
              ),
            ),
        ],
      ),
    );
  }

  Widget _zoomButton(
    IconData icon,
    VoidCallback onTap, {
    bool busy = false,
    bool highlight = false,
  }) {
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: busy ? null : onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(10),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.green,
                  ),
                )
              : Icon(
                  icon,
                  size: 20,
                  color: highlight ? const Color(0xFF1A73E8) : AppTheme.navy,
                ),
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0x331A73E8),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x661A73E8), width: 1.5),
        ),
        child: Center(
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: const Color(0xFF1A73E8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x44000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VenuePin extends StatelessWidget {
  const _VenuePin({required this.venue, required this.selected});

  final Venue venue;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? AppTheme.navy : AppTheme.green,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(sportIcon(venue.sport), size: 13, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                '${(venue.pricePerHour / 1000).round()}k',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Icon(
          Icons.arrow_drop_down,
          size: 18,
          color: selected ? AppTheme.navy : AppTheme.green,
        ),
      ],
    );
  }
}

class _SelectedVenueCard extends StatelessWidget {
  const _SelectedVenueCard({
    required this.venue,
    required this.onDetail,
    required this.onDirection,
    this.distanceText,
  });

  final Venue venue;
  final String? distanceText;
  final VoidCallback onDetail;
  final VoidCallback onDirection;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(20),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                VenueImage(
                  venue: venue,
                  width: 72,
                  height: 72,
                  borderRadius: BorderRadius.circular(14),
                  iconSize: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        venue.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.navy,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${venue.sport} · ${venue.courtType} · ${venue.courtCount} sân',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        venue.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.muted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Text(
                            '${venue.formattedPrice}/giờ',
                            style: const TextStyle(
                              color: AppTheme.green,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          if (distanceText != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F1FD),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                distanceText!,
                                style: const TextStyle(
                                  color: Color(0xFF1A73E8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDirection,
                    icon: const Icon(Icons.directions_outlined, size: 17),
                    label: const Text('Chỉ đường'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.navy,
                      side: const BorderSide(color: Color(0xFFD5DED6)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onDetail,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.green,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Xem & Đặt sân',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}