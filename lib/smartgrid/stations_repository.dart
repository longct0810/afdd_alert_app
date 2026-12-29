import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../services/auth_repository.dart';
import 'domain.dart';

class StationApiException implements Exception {
  final int status;
  final String? code, requestId;
  const StationApiException(this.status, {this.code, this.requestId});
  @override
  String toString() {
    final message = switch (code) {
      'METER_NOT_IN_ALERT_SCOPE' =>
        'Máy chủ đang dùng kiểm tra điểm đo cũ. Vui lòng liên hệ quản trị viên để cập nhật API.',
      'METER_NOT_IN_ACCOUNT_SCOPE' =>
        'Không tìm thấy điểm đo trong phạm vi tài khoản. Vui lòng làm mới danh sách hoặc liên hệ quản trị viên.',
      'METER_IDENTIFIER_AMBIGUOUS' =>
        'Định danh đang trùng nhiều điểm đo. Cần mã điểm đo nội bộ hoặc kiểm tra lại danh mục thiết bị.',
      'INCIDENT_CREATE_PERMISSION_REQUIRED' =>
        'Tài khoản chưa được cấp quyền Tạo phiếu yêu cầu xử lý (48).',
      'INCIDENT_PROCESS_PERMISSION_REQUIRED' =>
        'Tài khoản chưa được cấp quyền Xử lý phiếu yêu cầu (49).',
      'DASHBOARD_PERMISSION_REQUIRED' =>
        'Tài khoản chưa được cấp quyền Xem Bảng điều khiển (35).',
      'SOURCE_ALERT_NOT_FOUND' =>
        'Cảnh báo nguồn không còn trong phạm vi hiện tại. Vui lòng làm mới danh sách.',
      'SESSION_ACCOUNT_MISMATCH' =>
        'Thông tin phiên không khớp. Vui lòng đăng nhập lại.',
      'MOBILE_STORAGE_NOT_READY' =>
        'Dịch vụ phiếu xử lý chưa sẵn sàng. Vui lòng liên hệ quản trị viên.',
      _ => switch (status) {
          400 => 'Thông tin gửi lên chưa hợp lệ. Vui lòng kiểm tra lại.',
          401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          403 => 'Tài khoản không có quyền thực hiện thao tác này.',
          404 => 'Không tìm thấy dữ liệu trong phạm vi được cấp quyền.',
          409 => 'Phiếu vừa được cập nhật ở nơi khác. Hãy tải lại dữ liệu.',
          503 => 'Dịch vụ SmartGrid chưa sẵn sàng. Vui lòng thử lại sau.',
          _ => 'Không tải được dữ liệu SmartGrid ($status).',
        }
    };
    return requestId == null ? message : '$message Mã tra cứu: $requestId';
  }
}

enum MeterIdentifierType {
  meterId('Mã điểm đo nội bộ'),
  meterNumber('Số công tơ'),
  pointCode('Mã điểm đo khách hàng'),
  meterCode('Mã cột');

  final String label;
  const MeterIdentifierType(this.label);
}

class MobileIncidentPermissions {
  final bool canViewAlerts,
      canViewIncidents,
      canCreateIncident,
      canProcessIncident;
  const MobileIncidentPermissions({
    required this.canViewAlerts,
    required this.canViewIncidents,
    required this.canCreateIncident,
    required this.canProcessIncident,
  });
  factory MobileIncidentPermissions.fromJson(Map<String, dynamic> json) {
    const keys = [
      'canViewAlerts',
      'canViewIncidents',
      'canCreateIncident',
      'canProcessIncident'
    ];
    if (keys.any((key) => json[key] is! bool) ||
        (json['canCreateIncident'] == true &&
            json['canViewIncidents'] != true) ||
        (json['canProcessIncident'] == true &&
            json['canViewIncidents'] != true)) {
      throw const FormatException('Thông tin quyền phiếu xử lý không hợp lệ.');
    }
    return MobileIncidentPermissions(
      canViewAlerts: json['canViewAlerts'] as bool,
      canViewIncidents: json['canViewIncidents'] as bool,
      canCreateIncident: json['canCreateIncident'] as bool,
      canProcessIncident: json['canProcessIncident'] as bool,
    );
  }
}

