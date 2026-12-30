class SessionRecord {
  SessionRecord({
    required this.id,
    required this.directory,
    required this.startedAt,
    this.completedAt,
    this.printStatus = 'pending',
    this.uploadStatus = 'pending',
    this.driveFolderId,
  });

  final String id;
  final String directory;
  final DateTime startedAt;
  DateTime? completedAt;
  String printStatus;
  String uploadStatus;
  String? driveFolderId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'directory': directory,
        'startedAt': startedAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'printStatus': printStatus,
        'uploadStatus': uploadStatus,
        'driveFolderId': driveFolderId,
      };

  factory SessionRecord.fromJson(Map<String, dynamic> json) => SessionRecord(
        id: json['id'] as String,
        directory: json['directory'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        completedAt: json['completedAt'] == null
            ? null
            : DateTime.parse(json['completedAt'] as String),
        printStatus: json['printStatus'] as String? ?? 'pending',
        uploadStatus: json['uploadStatus'] as String? ?? 'pending',
        driveFolderId: json['driveFolderId'] as String?,
      );
}
