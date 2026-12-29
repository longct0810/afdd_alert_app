enum Module {
  aerial('Trung thế nổi'),
  underground('Trung thế ngầm'),
  station('Trạm thông minh'),
  balance('Cân pha, cân tải'),
  meter('Đo đếm AMI/AMR'),
  safety('An toàn điện');

  final String title;
  const Module(this.title);
}

enum Grant { acknowledge, assign, resolve, request, approve, execute }

enum Stage {
  open('Chờ xác minh'),
  accepted('Đã tiếp nhận'),
  assigned('Đang xử lý'),
  verified('Đã xác minh'),
  closed('Đã đóng');

  final String label;
  const Stage(this.label);
}

class Trend {
  final String title, unit;
  final List<String> labels;
  final List<num> values;
  const Trend(this.title, this.unit, this.labels, this.values);
  bool get usable =>
      values.length >= 2 &&
      values.length == labels.length &&
      values.every((v) => v.isFinite);
}

class Asset {
  final List<Trend> trends;
  final String id, name, source, status;
  final Module module;
  final Map<String, String> readings;
  final List<int> series;
  final String? command;
  const Asset(this.id, this.name, this.module, this.source, this.status,
      this.readings, this.series,
      {this.command, this.trends = const []});
}

class Site {
  final String id, title, updated;
  final Map<Module, Set<Grant>> access;
  final List<Asset> assets;
  final List<Incident> events;
  final Map<String, String> reports;
  final Map<String, String> summary;
  final int? alertCount;
  const Site(this.id, this.title, this.updated, this.access, this.assets,
      this.events, this.reports,
      {this.summary = const {}, this.alertCount});
  Iterable<Asset> devices(Module m) =>
      assets.where((a) => a.module == m && access.containsKey(m));
  Asset asset(String id) => assets.firstWhere((a) => a.id == id);
  bool allows(Asset a, Grant g) => access[a.module]?.contains(g) ?? false;
}

class IncidentHistoryEvent {
  final String actorId, action, note;
  final DateTime createdAt;
  const IncidentHistoryEvent({
    required this.actorId,
    required this.action,
    required this.note,
    required this.createdAt,
  });

  factory IncidentHistoryEvent.fromJson(Map<String, dynamic> json) {
    final actorId = json['actorId'];
    final action = json['action'];
    final note = json['note'];
    final time = json['createdAt'];
    final createdAt = time is String ? DateTime.tryParse(time) : null;
    if (actorId is! String ||
        action is! String ||
        note is! String ||
        createdAt == null) {
      throw const FormatException('Nhật ký phiếu xử lý không hợp lệ.');
    }
    return IncidentHistoryEvent(
        actorId: actorId, action: action, note: note, createdAt: createdAt);
  }
}

String incidentTime(String value) {
  final date = value.contains('T') ? DateTime.tryParse(value)?.toLocal() : null;
  if (date == null) return value;
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(date.day)}/${pad(date.month)}/${date.year} '
      '${pad(date.hour)}:${pad(date.minute)}';
}

class Incident {
  final String id, device, title, time, detail;
  final bool urgent;
  final Stage stage;
  final List<String> history;
  final List<IncidentHistoryEvent> historyEvents;
  final DateTime? updatedAt;
  final String? assignee, sourceAlertKey;
  final int version;
  const Incident(this.id, this.device, this.title, this.time, this.detail,
      {this.urgent = false,
      this.stage = Stage.open,
      this.history = const [],
      this.historyEvents = const [],
      this.updatedAt,
      this.assignee,
      this.sourceAlertKey,
      this.version = 1});
  Incident advance(String note, {String? assignee}) =>
      Incident(id, device, title, time, detail,
          urgent: urgent,
          stage: Stage.values[stage.index + 1],
          history: [...history, note],
          assignee: assignee ?? this.assignee,
          sourceAlertKey: sourceAlertKey,
          version: version + 1);
  factory Incident.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final device = json['device'];
    final title = json['title'];
    final time = json['time'];
    final detail = json['detail'];
    final stage = json['stage'];
    final version = json['version'];
    final history = json['history'];
    final rawEvents = json['historyEvents'];
    final rawUpdated = json['updatedAt'];
    final updatedAt =
        rawUpdated is String ? DateTime.tryParse(rawUpdated) : null;
    if (id is! String ||
        device is! String ||
        title is! String ||
        time is! String ||
        detail is! String ||
        stage is! String ||
        version is! int ||
        history is! List ||
        history.any((entry) => entry is! String) ||
        version < 1 ||
        id.isEmpty ||
        device.isEmpty ||
        !Stage.values.any((value) => value.name == stage) ||
        (rawEvents != null && rawEvents is! List) ||
        (rawUpdated != null && updatedAt == null)) {
      throw const FormatException('Dữ liệu phiếu xử lý không hợp lệ.');
    }
    return Incident(
      id,
      device,
      title,
      time,
      detail,
      urgent: json['urgent'] == true,
      stage: Stage.values.byName(stage),
      history: List<String>.from(history),
      updatedAt: updatedAt,
      historyEvents: rawEvents == null
          ? const []
          : (rawEvents as List).map((entry) {
              if (entry is! Map<String, dynamic>) {
                throw const FormatException(
                    'Nhật ký phiếu xử lý không hợp lệ.');
              }
              return IncidentHistoryEvent.fromJson(entry);
            }).toList(),
      assignee: json['assignee'] as String?,
      sourceAlertKey: json['sourceAlertKey'] as String?,
      version: version,
    );
  }
  Grant get needed => switch (stage) {
        Stage.open => Grant.acknowledge,
        Stage.accepted => Grant.assign,
        _ => Grant.resolve
      };
}

abstract interface class GridRepository {
  Future<List<Site>> load();
  Future<Incident> advance(String site, Incident current, String note,
      {String? assignee});
  Future<String> command(String site, Asset asset, String reason);
}
