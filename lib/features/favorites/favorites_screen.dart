import 'package:flutter/material.dart';
import 'package:sport_booking/features/venues/venue_image.dart';

import '../../core/theme/app_theme.dart';
import '../venues/venue_model.dart';
import '../venues/venue_detail_screen.dart';
import 'favorites_store.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: FavoritesStore.changes,
      builder: (context, version, child) {
        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            backgroundColor: AppTheme.background,
            title: const Text(
              'Sân yêu thích',
              style: TextStyle(
                color: AppTheme.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          body: FutureBuilder<List<Venue>>(
            future: FavoritesStore.getFavorites(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppTheme.green),
                );
              }
              final venues = snapshot.data ?? [];

              if (venues.isEmpty) {
                return _emptyState();
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: venues.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final venue = venues[index];
                  return _favoriteCard(venue);
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _favoriteCard(Venue venue) {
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
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE7EBE5)),
          ),
          child: Row(
            children: [
             VenueImage(
  venue: venue,
  width: 62,
  height: 62,
  borderRadius: BorderRadius.circular(16),
  iconSize: 28,
),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      venue.name,
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      venue.address,
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 11,
                      ),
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
              IconButton(
                tooltip: 'Bỏ yêu thích',
                onPressed: () async {
                  await FavoritesStore.toggle(venue);
                  setState(() {});
                },
                icon: const Icon(Icons.favorite, color: Colors.redAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.favorite_border, size: 64, color: AppTheme.green),
            SizedBox(height: 18),
            Text(
              'Chưa có sân yêu thích',
              style: TextStyle(
                color: AppTheme.navy,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Thêm những sân bạn thích để dễ dàng tìm lại sau này.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

