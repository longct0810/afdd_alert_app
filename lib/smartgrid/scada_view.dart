import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'electrical.dart';
import 'stations_repository.dart';

class ScadaPoint {
  final int? ioa;
  final String label;
  final Map<int, String>? states;
  const ScadaPoint(this.ioa, this.label, [this.states]);
}

class _ScadaTablePalette {
  final Color header, headerText, row, alternate, grid, value;
  final Color accent, alert;

  const _ScadaTablePalette({
    required this.header,
    required this.headerText,
    required this.row,
    required this.alternate,
    required this.grid,
    required this.value,
    required this.accent,
    required this.alert,
  });

  static const light = _ScadaTablePalette(
    header: Color(0xff24364a),
    headerText: Color(0xfff4f7fb),
    row: Color(0xffffffff),
    alternate: Color(0xffedf2f7),
    grid: Color(0xffc7d0da),
    value: Color(0xff172636),
    accent: Color(0xff175d8e),
    alert: Color(0xffc62846),
  );

  static const dark = _ScadaTablePalette(
    header: Color(0xff111a25),
    headerText: Color(0xffdce7f2),
    row: Color(0xff0d1520),
    alternate: Color(0xff121e2a),
    grid: Color(0xff2b3d50),
    value: Color(0xffe6f2fd),
    accent: Color(0xff50edf2),
    alert: Color(0xffff5d78),
  );
}

class ScadaSection {
  final String title;
  final String? tab;
  final List<String> columns;
  final List<List<ScadaPoint>> rows;
  const ScadaSection(this.title, this.columns, this.rows, {this.tab});
}

const switchStates = {0: 'CLOSE', 1: 'OPEN'};
const alarmStates = {0: 'Có cảnh báo', 1: 'Bình thường'};

