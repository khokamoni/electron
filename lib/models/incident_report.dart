enum IncidentSeverity {
  low,
  medium,
  high,
  critical,
}

enum IncidentCategory {
  voterIntimidation,
  ballotTampering,
  votingMachineFailure,
  unauthorizedPollingOfficial,
  boothCapturing,
  delayedOpening,
  countingIrregularity,
  generalAlert,
}

class IncidentReport {
  final String id;
  final String title;
  final IncidentCategory category;
  final IncidentSeverity severity;
  final String description;
  final String pollingStation;
  final double latitude;
  final double longitude;
  final String reporterId;
  final String reporterName;
  final DateTime timestamp;
  final String tamperSha256;
  final bool hasPhotoEvidence;
  final bool isDispatched;

  IncidentReport({
    required this.id,
    required this.title,
    required this.category,
    required this.severity,
    required this.description,
    required this.pollingStation,
    required this.latitude,
    required this.longitude,
    required this.reporterId,
    required this.reporterName,
    required this.timestamp,
    required this.tamperSha256,
    this.hasPhotoEvidence = false,
    this.isDispatched = false,
  });

  IncidentReport copyWith({
    String? id,
    String? title,
    IncidentCategory? category,
    IncidentSeverity? severity,
    String? description,
    String? pollingStation,
    double? latitude,
    double? longitude,
    String? reporterId,
    String? reporterName,
    DateTime? timestamp,
    String? tamperSha256,
    bool? hasPhotoEvidence,
    bool? isDispatched,
  }) {
    return IncidentReport(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      severity: severity ?? this.severity,
      description: description ?? this.description,
      pollingStation: pollingStation ?? this.pollingStation,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      reporterId: reporterId ?? this.reporterId,
      reporterName: reporterName ?? this.reporterName,
      timestamp: timestamp ?? this.timestamp,
      tamperSha256: tamperSha256 ?? this.tamperSha256,
      hasPhotoEvidence: hasPhotoEvidence ?? this.hasPhotoEvidence,
      isDispatched: isDispatched ?? this.isDispatched,
    );
  }
}
