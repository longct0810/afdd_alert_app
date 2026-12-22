import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'domain.dart';
import 'electrical.dart';

/// Consumer screens share the authenticated data flow with the grid shell.
/// Station summaries belong to the supply point, never to individual appliances.
class DreamhomePages {
  final Site site;
  final String name;
  final Widget Function(Asset) device;
  final ValueChanged<int> select;
  const DreamhomePages(
      {required this.site,
      required this.name,
      required this.device,
      required this.select});

  List<Widget> overview() => [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xff126b64), Color(0xff258e80)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(28),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.home_rounded, color: Colors.white, size: 40),
            const SizedBox(height: 16),
            Text('Xin chào, $name',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Theo dõi điện cho ngôi nhà của bạn',
                style: TextStyle(color: Colors.white)),
            const SizedBox(height: 16),
            Text(site.title,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
            Text(site.updated,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
        heading('Điện tại điểm cấp'),
        if (site.summary.isEmpty)
          const Panel(Text('Chưa có số liệu tổng quan tại điểm cấp.'))
        else
          Panel(Column(children: [
            for (final entry in site.summary.entries)
              Reading(
                  switch (entry.key) {
                    'P tổng' => 'Công suất hiện tại',
                    'U trung bình' => 'Điện áp trung bình',
                    _ => entry.key,
                  },
                  entry.value),
          ])),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ActionChip(
              avatar: const Icon(Icons.electrical_services),
              label: const Text('Thiết bị của tôi'),
              onPressed: () => select(1)),
          ActionChip(
              avatar: const Icon(Icons.bar_chart),
              label: const Text('Xem điện năng'),
              onPressed: () => select(3)),
        ]),
        heading('Thông tin giám sát'),
        ...alerts(),
        heading('Thiết bị của tôi'),
        ...devices(),
      ];

  List<Widget> devices() => [
        if (site.assets.isEmpty)
          const Panel(Text('Chưa có thiết bị được cấp quyền.')),
        for (final asset in site.assets) device(asset),
      ];

  List<Widget> alerts() => [
        if (site.reports['Cảnh báo'] case final String message)
          Panel(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ]))
        else if (site.events.isEmpty)
          const Panel(Text('Chưa có dữ liệu cảnh báo.')),
        const Text('Thông tin dựa trên dữ liệu đã nhận tại điểm cấp điện.',
            style: TextStyle(fontSize: 12)),
      ];
}