/// Legacy dashboard mappings from SmartGrid render.js and equipment-config.js.
/// RTU profiles use separate configuration and must not inherit these addresses.
List<ScadaSection> scadaSections(String type,
    [List<DeviceReading> readings = const []]) {
  final sections = <ScadaSection>[];
  final normalized = type.trim().toUpperCase();
  final profile = ['RTU', 'DFE'].contains(normalized) ||
      (['RMU', 'AIO'].contains(normalized) &&
          readings.any((r) {
            final ioa = int.tryParse(r.ioa);
            return ioa != null && ioa >= 16385 && ioa <= 32767;
          }));
  if (profile) return lbsProfileSections(readings);
  if (['MBA', 'AIO'].contains(normalized)) {
    sections.addAll([
      const ScadaSection('Công suất', [
        'Pha',
        'P (kW)',
        'Q (kVAR)'
      ], [
        [ScadaPoint(5073, 'A'), ScadaPoint(5076, 'A')],
        [ScadaPoint(5074, 'B'), ScadaPoint(5077, 'B')],
        [ScadaPoint(5075, 'C'), ScadaPoint(5078, 'C')],
      ]),
      const ScadaSection('Điện năng', [
        'Thông số',
        'Giá trị'
      ], [
        [ScadaPoint(5800, 'Tác dụng giao (kWh)')],
        [ScadaPoint(5801, 'Tác dụng nhận (kWh)')],
        [ScadaPoint(5803, 'Tác dụng tổng (kWh)')],
        [ScadaPoint(5804, 'Phản kháng giao (kvarh)')],
        [ScadaPoint(5805, 'Phản kháng nhận (kvarh)')],
        [ScadaPoint(5808, 'Biểu kiến giao (kVAh)')],
        [ScadaPoint(5809, 'Biểu kiến nhận (kVAh)')]
      ]),
      const ScadaSection('Khoang hạ thế', [
        'Pha',
        'U (V)',
        'I (A)',
        'COSφ',
        'T (°C)'
      ], [
        [
          ScadaPoint(5000, 'A'),
          ScadaPoint(5006, 'A'),
          ScadaPoint(5040, 'A'),
          ScadaPoint(1008, 'A')
        ],
        [
          ScadaPoint(5001, 'B'),
          ScadaPoint(5007, 'B'),
          ScadaPoint(5041, 'B'),
          ScadaPoint(1009, 'B')
        ],
        [
          ScadaPoint(5002, 'C'),
          ScadaPoint(5008, 'C'),
          ScadaPoint(5042, 'C'),
          ScadaPoint(1010, 'C')
        ]
      ]),
      const ScadaSection('THD điện áp & dòng điện', [
        'Pha',
        'THD U (%)',
        'THD I (%)'
      ], [
        [ScadaPoint(5200, 'A'), ScadaPoint(5500, 'A')],
        [ScadaPoint(5300, 'B'), ScadaPoint(5600, 'B')],
        [ScadaPoint(5400, 'C'), ScadaPoint(5700, 'C')],
      ]),
      const ScadaSection('Môi trường & giám sát', [
        'Thông số',
        'Trạng thái'
      ], [
        [ScadaPoint(1011, 'Nhiệt độ môi trường (°C)')],
        [ScadaPoint(3000, 'Rò điện', alarmStates)],
        [
          ScadaPoint(3001, 'Cửa khoang', {0: 'Đang mở', 1: 'Đang đóng'})
        ]
      ])
    ]);
  }
  if (['RMU', 'AIO'].contains(normalized)) {
    for (final incoming in [true, false]) {
      sections.add(ScadaSection(incoming ? 'Ngăn LBS 1' : 'Ngăn LBS 2', const [
        'Thông số',
        'Trạng thái'
      ], [
        [
          ScadaPoint(incoming ? 3118 : 3119, 'Điều khiển',
              const {0: 'REMOTE', 1: 'LOCAL'})
        ],
        [ScadaPoint(incoming ? 3101 : 3106, 'Dao cắt tải', switchStates)],
        [ScadaPoint(incoming ? 3100 : null, 'SF6', alarmStates)],
        [ScadaPoint(incoming ? 3105 : 3111, 'Sự cố cáp', alarmStates)],
        [ScadaPoint(incoming ? 3103 : 3108, 'Dao tiếp địa', switchStates)],
      ]));
      if (!incoming) {
        sections.add(const ScadaSection(
            'Đo lường LBS 2',
            ['Pha', 'I (A)', 'T (°C)'],
            [
              [ScadaPoint(null, 'A'), ScadaPoint(null, 'A')],
              [ScadaPoint(null, 'B'), ScadaPoint(null, 'B')],
              [ScadaPoint(null, 'C'), ScadaPoint(null, 'C')]
            ],
            tab: 'Ngăn LBS 2'));
      } else {
        sections.add(const ScadaSection('Đo lường LBS 1', [
          'Pha',
          'I (A)',
          'T (°C)'
        ], [
          [ScadaPoint(3301, 'A'), ScadaPoint(3305, 'A')],
          [ScadaPoint(3302, 'B'), ScadaPoint(3306, 'B')],
          [ScadaPoint(3303, 'C'), ScadaPoint(3307, 'C')]
        ]));
      }
    }
    sections.addAll([
      const ScadaSection('Ngăn cầu chì', [
        'Thông số',
        'Trạng thái'
      ], [
        [ScadaPoint(3112, 'Dao tải', switchStates)],
        [ScadaPoint(null, 'Sự cố cáp', alarmStates)],
        [
          ScadaPoint(null, 'Sấy', {0: 'Tắt', 1: 'Bật'})
        ],
        [ScadaPoint(3114, 'Tiếp địa', switchStates)],
        [ScadaPoint(3116, 'Cầu chì', alarmStates)]
      ]),
      const ScadaSection('Ngăn máy cắt', [
        'Thông số',
        'Trạng thái'
      ], [
        [ScadaPoint(3120, 'Máy cắt', switchStates)],
        [
          ScadaPoint(3122, 'Lò xo', {0: 'Hết', 1: 'Tích năng'})
        ],
        [ScadaPoint(3124, 'Cách ly', switchStates)],
        [ScadaPoint(3126, 'Tiếp địa', switchStates)],
        [ScadaPoint(3128, 'Relay trip', alarmStates)]
      ]),
      ScadaSection('Relay E0320S', const [
        'Dòng điện',
        'Sơ cấp (A)',
        'Thứ cấp (A)'
      ], [
        for (final (i, name)
            in ['Ia', 'Ib', 'Ic', 'In', '3I0', 'I1', 'I2'].indexed)
          [ScadaPoint(3408 + i, name), ScadaPoint(3400 + i, name)]
      ]),
      const ScadaSection('Tần số relay', [
        'Thông số',
        'Hz'
      ], [
        [ScadaPoint(3407, 'Tần số')]
      ])
    ]);
  }
  return sections;
}