class AmiQualityGroup {
  final String categoryId;
  final String name;
  final int onlineCount;
  final int successfulReads;
  final int noDataCount;
  final int totalPoints;
  final double? dataPercent;
  final double? onlinePercent;

  const AmiQualityGroup({
    required this.categoryId,
    required this.name,
    required this.onlineCount,
    required this.successfulReads,
    required this.noDataCount,
    required this.totalPoints,
    required this.dataPercent,
    required this.onlinePercent,
  });

  factory AmiQualityGroup.fromJson(Map<String, dynamic> json) {
    final categoryId = json['danhmucid']?.toString().trim() ?? '';
    if (categoryId.isEmpty) {
      throw const FormatException('Thiếu mã danh mục thống kê AMI.');
    }
    return AmiQualityGroup(
      categoryId: categoryId,
      name: json['tendanhmuc']?.toString().trim() ?? '',
      onlineCount: _amiCount(json, 'tongonline'),
      successfulReads: _amiCount(json, 'docthanhcong'),
      noDataCount: _amiCount(json, 'chuacodulieu'),
      totalPoints: _amiCount(json, 'tongdiemdo'),
      dataPercent: _amiPercent(
          json['tyle'] ?? json['tyledocthanhcong'], 'tyle/tyledocthanhcong'),
      onlinePercent: _amiPercent(json['tyleonline'], 'tyleonline'),
    );
  }
}

class AmiMissingMeter {
  final String id;
  final String? canonicalMeterId;
  final String categoryId;
  final String customerName;
  final String meterNumber;
  final String? meterCode;
  final String categoryName;
  final int dataCode;
  final String? connectionCode;

  const AmiMissingMeter({
    required this.id,
    this.canonicalMeterId,
    required this.categoryId,
    required this.customerName,
    required this.meterNumber,
    required this.meterCode,
    required this.categoryName,
    required this.dataCode,
    required this.connectionCode,
  });

  factory AmiMissingMeter.fromJson(Map<String, dynamic> json, int index) {
    final categoryId = json['code']?.toString().trim() ?? '';
    if (categoryId.isEmpty) {
      throw const FormatException('Thiếu mã danh mục của điểm đo lỗi.');
    }
    final rawCanonical = json['meterid'] ?? json['meter_id'];
    final canonical = rawCanonical?.toString().trim();
    if (canonical != null && !RegExp(r'^[0-9]{1,20}$').hasMatch(canonical)) {
      throw const FormatException('Mã điểm đo nội bộ không hợp lệ.');
    }
    final meterNumber = json['socongto']?.toString().trim() ?? '';
    final meterCode = json['macot']?.toString().trim();
    final id = canonical ??
        (meterNumber.isNotEmpty
            ? meterNumber
            : meterCode != null && meterCode.isNotEmpty
                ? meterCode
                : '$categoryId-$index');
    return AmiMissingMeter(
      id: id,
      canonicalMeterId: canonical,
      categoryId: categoryId,
      customerName: json['tenkhachhang']?.toString().trim() ?? '',
      meterNumber: meterNumber,
      meterCode: meterCode,
      categoryName: json['tendanhmuc']?.toString().trim() ?? '',
      dataCode: _amiCount(json, 'codulieu'),
      connectionCode: json['ketnoi']?.toString(),
    );
  }
}

class AmiOperationalAlert {
  final String sourceAlertKey;
  final String meterId;
  final String customerName;
  final String alertTime;
  final String latestAlertTime;
  final String alertType;
  final String description;
  final String sequence;
  final Incident? incident;

  const AmiOperationalAlert({
    required this.sourceAlertKey,
    required this.meterId,
    required this.customerName,
    required this.alertTime,
    required this.latestAlertTime,
    required this.alertType,
    required this.description,
    required this.sequence,
    this.incident,
  });

