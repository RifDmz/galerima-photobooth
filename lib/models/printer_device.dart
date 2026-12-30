class PrinterDevice {
  const PrinterDevice({
    required this.name,
    required this.host,
    required this.port,
    required this.path,
    this.model,
  });

  final String name;
  final String host;
  final int port;
  final String path;
  final String? model;

  String get endpoint => '$host:$port$path';
}