/// Same monitoring address rules as SmartGrid config/taikhoan4/rtu-ioa.json.
/// Commands are a separate address space and do not identify monitoring bays.
List<ScadaSection> lbsProfileSections(List<DeviceReading> readings) {
  final indices = <int>{};
  for (final reading in readings) {
    final ioa = int.tryParse(reading.ioa);
    if (ioa == null) continue;
    if (ioa >= 0 && ioa <= 16383) indices.add(ioa ~/ 5);
    if (ioa >= 16385 && ioa <= 32767) indices.add((ioa - 16385) ~/ 29);
  }
  final sorted = indices.toList()..sort();
  return [
    for (final index in sorted) ...[
      ScadaSection(
          'Trạng thái LBS ${index + 1}',
          const ['Thông số', 'Trạng thái'],
          [
            [
              ScadaPoint(
                  index * 5, 'Dao cắt tải', const {1: 'CLOSE', 2: 'OPEN'})
            ],
            [
              ScadaPoint(index * 5 + 1, 'ES CLOSE', const {0: 'OFF', 1: 'ON'})
            ],
            [
              ScadaPoint(index * 5 + 2, 'ES OPEN', const {0: 'OFF', 1: 'ON'})
            ],
            [
              ScadaPoint(index * 5 + 3, 'Sự cố cáp',
                  const {0: 'Bình thường', 1: 'Có cảnh báo'})
            ],
            [ScadaPoint(index * 5 + 4, 'SF6', alarmStates)],
          ],
          tab: 'Ngăn LBS ${index + 1}'),
      ScadaSection(
          'Đo lường LBS ${index + 1}',
          const ['Pha', 'U (V)', 'I (A)', 'COSφ'],
          [
            for (final (phase, name) in ['A', 'B', 'C'].indexed)
              [
                ScadaPoint(16385 + index * 29 + phase, name),
                ScadaPoint(16385 + index * 29 + 3 + phase, name),
                ScadaPoint(16385 + index * 29 + 15 + phase, name),
              ]
          ],
          tab: 'Ngăn LBS ${index + 1}'),
      ScadaSection(
          'Công suất LBS ${index + 1}',
          const ['Pha', 'P (kW)', 'Q (kVAR)', 'S (kVA)'],
          [
            for (final (phase, name) in ['A', 'B', 'C'].indexed)
              [
                ScadaPoint(16385 + index * 29 + 6 + phase, name),
                ScadaPoint(16385 + index * 29 + 9 + phase, name),
                ScadaPoint(16385 + index * 29 + 12 + phase, name),
              ]
          ],
          tab: 'Ngăn LBS ${index + 1}'),
      ScadaSection(
          'Thông số tổng LBS ${index + 1}',
          const ['Thông số', 'Giá trị'],
          [
            for (final (offset, name) in [
              'Tổng P',
              'Tổng Q',
              'Tổng S',
              'COS tổng',
              'UAB (V)',
              'UBC (V)',
              'UAC (V)',
              'Tần số (Hz)',
              'Nhiệt độ',
              'U0 (V)',
              'I0 (A)',
            ].indexed)
              [ScadaPoint(16385 + index * 29 + 18 + offset, name)]
          ],
          tab: 'Ngăn LBS ${index + 1}'),
    ]
  ];
}

String scadaValue(ScadaPoint point, DeviceReading? reading) {
  final value = num.tryParse(reading?.value.trim() ?? '');
  if (value == null || !value.isFinite) return '—';
  if (point.states != null) return point.states![value] ?? '—';
  return value.toStringAsFixed(3);
}

String scadaTab(String title) => switch (title) {
      'Công suất' || 'Điện năng' => 'Công tơ tổng',
      'Khoang hạ thế' || 'Môi trường & giám sát' => 'Khoang hạ thế',
      'Ngăn LBS 1' || 'Đo lường LBS 1' => 'Ngăn LBS 1',
      'Ngăn máy cắt' || 'Relay E0320S' || 'Tần số relay' => 'Ngăn máy cắt',
      'THD điện áp & dòng điện' => 'Chất lượng điện năng',
      _ => title,
    };

