import 'package:flutter/material.dart';

import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import 'promotion_model.dart';
import 'promotion_repository.dart';

class PromotionsScreen extends StatefulWidget {
  const PromotionsScreen({super.key});

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  final _repository = PromotionRepository();
  List<Promotion> _promotions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPromotions();
  }

  Future<void> _loadPromotions() async {
    try {
      final data = await _repository.getPromotions();
      data.sort((a, b) {
        final ua = a.unusableReason(a.minOrder) == null ? 0 : 1;
        final ub = b.unusableReason(b.minOrder) == null ? 0 : 1;
        return ua != ub ? ua - ub : a.expiryDate.compareTo(b.expiryDate);
      });
      if (!mounted) return;
      setState(() {
        _promotions = data;
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _isLoading = false;
      });
    }
  }

  void _choose(Promotion promo) {
    PromotionRepository.preferredCode = promo.code;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.green,
        content: Text(
          'Đã chọn mã ${promo.code}. Mã sẽ tự áp dụng và trừ tiền ở bước thanh toán.',
        ),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Ưu đãi dành cho bạn',
          style: TextStyle(color: AppTheme.navy, fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.green))
          : RefreshIndicator(
              color: AppTheme.green,
              onRefresh: _loadPromotions,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
                children: [
                  if (_error != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Colors.red.shade700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _loadPromotions,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  if (_promotions.isEmpty && _error == null) _emptyState(),
                  for (final promo in _promotions) ...[
                    _promoCard(promo),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _promoCard(Promotion promo) {
    final reason = promo.unusableReason(promo.minOrder);
    final isAvailable = reason == null;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: isAvailable ? () => _choose(promo) : null,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: PromotionRepository.preferredCode == promo.code
                  ? AppTheme.green
                  : const Color(0xFFE7EBE5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isAvailable
                          ? const Color(0xFFE5EFE6)
                          : const Color(0xFFF1F3F0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      promo.code,
                      style: TextStyle(
                        color: isAvailable ? AppTheme.green : AppTheme.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    isAvailable
                        ? 'Còn ${promo.remaining} lượt'
                        : (promo.isExpired
                              ? 'Đã hết hạn'
                              : promo.remaining <= 0
                              ? 'Hết lượt'
                              : 'Chưa dùng được'),
                    style: TextStyle(
                      color: isAvailable
                          ? const Color(0xFFD48806)
                          : Colors.red.shade700,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                promo.title,
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Giảm ${promo.discountPercent}% tiền thuê sân, tối đa ${promo.maxDiscount ~/ 1000}k. '
                '${promo.description}',
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              const Divider(color: Color(0xFFE7EBE5)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Đơn tối thiểu: ${promo.minOrder ~/ 1000}k',
                    style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                  ),
                  Text(
                    'HSD: ${promo.formattedExpiry}',
                    style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                  ),
                ],
              ),
              if (isAvailable) ...[
                const SizedBox(height: 10),
                Text(
                  PromotionRepository.preferredCode == promo.code
                      ? 'Đã chọn · sẽ tự áp dụng khi thanh toán'
                      : 'Chạm để dùng mã này cho lần đặt sân tiếp theo',
                  style: const TextStyle(
                    color: AppTheme.green,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Text(
          'Hiện chưa có mã ưu đãi nào dành cho bạn.',
          style: TextStyle(color: AppTheme.muted),
        ),
      ),
    );
  }
}