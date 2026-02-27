class ClientModel {
  final int? id;
  final String name;
  final String address;
  final String phone;
  final int? orderCount;
  final String? sumPrice;

  ClientModel({
    this.id,
    required this.name,
    required this.address,
    required this.phone,
    this.orderCount,
    this.sumPrice,
  });

  factory ClientModel.fromJson(Map<String, dynamic> json) {
    return ClientModel(
      id: json['id'] as int?,
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      sumPrice: json['sumprice']?.toString(),
      orderCount: json['ordercount'] as int?,
    );
  }

  // Nesneyi JSON'a çevirme
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'phone': phone,
      'ordercount': orderCount,
      'sumprice': sumPrice,
    };
  }
}