class ScadaView extends StatefulWidget {
  final List<DeviceReading> readings;
  final String deviceType;
  final bool includeBays;
  const ScadaView(
      {super.key,
      this.includeBays = false,
      required this.readings,
      required this.deviceType});

  @override
  State<ScadaView> createState() => _ScadaViewState();
}

class _ScadaViewState extends State<ScadaView> {
  String? selectedTab;
  double swipeDistance = 0;
  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? _ScadaTablePalette.dark
        : _ScadaTablePalette.light;
    final readings = widget.readings;
    final deviceType = widget.deviceType;
    final values = {
      for (final r in readings)
        if (int.tryParse(r.ioa) != null) int.parse(r.ioa): r
    };
    final sections = scadaSections(deviceType, readings);
    if (widget.includeBays) sections.addAll(scadaSections('RMU'));

    // Show both status and measurement panels when the bay has a valid point.
    final activeBays = <String>{
      for (final section in sections)
        if (section.rows
            .expand((row) => row)
            .any((p) => scadaValue(p, values[p.ioa]) != '—'))
          section.tab ?? scadaTab(section.title)
    };
    final visible = sections.where((s) {
      final tab = s.tab ?? scadaTab(s.title);
      if (tab.startsWith('Ngăn ')) return activeBays.contains(tab);
      return s.title != 'THD điện áp & dòng điện' &&
          s.rows.expand((r) => r).any((p) => values.containsKey(p.ioa));
    }).toList();
    final tabs =
        visible.map((s) => (s.tab ?? scadaTab(s.title))).toSet().toList();
    if (!tabs.contains(selectedTab)) selectedTab = tabs.firstOrNull;
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => swipeDistance = 0,
        onHorizontalDragUpdate: (event) => swipeDistance += event.delta.dx,
        onHorizontalDragEnd: (event) {
          if (tabs.length < 2 ||
              (swipeDistance.abs() < 48 &&
                  (event.primaryVelocity ?? 0).abs() < 450)) return;
          final next =
              tabs.indexOf(selectedTab!) + (swipeDistance < 0 ? 1 : -1);
          if (next >= 0 && next < tabs.length)
            setState(() => selectedTab = tabs[next]);
        },
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (tabs.isNotEmpty)
            DefaultTabController(
                key: ValueKey((tabs.join('|'), selectedTab)),
                length: tabs.length,
                initialIndex: tabs.indexOf(selectedTab!),
                child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    onTap: (i) => setState(() {
                          selectedTab = tabs[i];
                        }),
                    tabs: [for (final title in tabs) Tab(text: title)])),
          for (final section in visible
              .where((s) => (s.tab ?? scadaTab(s.title)) == selectedTab))
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Panel(Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.bolt,
                            size: 19,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 6),
                        Expanded(child: heading(section.title))
                      ]),
                      const SizedBox(height: 12),
                      if (section.rows.first.first.states != null)
                        for (var start = 0;
                            start < section.rows.length;
                            start += 3)
                          Padding(
                              padding:
                                  EdgeInsets.only(top: start == 0 ? 0 : 12),
                              child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final row
                                        in section.rows.skip(start).take(3))
                                      Expanded(
                                          child: _status(context, row.first,
                                              values[row.first.ioa])),
                                    if (section.rows.length - start < 3)
                                      Spacer(
                                          flex: 3 -
                                              (section.rows.length - start)),
                                  ]))
                      else
                        LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                            minWidth: constraints.maxWidth),
                                        child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: DataTable(
                                                horizontalMargin: 8,
                                                columnSpacing: 14,
                                                dataTextStyle: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(fontSize: 13),
                                                headingRowHeight: 40,
                                                dataRowMinHeight: 58,
                                                dataRowMaxHeight: 70,
                                                dividerThickness: .7,
                                                headingRowColor:
                                                    WidgetStatePropertyAll(
                                                        palette.header),
                                                headingTextStyle: TextStyle(
                                                    color: palette.headerText,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: .5),
                                                border: TableBorder(
                                                    left: BorderSide(
                                                        color: palette.grid),
                                                    right: BorderSide(
                                                        color: palette.grid),
                                                    top: BorderSide(
                                                        color: palette.grid),
                                                    bottom:
                                                        BorderSide(color: palette.grid),
                                                    horizontalInside: BorderSide(color: palette.grid.withValues(alpha: .7)),
                                                    verticalInside: BorderSide(color: palette.grid.withValues(alpha: .5))),
                                                columns: [
                                                  for (final col
                                                      in section.columns)
                                                    DataColumn(label: Text(col))
                                                ],
                                                rows: [
                                                  for (final (rowIndex, row)
                                                      in section.rows.indexed)
                                                    DataRow(
                                                        color: WidgetStatePropertyAll(
                                                            rowIndex.isEven
                                                                ? palette.row
                                                                : palette
                                                                    .alternate),
                                                        cells: [
                                                          DataCell(Text(
                                                              row.first.label,
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: phaseColors[row
                                                                        .first
                                                                        .label] ??
                                                                    palette
                                                                        .value,
                                                                fontSize: 13,
                                                              ))),
                                                          for (final point
                                                              in row)
                                                            DataCell(
                                                                _technicalValue(
                                                                    point,
                                                                    values[point
                                                                        .ioa],
                                                                    palette))
                                                        ])
                                                ]))))),
                    ]))),
          const SizedBox(height: 12),
          ExpansionTile(
              tilePadding: EdgeInsets.zero,
              initiallyExpanded: visible.isEmpty,
              title: const Text('Tất cả thông số IOA'),
              children: [
                for (final r in readings)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.name),
                      subtitle: Text('IOA ${r.ioa} • ${r.time}'),
                      trailing: Text(r.value,
                          style: const TextStyle(fontWeight: FontWeight.bold)))
              ])
        ]));
  }
}

