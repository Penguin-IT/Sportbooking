class UserAddress {
  final String id;
  final String title;
  final String fullAddress;
  final bool isDefault;

  const UserAddress({
    required this.id,
    required this.title,
    required this.fullAddress,
    this.isDefault = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'fullAddress': fullAddress,
      'isDefault': isDefault ? 1 : 0,
    };
  }

  factory UserAddress.fromMap(Map<String, dynamic> map) {
    return UserAddress(
      id: map['id'] as String,
      title: map['title'] as String,
      fullAddress: map['fullAddress'] as String,
      isDefault: (map['isDefault'] as int) == 1,
    );
  }
}