  factory AmiOperationalAlert.fromJson(Map<String, dynamic> json) {
    final sourceAlertKey = json['sourceAlertKey'];
    final meterId = json['meterId'];
    if (sourceAlertKey is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(sourceAlertKey) ||
        meterId is! String ||
        !RegExp(r'^[0-9]{1,20}$').hasMatch(meterId)) {
      throw const FormatException('Định danh cảnh báo AMI không hợp lệ.');
    }
    final rawIncident = json['incident'];
    if (rawIncident != null && rawIncident is! Map<String, dynamic>) {
      throw const FormatException('Phiếu liên kết với cảnh báo không hợp lệ.');
    }
    return AmiOperationalAlert(
      sourceAlertKey: sourceAlertKey,
      meterId: meterId,
      customerName: _amiAlertText(json['customerName']),
      alertTime: _amiAlertText(json['alertTime']),
      latestAlertTime: _amiAlertText(json['latestAlertTime']),
      alertType: _amiAlertText(json['alertType']),
      description: _amiAlertText(json['description']),
      sequence: _amiAlertText(json['sequence']),
      incident: rawIncident == null
          ? null
          : Incident.fromJson(rawIncident as Map<String, dynamic>),
    );
  }
}

class MobileIncidentPage {
  final List<Incident> incidents;
  final int page;
  final bool hasMore;

  const MobileIncidentPage({
    required this.incidents,
    required this.page,
    required this.hasMore,
  });
}

String _amiAlertText(Object? value) =>
    value == null || value.toString().trim().isEmpty
        ? '—'
        : value.toString().trim();

class AmiQualityReport {
  final List<AmiQualityGroup> groups;
  final List<AmiQualityGroup> units;
  const AmiQualityReport({required this.groups, required this.units});
}

int _amiCount(Map<String, dynamic> row, String field) {
  final value = row[field];
  if (value is num && value.isFinite) return value.toInt();
  final parsed = int.tryParse(value?.toString().trim() ?? '');
  if (parsed == null) {
    throw FormatException('Trường thống kê AMI không hợp lệ: $field.');
  }
  return parsed;
}

double? _amiPercent(Object? value, String field) {
  if (value == null || value.toString().trim().isEmpty) return null;
  final parsed = value is num ? value.toDouble() : double.tryParse('$value');
  if (parsed == null || !parsed.isFinite) {
    throw FormatException('Tỷ lệ AMI không hợp lệ: $field.');
  }
  return parsed;
}

/// Uses the login JWT retained in AuthUser for every subsequent request.
class StationsRepository implements GridRepository {
  final AuthUser user;
  final http.Client? client;
  final String baseUrl;
  Map<String, dynamic>? profile;
  final Map<(MeterIdentifierType, String), String> _confirmedMeterIds = {};

  String? confirmedMeterId(MeterIdentifierType type, String value) =>
      type == MeterIdentifierType.meterId
          ? value
          : _confirmedMeterIds[(type, value)];

  Future<MobileIncidentPermissions> loadMobileIncidentPermissions() async {
    final response = await _request('/api/mobile/v1/permissions');
    if (response is! Map<String, dynamic> ||
        response['permissions'] is! Map<String, dynamic>) {
      throw const FormatException('Thông tin quyền phiếu xử lý không hợp lệ.');
    }
    return MobileIncidentPermissions.fromJson(
        response['permissions'] as Map<String, dynamic>);
  }

  StationsRepository(this.user,
      {this.client, this.baseUrl = SmartGridAuthRepository.baseUrl});

