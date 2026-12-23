import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../services/auth_repository.dart';
import 'domain.dart';

class StationApiException implements Exception {
  final int status;
  const StationApiException(this.status);
  @override
  String toString() => switch (status) {
        401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        403 => 'Tài khoản không có quyền xem tổng quan trạm.',
        _ => 'Không tải được dữ liệu SmartGrid ($status).',
      };
}

/// Uses the login JWT retained in AuthUser for every subsequent request.
class StationsRepository implements GridRepository {
  final AuthUser user;
  final http.Client? client;
  final String baseUrl;
  Map<String, dynamic>? profile;
  StationsRepository(this.user,
      {this.client, this.baseUrl = SmartGridAuthRepository.baseUrl});

  Future<dynamic> _request(String path, {Map<String, String>? body}) async {
    final token = user.accessToken;
    if (token == null || token.trim().isEmpty) {
      throw const StationApiException(401);
    }
    final connection = client ?? http.Client();
    try {
      final request = http.Request(
          body == null ? 'GET' : 'POST', Uri.parse(baseUrl).resolve(path))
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
      if (response.statusCode != 200) {
        throw StationApiException(response.statusCode);
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } finally {
      if (client == null) connection.close();
    }
  }

  Future<Map<String, dynamic>> get(String path) async =>
      await _request(path) as Map<String, dynamic>;

  Future<List<DeviceReading>> loadDeviceData(String code, String deviceId) =>
      loadSnapshot(code, deviceId);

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
              Module.station,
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
          {Module.station: <Grant>{}},
          assets,
          const [],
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
  Future<Incident> advance(String site, Incident current, String note) async =>
      throw UnsupportedError('API tổng quan chỉ đọc dữ liệu');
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
