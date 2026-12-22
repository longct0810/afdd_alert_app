import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/auth_repository.dart';

class HomeException implements Exception {
  final String message;
  const HomeException(this.message);
  @override
  String toString() => message;
}

class HomeRoom {
  final String id, homeId, floor, name;
  const HomeRoom(this.id, this.homeId, this.floor, this.name);
  factory HomeRoom.fromJson(Map<String, dynamic> j) =>
      HomeRoom(j['id'], j['homeId'], j['floor'], j['name']);
  Map<String, dynamic> toJson() =>
      {'id': id, 'homeId': homeId, 'floor': floor, 'name': name};
  String get label => [name, if (floor.isNotEmpty) floor].join(' · ');
}

class HomeDevice {
  final String id, homeId, homeName, name, state;
  final int? lastSeen, signalAt;
  final bool configured;
  const HomeDevice(
      {required this.id,
      required this.homeId,
      required this.homeName,
      required this.name,
      required this.state,
      this.lastSeen,
      this.signalAt,
      this.configured = false});
  factory HomeDevice.fromJson(Map<String, dynamic> j) => HomeDevice(
      id: j['id'],
      homeId: j['homeId'],
      homeName: j['homeName'],
      name: j['name'],
      state: j['state'],
      lastSeen: (j['lastSeen'] as num?)?.toInt(),
      signalAt: (j['signalAt'] as num?)?.toInt(),
      configured: j['configured'] == true);
  String status(int staleSeconds, {bool stale = false}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (stale) return 'Chưa cập nhật';
    if (lastSeen == null) return 'Chưa có dữ liệu';
    if (now - lastSeen! > staleSeconds * 1000) return 'Mất kết nối';
    if (signalAt == null || now - signalAt! > staleSeconds * 1000)
      return 'Chưa đủ dữ liệu';
    return switch (state) {
      'arc' => 'Phát hiện hồ quang',
      'normal' => 'Bình thường',
      'offline' => 'Mất kết nối',
      _ => 'Chưa đủ dữ liệu'
    };
  }
}

class HomeData {
  final List<HomeDevice> devices;
  final List<HomeRoom> rooms;
  final Map<String, dynamic> metadata;
  final int revision, staleSeconds;
  const HomeData(this.devices, this.rooms, this.metadata, this.revision,
      this.staleSeconds);
  factory HomeData.fromJson(Map<String, dynamic> j) {
    final s = j['settings'] as Map<String, dynamic>;
    return HomeData(
        (j['devices'] as List).map((d) => HomeDevice.fromJson(d)).toList(),
        (s['rooms'] as List).map((r) => HomeRoom.fromJson(r)).toList(),
        Map<String, dynamic>.from(s['devices']),
        j['revision'],
        j['staleAfterSeconds'] ?? 180);
  }
  Map<String, dynamic> info(HomeDevice d) =>
      Map<String, dynamic>.from(metadata[d.id] ?? {});
  String name(HomeDevice d) => info(d)['name'] as String? ?? d.name;
  HomeRoom? room(HomeDevice d) =>
      rooms.where((r) => r.id == info(d)['roomId']).firstOrNull;
  Map<String, dynamic> settings() =>
      {'rooms': rooms.map((r) => r.toJson()).toList(), 'devices': metadata};
}

abstract class HomeRepository {
  Future<HomeData> load();
  Future<void> save(int revision, Map<String, dynamic> settings);
  bool get demo => false;
}

class ApiHomeRepository extends HomeRepository {
  final AuthUser user;
  final String baseUrl;
  final http.Client? client;
  ApiHomeRepository(this.user,
      {this.baseUrl = SmartGridAuthRepository.baseUrl, this.client});
  Future<Map<String, dynamic>> request(String path,
      {Map<String, dynamic>? body}) async {
    if (user.accessToken?.isNotEmpty != true)
      throw const HomeException(
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    final connection = client ?? http.Client();
    try {
      final req = http.Request(
          body == null ? 'GET' : 'PUT', Uri.parse(baseUrl).resolve(path))
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer ${user.accessToken}',
          'Accept': 'application/json',
          'Cache-Control': 'no-cache'
        });
      if (body != null) {
        req.headers['Content-Type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final res = await connection
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200)
        throw HomeException(switch (res.statusCode) {
          401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          403 => 'Tài khoản không có quyền truy cập Dreamhome.',
          409 =>
            'Thông tin đã thay đổi trên máy khác. Hãy tải lại trước khi lưu.',
          404 => 'Máy chủ chưa triển khai API Dreamhome.',
          _ => 'Không thể tải hoặc lưu Dreamhome (${res.statusCode}).'
        });
      return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } finally {
      if (client == null) connection.close();
    }
  }

  @override
  Future<HomeData> load() async =>
      HomeData.fromJson(await request('/api/dreamhome'));
  @override
  Future<void> save(int revision, Map<String, dynamic> settings) async {
    await request('/api/dreamhome/settings',
        body: {'revision': revision, 'settings': settings});
  }
}

class DemoHomeRepository extends HomeRepository {
  @override
  bool get demo => true;
  late Map<String, dynamic> stored = {
    'rooms': [
      const HomeRoom('kitchen', 'home', 'Tầng 1', 'Bếp').toJson(),
      const HomeRoom('living', 'home', 'Tầng 1', 'Phòng khách').toJson(),
      const HomeRoom('bed', 'home', 'Tầng 2', 'Phòng ngủ').toJson()
    ],
    'devices': {
      for (final entry in [
        ('0042', 'AFDD Bếp', 'kitchen'),
        ('0043', 'AFDD Phòng khách', 'living'),
        ('0044', 'AFDD Phòng ngủ', 'bed')
      ])
        entry.$1: {
          'name': entry.$2,
          'roomId': entry.$3,
          'installation': 'Tủ điện hành lang',
          'branch':
              'Nhánh ổ cắm ${entry.$3 == 'kitchen' ? 'bếp' : entry.$3 == 'living' ? 'phòng khách' : 'phòng ngủ'}',
          'notes': ''
        }
    }
  };
  int revision = 0;
  @override
  Future<HomeData> load() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return HomeData.fromJson({
      'revision': revision,
      'settings': jsonDecode(jsonEncode(stored)),
      'staleAfterSeconds': 180,
      'devices': [
        for (final entry in [
          ('0042', 'arc'),
          ('0043', 'normal'),
          ('0044', 'offline'),
          ('0045', 'unknown')
        ])
          {
            'id': entry.$1,
            'name': 'AFDD ${entry.$1}',
            'homeId': 'home',
            'homeName': 'Nhà An Bình',
            'state': entry.$2,
            'lastSeen': entry.$2 == 'unknown'
                ? null
                : now - (entry.$2 == 'offline' ? 600000 : 0),
            'signalAt': entry.$2 == 'unknown'
                ? null
                : now - (entry.$2 == 'offline' ? 600000 : 0),
            'configured': entry.$2 != 'unknown'
          }
      ]
    });
  }

  @override
  Future<void> save(int expected, Map<String, dynamic> settings) async {
    if (expected != revision)
      throw const HomeException('Thông tin đã thay đổi. Hãy tải lại.');
    stored = jsonDecode(jsonEncode(settings));
    revision++;
  }
}