  Future<dynamic> _request(String path,
      {Map<String, dynamic>? body, String? method}) async {
    final token = user.accessToken;
    if (token == null || token.trim().isEmpty) {
      throw const StationApiException(401);
    }
    final connection = client ?? http.Client();
    try {
      final request = http.Request(method ?? (body == null ? 'GET' : 'POST'),
          Uri.parse(baseUrl).resolve(path))
        ..followRedirects = false
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'Cache-Control': 'no-cache',
        });
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final response = await connection
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String? code, requestId;
        try {
          final error = jsonDecode(utf8.decode(response.bodyBytes));
          if (error is Map<String, dynamic>) {
            if (error['error'] is String) code = error['error'] as String;
            final reference = error['requestId'];
            if (reference is String &&
                RegExp(r'^[a-zA-Z0-9-]{1,80}$').hasMatch(reference)) {
              requestId = reference;
            }
          }
        } on FormatException {
          // Some gateways return HTML; retain the HTTP status in that case.
        }
        throw StationApiException(response.statusCode,
            code: code, requestId: requestId);
      }
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } finally {
      if (client == null) connection.close();
    }
  }

  Future<Map<String, dynamic>> get(String path) async =>
      await _request(path) as Map<String, dynamic>;

  Future<List<DeviceReading>> loadDeviceData(String code, String deviceId) =>
      loadSnapshot(code, deviceId);

  Future<AmiQualityReport> loadAmiQualityReport({DateTime? at}) async {
    final requestAt = at ?? DateTime.now();
    final response = await _request('/api/thongkechatluong',
        body: _amiPayload(user.categoryId, requestAt));
    if (response is! Map<String, dynamic>) {
      throw const FormatException(
          'Dữ liệu thống kê chất lượng AMI không hợp lệ.');
    }
    final groups = _amiRows(response['cv_1'] ?? response['rows1'], 'cv_1')
        .map(AmiQualityGroup.fromJson)
        .toList();
    final units = _amiRows(response['cv_2'] ?? response['rows2'], 'cv_2')
        .map(AmiQualityGroup.fromJson)
        .toList();
    return AmiQualityReport(groups: groups, units: units);
  }

  Future<List<AmiMissingMeter>> loadAmiMissingData(
      String categoryId, DateTime at,
      {String cursor = 'cv_1'}) async {
    final response =
        await _request('/api/thongkechatluong_getdiemdoloi', body: {
      ..._amiPayload(categoryId, at),
      'v_phanbiet': cursor,
    });
    final rows = switch (response) {
      List<dynamic> list => list,
      Map<String, dynamic> map =>
        map['cv_1'] ?? map['rows1'] ?? map['rows'] ?? const <dynamic>[],
      _ =>
        throw const FormatException('Danh sách điểm đo lỗi AMI không hợp lệ.')
    };
    if (rows is! List) {
      throw const FormatException('Danh sách điểm đo lỗi AMI không hợp lệ.');
    }
    final meters = <AmiMissingMeter>[];
    for (final (index, row) in rows.indexed) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Bản ghi điểm đo lỗi AMI không hợp lệ.');
      }
      final meter = AmiMissingMeter.fromJson(row, index);
      if (meter.dataCode == 0) meters.add(meter);
    }
    return meters;
  }

  Future<List<AmiOperationalAlert>> loadAmiOperationalAlerts(
      {String? categoryId, String type = '-1', String? meterId}) async {
    final category = user.categoryId?.trim() ?? '';
    if (category.isEmpty ||
        (categoryId != null && categoryId.trim() != category)) {
      throw const FormatException(
          'Danh mục yêu cầu không khớp với tài khoản đang đăng nhập.');
    }
    final parameters = <String, String>{'type': type};
    if (meterId != null) parameters['meterId'] = meterId;
    final path = Uri(path: '/api/mobile/v1/alerts', queryParameters: parameters)
        .toString();
    final response = await _request(path);
    if (response is! Map<String, dynamic>) {
      throw const FormatException('Danh sách cảnh báo AMI không hợp lệ.');
    }
    final rows = response['alerts'];
    if (rows is! List) {
      throw const FormatException('Danh sách cảnh báo AMI không hợp lệ.');
    }
    return rows.map((row) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Bản ghi cảnh báo AMI không hợp lệ.');
      }
      return AmiOperationalAlert.fromJson(row);
    }).toList();
  }

  Future<MobileIncidentPage> loadMobileIncidents(
      {String? status, String? meterId, int page = 1, int limit = 50}) async {
    final parameters = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (status != null) 'status': status,
      if (meterId != null) 'meterId': meterId,
    };
    final path = Uri(
            path: '/api/mobile/v1/incidents',
            queryParameters: parameters.isEmpty ? null : parameters)
        .toString();
    final response = await _request(path);
    if (response is! Map<String, dynamic> || response['incidents'] is! List) {
      throw const FormatException('Danh sách phiếu xử lý không hợp lệ.');
    }
    final responsePage = response['page'];
    final hasMore = response['hasMore'];
    if (responsePage is! int || responsePage != page || hasMore is! bool) {
      throw const FormatException('Phân trang phiếu xử lý không hợp lệ.');
    }
    final incidents = (response['incidents'] as List).map((row) {
      if (row is! Map<String, dynamic>) {
        throw const FormatException('Bản ghi phiếu xử lý không hợp lệ.');
      }
      return Incident.fromJson(row);
    }).toList();
    return MobileIncidentPage(
        incidents: incidents, page: responsePage, hasMore: hasMore);
  }

  Future<Incident> loadMobileIncident(String id) async {
    final response =
        await _request('/api/mobile/v1/incidents/${Uri.encodeComponent(id)}');
    if (response is! Map<String, dynamic> ||
        response['incident'] is! Map<String, dynamic>) {
      throw const FormatException('Chi tiết phiếu xử lý không hợp lệ.');
    }
    final incident =
        Incident.fromJson(response['incident'] as Map<String, dynamic>);
    if (incident.id != id) {
      throw const FormatException('Định danh phiếu trả về không khớp.');
    }
    return incident;
  }

  Future<Incident> createMobileIncident({
    required String meterId,
    required String title,
    required String description,
    String? sourceAlertKey,
    MeterIdentifierType? meterIdentifierType,
  }) async {
    final response = await _request('/api/mobile/v1/incidents', body: {
      'meterId': meterId,
      if (meterIdentifierType != null)
        'meterIdentifierType': meterIdentifierType.name,
      'title': title,
      'description': description,
      if (sourceAlertKey != null) 'sourceAlertKey': sourceAlertKey,
    });
    if (response is! Map<String, dynamic> ||
        response['incident'] is! Map<String, dynamic>) {
      throw const FormatException('Phiếu xử lý trả về không hợp lệ.');
    }
    final incident =
        Incident.fromJson(response['incident'] as Map<String, dynamic>);
    if (!RegExp(r'^[0-9]{1,20}$').hasMatch(incident.device) ||
        (meterIdentifierType == MeterIdentifierType.meterId &&
            incident.device != meterId)) {
      throw const FormatException('Mã điểm đo của phiếu trả về không hợp lệ.');
    }
    if (meterIdentifierType != null) {
      _confirmedMeterIds[(meterIdentifierType, meterId)] = incident.device;
    }
    return incident;
  }

  @override
  Future<Incident> advance(String site, Incident current, String note,
      {String? assignee}) async {
    if (current.stage == Stage.closed) throw StateError('Closed');
    final response = await _request(
      '/api/mobile/v1/incidents/${Uri.encodeComponent(current.id)}',
      method: 'PATCH',
      body: {
        'expectedStage': current.stage.name,
        'expectedVersion': current.version,
        'note': note,
        if (assignee != null) 'assignee': assignee,
      },
    );
    if (response is! Map<String, dynamic> ||
        response['incident'] is! Map<String, dynamic>) {
      throw const FormatException('Cập nhật phiếu trả về không hợp lệ.');
    }
    final result =
        Incident.fromJson(response['incident'] as Map<String, dynamic>);
    if (result.id != current.id ||
        result.device != current.device ||
        result.stage.index != current.stage.index + 1 ||
        result.version != current.version + 1) {
      throw const FormatException('Trạng thái phiếu cập nhật không hợp lệ.');
    }
    return result;
  }

  Map<String, dynamic> _amiPayload(String? categoryId, DateTime at) {
    final category = categoryId?.trim() ?? '';
    if (category.isEmpty) {
      throw const FormatException(
          'Tài khoản chưa có mã danh mục AMI. Hãy đăng nhập lại.');
    }
    final accountId = int.tryParse(user.id);
    if (accountId == null) {
      throw const FormatException('Mã tài khoản AMI không hợp lệ.');
    }
    return {
      'v_danhmucid': category,
      'v_ngay': _apiDate(at),
      'v_starttime': '00:00',
      'v_currenttime':
          '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
      'v_mataikhoan': accountId,
    };
  }

  static List<Map<String, dynamic>> _amiRows(Object? value, String cursor) {
    if (value is! List) {
      throw FormatException('Thiếu dữ liệu thống kê AMI $cursor.');
    }
    return value.map((row) {
      if (row is! Map<String, dynamic>) {
        throw FormatException('Bản ghi thống kê AMI $cursor không hợp lệ.');
      }
      return row;
    }).toList();
  }

  Future<List<DashboardHistoryPoint>> loadDashboardHistory(
    String deviceId,
    DateTime from,
    DateTime to, {
    required Map<int, String> series,
    required String unit,
  }) async {
    final response = await _request(
      '/api/dashboard_thongkesolieu',
      body: {
        'v_idthietbi': deviceId,
        'v_tungay': _apiDate(from),
        'v_denngay': _apiDate(to),
        'v_ioa': series.keys.join(','),
      },
    );
    if (response is! List) {
      throw const FormatException('Dữ liệu lịch sử trả về không hợp lệ.');
    }

    final readings = <DashboardHistoryPoint>[];
    for (final item in response) {
      dynamic sensor = item is Map ? item['json_data'] ?? item : item;
      if (sensor is String) sensor = jsonDecode(sensor);
      if (sensor is! Map) {
        throw const FormatException('Dữ liệu lịch sử trả về không hợp lệ.');
      }
      final samples =
          sensor['cambien'] is List ? sensor['cambien'] as List : [sensor];
      for (final sample in samples) {
        if (sample is! Map) continue;
        final ioa = int.tryParse((sample['ioa_diachi'] ??
                sensor['ioa_diachi'] ??
                sample['ioa'] ??
                sensor['ioa'] ??
                '')
            .toString());
        final label = series[ioa];
        if (ioa == null || label == null) continue;
        final actualDevice = sample['id_thietbi'] ?? sensor['id_thietbi'];
        if (actualDevice != null && actualDevice.toString() != deviceId) {
          continue;
        }
        final time = _historyTimestamp(sample['time'] ?? sensor['time']);
        if (time == null) continue;
        final rawValue = sample['value'];
        final value = rawValue == null || rawValue.toString().trim().isEmpty
            ? null
            : num.tryParse(rawValue.toString());
        readings.add(DashboardHistoryPoint(
          ioa: ioa,
          time: time,
          value: value != null && value.isFinite ? value : null,
          label: (sample['ioa_ten'] ?? label).toString(),
          unit: (sample['ghichu'] ?? unit).toString(),
        ));
      }
    }
    readings.sort((a, b) => a.time.compareTo(b.time));
    return readings;
  }

  static String _apiDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  static DateTime? _historyTimestamp(Object? value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final local = RegExp(
            r'^(\d{2})/(\d{2})/(\d{4})(?:[ T](\d{2}):(\d{2})(?::(\d{2})(\.\d+)?)?)?$')
        .firstMatch(text);
    if (local != null) {
      final millis = local.group(7) == null
          ? 0
          : (double.parse('0${local.group(7)}') * 1000).round();
      return DateTime.utc(
        int.parse(local.group(3)!),
        int.parse(local.group(2)!),
        int.parse(local.group(1)!),
        int.tryParse(local.group(4) ?? '') ?? 0,
        int.tryParse(local.group(5) ?? '') ?? 0,
        int.tryParse(local.group(6) ?? '') ?? 0,
        millis,
      ).subtract(const Duration(hours: 7));
    }
    final normalized = RegExp(r'^\d{4}-\d\d-\d\d[ T]\d\d:\d\d')
                .hasMatch(text) &&
            !RegExp(r'(Z|[+-]\d\d:?\d\d)$', caseSensitive: false).hasMatch(text)
        ? '${text.replaceFirst(' ', 'T')}+07:00'
        : text.replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized)?.toUtc();
  }

  Future<List<DeviceReading>> loadSnapshot(String code, String deviceId,
      {String? rmuId}) async {
    final data =
        await _request('/api/sodomotsoi/getData', body: {'code': code});
    if (data is! List) {
      throw const FormatException('Dữ liệu thiết bị không hợp lệ');
    }
    final readings = <String, DeviceReading>{};
    for (final row in data) {
      if (row is! List || row.length < 5 || row[2] == null) {
        continue;
      }
      final ioa = row[2].toString();
      final address = int.tryParse(ioa);
      final bay = rmuId != null &&
          address != null &&
          ((address >= 3100 && address <= 3128) ||
              (address >= 3301 && address <= 3307) ||
              (address >= 3400 && address <= 3414));
      // getData column 0 is ioa_ten, not the device type.
      if (row[1]?.toString().trim() != (bay ? rmuId : deviceId)) continue;
      final name = row.length > 6 ? row[6]?.toString().trim() : null;
      // getData already applies ioa_scale on the server.
      readings[ioa] = DeviceReading(
          ioa,
          name == null || name.isEmpty ? 'IOA $ioa' : name,
          row[3] == null || row[3].toString().isEmpty ? '—' : row[3].toString(),
          row[4]?.toString() ?? '');
    }
    return readings.values.toList();
  }

  Future<Map<String, dynamic>> loadProfile() async =>
      profile = await get('/api/account/me');

  @override
  Future<List<Site>> load() async {
    final results = await Future.wait([
      get('/api/stations'),
      get('/api/stations/overview'),
    ]);
    final overview = {
      for (final row
          in (results[1]['stations'] as List).cast<Map<String, dynamic>>())
        row['code'].toString(): row
    };
    return (results[0]['stations'] as List)
        .cast<Map<String, dynamic>>()
        .map((s) {
      final module = user.accountType == MobileAccountType.ami
          ? Module.meter
          : Module.station;
      final summary = overview[s['code'].toString()];
      final lastSeen = summary?['lastSeen'];
      final stale = lastSeen is num &&
          DateTime.now().millisecondsSinceEpoch - lastSeen >
              ((results[1]['staleAfterSeconds'] as num?) ?? 180) * 1000;
      final state = stale ? 'stale' : summary?['state'];
      final label = switch (state) {
        'fresh' => 'Dữ liệu mới',
        'stale' => 'Quá hạn dữ liệu',
        'partial' => 'Thiếu dữ liệu thiết bị',
        _ => 'Chưa có dữ liệu',
      };
      String reading(Object? value, String unit) =>
          !stale && value is num && value.isFinite
              ? '${value.toStringAsFixed(1)} $unit'
              : '—';
      final readings = <String, String>{
        'P tổng': reading(summary?['power'], 'kW'),
        'U trung bình': reading(summary?['voltage'], 'V'),
        'Nhiệt độ cao nhất': reading(summary?['temperature'], '°C'),
        for (final (i, phase) in ['A', 'B', 'C'].indexed)
          'Dòng $phase':
              reading((summary?['currents'] as List?)?.elementAtOrNull(i), 'A'),
      };
      final code = s['code'].toString().trim();
      final assets = (s['devices'] as List)
          .cast<Map<String, dynamic>>()
          .where((d) {
            final owner = d['code']?.toString().trim();
            final type = d['loaithietbi'].toString().trim().toUpperCase();
            // SMARTGRID identifies bay sources by both station code and device ID.
            if (owner == null && type != 'RMU' && type != 'AIO') return true;
            return owner == code && code.isNotEmpty;
          })
          .map((d) => Asset(
              d['id_thietbi'].toString().trim(),
              d['name'].toString(),
              module,
              d['loaithietbi'].toString().trim().toUpperCase(),
              label, const {}, const []))
          .toList();
      final rawAlarms = summary?['alarms'];
      final alarms =
          stale ? <String>[] : (rawAlarms as List? ?? []).cast<String>();
      return Site(
          code,
          s['name'].toString(),
          lastSeen is num
              ? '$label • ${DateTime.fromMillisecondsSinceEpoch(lastSeen.toInt()).toLocal()}'
              : label,
          {
            module: user.accountType == MobileAccountType.ami
                ? {Grant.acknowledge, Grant.assign, Grant.resolve}
                : <Grant>{}
          },
          assets,
          <Incident>[],
          {
            'Nhóm trạm': '${s['groupName'] ?? ''}',
            'Cảnh báo': alarms.isEmpty
                ? state == 'fresh' && rawAlarms is List
                    ? 'Không có cảnh báo từ dữ liệu đã nhận'
                    : 'Chưa đủ dữ liệu để đánh giá'
                : alarms.join(' • ')
          },
          summary: readings,
          alertCount: !stale && rawAlarms is List ? alarms.length : null);
    }).toList();
  }

  @override
  Future<String> command(String site, Asset asset, String reason) async =>
      throw UnsupportedError('API tổng quan chỉ đọc dữ liệu');
}

class DashboardHistoryPoint {
  final int ioa;
  final DateTime time;
  final num? value;
  final String label, unit;

  const DashboardHistoryPoint({
    required this.ioa,
    required this.time,
    required this.value,
    required this.label,
    required this.unit,
  });
}

class DeviceReading {
  final String ioa, name, value, time;
  const DeviceReading(this.ioa, this.name, this.value, this.time);
}
