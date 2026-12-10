import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'address_model.dart';
import 'profile_repository.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  final _repository = ProfileRepository();
  List<UserAddress> _addresses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    final data = await _repository.getAddresses();
    if (!mounted) return;
    setState(() {
      _addresses = data;
      _isLoading = false;
    });
  }

  void _showAddressDialog([UserAddress? existing]) {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final addressController = TextEditingController(text: existing?.fullAddress ?? '');
    bool isDefault = existing?.isDefault ?? (_addresses.isEmpty);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              title: Text(existing == null ? 'Thêm địa chỉ' : 'Sửa địa chỉ'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Tên gợi nhớ (ví dụ: Nhà, Công ty)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: addressController,
                      decoration: const InputDecoration(labelText: 'Địa chỉ chi tiết'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Checkbox(
                          value: isDefault,
                          activeColor: AppTheme.green,
                          onChanged: (val) {
                            setDialogState(() => isDefault = val ?? false);
                          },
                        ),
                        const Text('Đặt làm mặc định'),
                      ],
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
                    final t = titleController.text.trim();
                    final a = addressController.text.trim();
                    if (t.isEmpty || a.isEmpty) return;

                    final newAddr = UserAddress(
                      id: existing?.id ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
                      title: t,
                      fullAddress: a,
                      isDefault: isDefault,
                    );

                    await _repository.saveAddress(newAddr);
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    _loadAddresses();
                  },
                  child: const Text('Lưu'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        title: const Text(
          'Địa chỉ của tôi',
          style: TextStyle(
            color: AppTheme.navy,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.green,
        onPressed: () => _showAddressDialog(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.green))
          : _addresses.isEmpty
              ? _emptyState()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 80),
                  itemCount: _addresses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final addr = _addresses[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE7EBE5)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      addr.title,
                                      style: const TextStyle(
                                        color: AppTheme.navy,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    if (addr.isDefault) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE5EFE6),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'Mặc định',
                                          style: TextStyle(
                                            color: AppTheme.green,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  addr.fullAddress,
                                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 20, color: AppTheme.navy),
                            onPressed: () => _showAddressDialog(addr),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                            onPressed: () async {
                              await _repository.deleteAddress(addr.id);
                              _loadAddresses();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _emptyState() {
    return const Center(
      child: Text('Chưa có địa chỉ nào được lưu.', style: TextStyle(color: AppTheme.muted)),
    );
  }
}