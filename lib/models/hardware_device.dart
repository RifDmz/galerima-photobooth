class HardwareDevice {
  const HardwareDevice({
    required this.id,
    required this.name,
    this.vendorId,
    this.productId,
    this.hasPermission = false,
    this.isConnected = false,
  });

  final String id;
  final String name;
  final int? vendorId;
  final int? productId;
  final bool hasPermission;
  final bool isConnected;

  factory HardwareDevice.fromMap(Map<dynamic, dynamic> map) {
    return HardwareDevice(
      id: '${map['id'] ?? ''}',
      name: '${map['name'] ?? 'Unknown device'}',
      vendorId: map['vendorId'] as int?,
      productId: map['productId'] as int?,
      hasPermission: map['hasPermission'] == true,
      isConnected: map['isConnected'] == true,
    );
  }
}
