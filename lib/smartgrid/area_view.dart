import 'package:material_ui/material_ui.dart';
import 'domain.dart';
import 'components.dart';

/// Each selection retains the owning site, even for repeated device codes.
class AreaView extends StatefulWidget {
  final List<Site> sites;
  const AreaView(this.sites, {super.key});
  @override
  State<AreaView> createState() => _AreaViewState();
}

class _AreaViewState extends State<AreaView> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final sites = widget.sites;
    final pending = [
      for (final (i, s) in sites.indexed)
        for (final e in s.events)
          if (e.stage != Stage.closed) (i, e)
    ];
    final matches = [
      for (final (i, s) in sites.indexed)
        for (final a in s.assets)
          if ('${s.title} ${a.id} ${a.name}'.toLowerCase().contains(query))
            (i, a)
    ];
    void pick(int index, Object? target) =>
        Navigator.pop(context, (index, target));
    return Scaffold(
        appBar: AppBar(title: const Text('Toàn khu vực')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Panel(Column(children: [
            line('Trạm quản lý', '${sites.length}'),
            line('Thiết bị',
                '${sites.fold<int>(0, (n, s) => n + s.assets.length)}'),
            line('Sự kiện đang mở', '${pending.length}')
          ])),
          const SizedBox(height: 16),
          TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm thiết bị tại tất cả trạm'),
              onChanged: (v) => setState(() => query = v.trim().toLowerCase())),
          if (query.isEmpty) ...[
            heading('Trạm biến áp'),
            for (final (i, s) in sites.indexed)
              ListTile(
                  leading: const Icon(Icons.factory_outlined),
                  title: Text(s.title),
                  subtitle: Text(
                      '${s.assets.length} thiết bị • ${s.access.length} phân hệ'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => pick(i, null)),
            heading('Sự kiện đang mở'),
            for (final (i, e) in pending)
              ListTile(
                  leading: Icon(Icons.warning_amber,
                      color: e.urgent ? Colors.red : Colors.orange),
                  title: Text(e.title),
                  subtitle: Text('${sites[i].title} • ${e.time}'),
                  onTap: () => pick(i, e)),
            if (pending.isEmpty) const Text('Không có sự kiện.')
          ] else ...[
            if (matches.isEmpty) const Text('Không tìm thấy thiết bị.'),
            for (final (i, a) in matches)
              ListTile(
                  leading: Icon(a.module.icon),
                  title: Text('${a.id} • ${a.name}'),
                  subtitle: Text(sites[i].title),
                  onTap: () => pick(i, a))
          ]
        ]));
  }
}