Widget _technicalValue(
    ScadaPoint point, DeviceReading? reading, _ScadaTablePalette palette) {
  final value = scadaValue(point, reading);
  final timestamp = reading?.time;
  final color = point.states != null
      ? value == 'Có cảnh báo'
          ? palette.alert
          : palette.value
      : phaseColors[point.label] ?? palette.value;
  return Tooltip(
      message: point.ioa == null
          ? 'Chưa cấu hình IOA'
          : 'IOA ${point.ioa} • ${timestamp != null && timestamp.isNotEmpty ? timestamp : 'Chưa có thời gian'}',
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(value,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()])),
            if (point.ioa != null)
              Text(_shortScadaTime(timestamp),
                  style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      letterSpacing: .2,
                      color: palette.accent))
          ]));
}

String _shortScadaTime(String? timestamp) {
  final value = timestamp?.trim();
  if (value == null || value.isEmpty) return '—';
  final local = RegExp(r'^(\d{1,2})/(\d{1,2})/\d{4}[ T](\d{1,2}):(\d{2})')
      .firstMatch(value);
  if (local != null) {
    return '${local.group(1)!.padLeft(2, '0')}/${local.group(2)!.padLeft(2, '0')} '
        '${local.group(3)!.padLeft(2, '0')}:${local.group(4)}';
  }
  final iso =
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})').firstMatch(value);
  if (iso != null) {
    return '${iso.group(3)}/${iso.group(2)} ${iso.group(4)}:${iso.group(5)}';
  }
  return '—';
}

Widget _status(BuildContext context, ScadaPoint point, DeviceReading? reading) {
  final value = scadaValue(point, reading);
  final (icon, color) = switch (value) {
    'Có cảnh báo' => (Icons.warning_rounded, Colors.red),
    'Bình thường' => (Icons.check_circle, Colors.green),
    'OPEN' => (Icons.toggle_off, Colors.green),
    'CLOSE' => (Icons.toggle_on, Colors.red),
    'REMOTE' => (Icons.settings_remote, Colors.blue),
    'LOCAL' => (Icons.touch_app, Colors.orange),
    'Tích năng' => (Icons.battery_full, Colors.green),
    'Hết' => (Icons.battery_alert, Colors.orange),
    'ON' || 'Bật' => (Icons.power_settings_new, Colors.green),
    'OFF' || 'Tắt' => (Icons.power_settings_new, Colors.grey),
    _ => (Icons.help_outline, Colors.grey)
  };
  return Tooltip(
      message: point.ioa == null
          ? 'Chưa cấu hình IOA'
          : 'IOA ${point.ioa} • ${reading?.time ?? "Chưa có dữ liệu"}',
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(children: [
            Icon(icon, size: 32, color: color),
            Text(point.label, textAlign: TextAlign.center),
            Text(value == '—' ? 'Chưa rõ' : value,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall)
          ])));
}
