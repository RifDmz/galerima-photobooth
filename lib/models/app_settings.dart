class AppSettings {
  const AppSettings({
    this.printerName = '',
    this.printerHost = '',
    this.printerPort = 631,
    this.printerPath = '/ipp/print',
    this.driveFolderId = 'root',
    this.driveFolderName = 'GALERIMA PHOTOBOOTH',
    this.countdownSeconds = 3,
  });

  final String printerName;
  final String printerHost;
  final int printerPort;
  final String printerPath;
  final String driveFolderId;
  final String driveFolderName;
  final int countdownSeconds;

  AppSettings copyWith({
    String? printerName,
    String? printerHost,
    int? printerPort,
    String? printerPath,
    String? driveFolderId,
    String? driveFolderName,
    int? countdownSeconds,
  }) {
    return AppSettings(
      printerName: printerName ?? this.printerName,
      printerHost: printerHost ?? this.printerHost,
      printerPort: printerPort ?? this.printerPort,
      printerPath: printerPath ?? this.printerPath,
      driveFolderId: driveFolderId ?? this.driveFolderId,
      driveFolderName: driveFolderName ?? this.driveFolderName,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
    );
  }
}
