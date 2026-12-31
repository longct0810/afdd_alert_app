import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/auth_repository.dart';
import 'domain.dart';

typedef Json = Map<String, dynamic>;

/// Proposed mobile contract. Inject only after the server implements it.
/// The caller owns the optional client and closes it on logout.
class ApiGridRepository implements GridRepository {
  final AuthUser user;
  final http.Client? client;
  final String baseUrl;
  const ApiGridRepository(this.user,
      {this.client, this.baseUrl = SmartGridAuthRepository.baseUrl});
  Future<Json> _call(String path, {Json? body, String? method}) async {
    final token = user.accessToken, cookie = user.sessionCookie;
    if (token == null && cookie == null) throw StateError('Missing session');
    final uri = Uri.parse(baseUrl).resolve('/api/mobile/v1/$path');
    if (uri.scheme != 'https') throw StateError('HTTPS required');
    final request = http.Request(method ?? (body == null ? 'GET' : 'POST'), uri)
      ..followRedirects = false;
    request.headers.addAll({
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token' else 'Cookie': cookie!
    });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final connection = client ?? http.Client();
    try {
      final response = await connection
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw http.ClientException('HTTP ${response.statusCode}', uri);
      }
      return jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    } finally {
      if (client == null) connection.close();
    }
  }

  @override
  Future<List<Site>> load() async {
    final root = await _call('snapshot');
    return (root['sites'] as List).cast<Json>().map(_site).toList();
  }

  Site _site(Json data) {
    final access = {
      for (final e in (data['access'] as Json).entries)
        Module.values.byName(e.key):
            (e.value as List).cast<String>().map(Grant.values.byName).toSet()
    };
    final assets = <Asset>[];
    for (final a in (data['assets'] as List).cast<Json>()) {
      final m = Module.values.byName(a['module']);
      if (!access.containsKey(m)) continue;
      assets.add(Asset(a['id'], a['name'], m, a['source'], a['status'],
          Map<String, String>.from(a['readings']), List<int>.from(a['series']),
          trends: [
            for (final t in (a['trends'] as List? ?? []).cast<Json>())
              Trend(t['title'], t['unit'], List<String>.from(t['labels']),
                  List<num>.from(t['values']))
          ]));
    }
    final ids = assets.map((a) => a.id).toSet();
    if (ids.length != assets.length) {
      throw const FormatException('Duplicate device');
    }
    final events = (data['events'] as List)
        .cast<Json>()
        .where((e) => ids.contains(e['device']))
        .map(_event)
        .toList();
    return Site(data['id'], data['title'], data['updated'], access, assets,
        events, Map<String, String>.from(data['reports']));
  }

  Incident _event(Json e) => Incident.fromJson(e);
  @override
  Future<Incident> advance(String site, Incident current, String note,
      {String? assignee}) async {
    if (current.stage == Stage.closed) throw StateError('Closed');
    final response = await _call('incidents/${Uri.encodeComponent(current.id)}',
        body: {
          'expectedStage': current.stage.name,
          'expectedVersion': current.version,
          'note': note,
          if (assignee != null) 'assignee': assignee,
        },
        method: 'PATCH');
    final result = _event(response['incident']);
    if (result.id != current.id ||
        result.device != current.device ||
        result.stage.index != current.stage.index + 1 ||
        result.version != current.version + 1) {
      throw const FormatException('Invalid update');
    }
    return result;
  }

  @override
  Future<String> command(String site, Asset asset, String reason) =>
      throw UnsupportedError('No physical command transport');
}
