import 'package:flutter/material.dart';

import '../venues/venue_model.dart';
import 'booking_confirmation_screen.dart';
import 'booking_model.dart';
import 'booking_options.dart';
import 'booking_store.dart';
import '../../core/session_api.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.venue, this.original});
  final Venue venue;
  final Booking? original;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late DateTime day;
  late int court, duration;
  int? selected;
  final serviceQty = <String, int>{};
  late Future<List<String>> occupied;
  bool saving = false;
  bool get moving => widget.original != null;

  @override
  void initState() {
    super.initState();
    final old = widget.original;
    day = DateUtils.dateOnly(old?.date ?? DateTime.now());
    court = old?.court ?? 1;
    duration = old?.durationHours ?? 1;
    serviceQty.clear();
    _refresh();
    BookingStore.changes.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(_refresh);
  }

  @override
  void dispose() {
    BookingStore.changes.removeListener(_changed);
    super.dispose();
  }

  void _refresh() {
    selected = null;
    occupied = BookingStore.getBookedHoursForDate(
      venueId: widget.venue.id,
      court: court,
      date: day,
      except: widget.original?.id ?? '',
    );
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final end = DateTime(today.year, today.month, today.day + 90);
    final result = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: end,
      initialDate: day.isBefore(today) || day.isAfter(end) ? today : day,
    );
    if (mounted && result != null) {
      setState(() {
        day = result;
        _refresh();
      });
    }
  }

  Future<void> _submit() async {
    final hour = selected;
    if (saving || hour == null) return;
    if (!moving) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BookingConfirmationScreen(
            venue: widget.venue,
            selectedDate: day,
            selectedTime: hourText(hour),
            durationHours: duration,
            court: court,
            services: {
  for (final e in serviceQty.entries)
    if (e.value > 0)
      (e.value == 1 ? e.key : '${e.key} x${e.value}'): extras[e.key]! * e.value,
},
          ),
        ),
      );
      if (mounted) setState(_refresh);
      return;
    }
    setState(() => saving = true);
    try {
      await BookingStore.reschedule(widget.original!, court, day, hour);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Đã cập nhật lịch chơi.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorText(e))));
        setState(_refresh);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final old = widget.original;
    final total =
        old?.totalPrice ??
        widget.venue.pricePerHour * duration +
            serviceQty.entries.fold<int>(
  0,
  (sum, e) => sum + extras[e.key]! * e.value,
);
    return Scaffold(
      appBar: AppBar(title: Text(moving ? 'Đổi lịch' : 'Đặt sân')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.venue.name,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(widget.venue.address),
          const SizedBox(height: 16),
          Text(
            'Chọn sân tại ${widget.venue.name}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),

          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 520 ? 3 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              final colors = Theme.of(context).colorScheme;

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (int n = 1; n <= widget.venue.courtCount; n++)
                    SizedBox(
                      width: width,
                      child: Semantics(
                        selected: court == n,
                        button: true,
                        label: 'Sân $n, ${widget.venue.courtType}',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            if (court == n) return;
                            setState(() {
                              court = n;
                              _refresh();
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: court == n
                                  ? colors.primaryContainer
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: court == n
                                    ? colors.primary
                                    : colors.outlineVariant,
                                width: court == n ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Icon(
                                      Icons.stadium_outlined,
                                      color: colors.primary,
                                    ),
                                    if (court == n)
                                      Icon(
                                        Icons.check_circle,
                                        color: colors.primary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Sân ${n.toString().padLeft(2, '0')}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(widget.venue.courtType),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_month),
            title: Text('Ngày chơi  ${day.day}/${day.month}/${day.year}'),
            onTap: _pickDate,
          ),
          Text('Thời lượng · ${dong(widget.venue.pricePerHour)}/giờ'),
          Wrap(
            spacing: 8,
            children: [
              for (int n = 1; n <= 4; n++)
                ChoiceChip(
                  label: Text('$n giờ'),
                  selected: duration == n,
                  onSelected: moving
                      ? null
                      : (_) => setState(() {
                          duration = n;
                          selected = null;
                        }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Giờ bắt đầu'),
          FutureBuilder<List<String>>(
            future: occupied,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }

              if (snap.hasError) {
                return TextButton(
                  onPressed: _changed,
                  child: const Text('Tải lịch chưa thành công · Thử lại'),
                );
              }
              final busy = snap.requireData.toSet();
              return Wrap(
                spacing: 8,
                children: [
                  for (final h in startHours)
                    ChoiceChip(
                      label: Text(hourText(h)),
                      selected: selected == h,
                      onSelected:
                          allowedSlot(day, h, duration) &&
                              !List.generate(
                                duration,
                                (i) => hourText(h + i),
                              ).any(busy.contains)
                          ? (_) => setState(() => selected = h)
                          : null,
                    ),
                ],
              );
            },
          ),
          const Divider(),
          const Text('Dịch vụ đi kèm'),
          if (moving)
            Text(
              widget.original!.services.isEmpty
                  ? 'Không có dịch vụ'
                  : widget.original!.services.keys.join(', '),
            )
          else
            for (final entry in extras.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.key),
                subtitle: Text(dong(entry.value)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: (serviceQty[entry.key] ?? 0) > 0
                          ? () => setState(() {
                                final next = (serviceQty[entry.key] ?? 0) - 1;
                                if (next <= 0) {
                                  serviceQty.remove(entry.key);
                                } else {
                                  serviceQty[entry.key] = next;
                                }
                              })
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    SizedBox(
                      width: 24,
                      child: Text(
                        '${serviceQty[entry.key] ?? 0}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: (serviceQty[entry.key] ?? 0) < 20
                          ? () => setState(() {
                                serviceQty[entry.key] =
                                    (serviceQty[entry.key] ?? 0) + 1;
                              })
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
          const Divider(),
          Text(
            'Sân $court · $duration giờ · ${dong(total)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          const Text(bookingRules),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: saving || selected == null ? null : _submit,
            child: Text(moving ? 'Lưu lịch mới' : 'Tiếp tục'),
          ),
        ],
      ),
    );
  }
}
