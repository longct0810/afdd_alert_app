import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'domain.dart';
import 'ami_tickets.dart';
import 'stations_repository.dart';

class AmiMeterPoint {
  final Asset asset;
  final bool? connected;
  final bool? hasTodayData;
  final String? connectionCode;
  final MeterIdentifierType? identifierType;

  const AmiMeterPoint(
      {required this.asset,
      required this.connected,
      required this.hasTodayData,
      this.connectionCode,
      this.identifierType = MeterIdentifierType.meterId});

  factory AmiMeterPoint.fromAsset(Asset asset) {
    final readings = asset.readings;
    bool? yesNo(String? value) => switch (value?.toLowerCase()) {
          'có' || 'có dữ liệu' || 'trực tuyến' => true,
          'mất kết nối' || 'không' || 'chưa có dữ liệu' => false,
          _ => null,
        };
    return AmiMeterPoint(
      asset: asset,
      connected: yesNo(readings['Kết nối']),
      hasTodayData: yesNo(readings['Dữ liệu hôm nay']),
    );
  }

  factory AmiMeterPoint.fromMissingMeter(AmiMissingMeter meter) {
    final name =
        meter.customerName.isEmpty ? 'Điểm đo ${meter.id}' : meter.customerName;
    return AmiMeterPoint(
      asset: Asset(
          meter.id, name, Module.meter, 'AMI', 'Chưa có dữ liệu hôm nay', {
        'Kết nối': meter.connectionCode ?? 'Chưa rõ',
        'Dữ liệu hôm nay': 'Chưa có dữ liệu',
      }, const []),
      connected: null,
      hasTodayData: false,
      identifierType: meter.canonicalMeterId != null
          ? MeterIdentifierType.meterId
          : meter.meterNumber.isNotEmpty
              ? MeterIdentifierType.meterNumber
              : meter.meterCode?.isNotEmpty == true
                  ? MeterIdentifierType.meterCode
                  : null,
      connectionCode: meter.connectionCode,
    );
  }

  String get connectionLabel => connectionCode == null
      ? switch (connected) {
          true => 'Trực tuyến',
          false => 'Mất kết nối',
          null => 'Chưa rõ kết nối'
        }
      : 'Mã kết nối: $connectionCode';
}

class AmiOverview extends StatefulWidget {
  final Site site;
  final ValueChanged<AmiMeterPoint> createTicket;
  final StationsRepository? repository;
  final int dataRevision;
  final bool? canCreateTicket;
  final List<Incident> tickets;
  final ValueChanged<Incident>? openTicket;
  const AmiOverview(
      {super.key,
      required this.site,
      required this.createTicket,
      this.repository,
      this.dataRevision = 0,
      this.canCreateTicket,
      this.tickets = const [],
      this.openTicket});

  @override
  State<AmiOverview> createState() => _AmiOverviewState();
}

class _AmiOverviewState extends State<AmiOverview> {
  int reportRequestId = 0;
  int meterRequestId = 0;
  AmiQualityReport? report;
  AmiQualityGroup? selectedGroup;
  List<AmiMissingMeter> missingMeters = [];
  bool loading = true;
  bool loadingMeters = false;
  String? loadError;
  String? meterError;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  @override
  void didUpdateWidget(covariant AmiOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dataRevision != oldWidget.dataRevision ||
        widget.repository != oldWidget.repository ||
        widget.site.id != oldWidget.site.id) {
      _loadReport();
    }
  }

  Future<void> _loadReport() async {
    final requestId = ++reportRequestId;
    meterRequestId++;
    final repository = widget.repository;
    if (repository == null) {
      setState(() {
        report = null;
        selectedGroup = null;
        missingMeters = [];
        loading = false;
        loadError = null;
        meterError = null;
      });
      return;
    }
    setState(() {
      loading = true;
      loadError = null;
      meterError = null;
    });
    try {
      final requestAt = DateTime.now();
      final result = await repository.loadAmiQualityReport(at: requestAt);
      if (!mounted || requestId != reportRequestId) return;
      final selected =
          result.groups.where((group) => group.noDataCount > 0).firstOrNull ??
              result.groups.firstOrNull ??
              result.units.firstOrNull;
      final cursor = result.groups.isEmpty ? 'cv_2' : 'cv_1';
      var missing = <AmiMissingMeter>[];
      String? pointsLoadError;
      if (selected != null) {
        try {
          missing = await repository.loadAmiMissingData(
              selected.categoryId, requestAt,
              cursor: cursor);
        } on Exception catch (error) {
          pointsLoadError = error.toString();
        }
      }
      if (!mounted || requestId != reportRequestId) return;
      setState(() {
        report = result;
        selectedGroup = selected;
        missingMeters = missing;
        loading = false;
        meterError = pointsLoadError;
      });
    } on Exception catch (error) {
      if (!mounted || requestId != reportRequestId) return;
      setState(() {
        loading = false;
        loadError = error.toString();
      });
    }
  }

  Future<void> _selectGroup(AmiQualityGroup group) async {
    final requestId = ++meterRequestId;
    setState(() {
      selectedGroup = group;
      loadingMeters = true;
      meterError = null;
      missingMeters = [];
    });
    try {
      final requestAt = DateTime.now();
      final result = await widget.repository!
          .loadAmiMissingData(group.categoryId, requestAt, cursor: 'cv_1');
      if (!mounted || requestId != meterRequestId) return;
      setState(() {
        missingMeters = result;
        loadingMeters = false;
      });
    } on Exception catch (error) {
      if (!mounted || requestId != meterRequestId) return;
      setState(() {
        loadingMeters = false;
        meterError = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.repository != null) return _buildLive();

    final points = widget.site
        .devices(Module.meter)
        .where((asset) => asset.readings.containsKey('Dữ liệu hôm nay'))
        .map(AmiMeterPoint.fromAsset)
        .toList();
    final knownPoints = points
        .where((point) => point.connected != null && point.hasTodayData != null)
        .toList();
    final knownCount = knownPoints.length;
    final connectionKnown = points.where((point) => point.connected != null);
    final dataKnown = points.where((point) => point.hasTodayData != null);
    final connectedCount =
        connectionKnown.where((point) => point.connected == true).length;
    final dataCount =
        dataKnown.where((point) => point.hasTodayData == true).length;
    final hasNoData =
        points.where((point) => point.hasTodayData == false).toList();

    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withBlockSpacing([
          heading('Tình trạng điểm đo hôm nay'),
          if (knownCount == 0)
            const Panel(Text(
                'Chưa có trạng thái kết nối và dữ liệu theo từng điểm đo để tổng hợp.'))
          else ...[
            Panel(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.site.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 12),
                  Row(children: [
                    SizedBox(
                        width: 130,
                        height: 130,
                        child: CustomPaint(
                            painter: _AmiPiePainter(
                                withData: knownPoints
                                    .where(
                                        (point) => point.hasTodayData == true)
                                    .length,
                                noData: knownPoints
                                    .where(
                                        (point) => point.hasTodayData == false)
                                    .length),
                            child: Center(
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                  Text('$knownCount',
                                      style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800)),
                                  const Text('điểm đo',
                                      style: TextStyle(fontSize: 11))
                                ])))),
                    const SizedBox(width: 16),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          _LegendRow(
                              'Có dữ liệu',
                              Colors.teal,
                              knownPoints
                                  .where((p) => p.hasTodayData == true)
                                  .length),
                          _LegendRow(
                              'Chưa có dữ liệu',
                              Colors.orange,
                              knownPoints
                                  .where((p) => p.hasTodayData == false)
                                  .length),
                          const Divider(height: 20),
                          Text(
                              'Kết nối: $connectedCount/${connectionKnown.length}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text('Có dữ liệu: $dataCount/${dataKnown.length}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ]))
                  ]),
                ])),
            heading('Điểm đo chưa có dữ liệu trong ngày'),
            if (hasNoData.isEmpty)
              const Panel(Text('Tất cả điểm đo đã có dữ liệu hôm nay.')),
            for (final point in hasNoData)
              _MissingMeterCard(
                  point: point, onCreate: () => widget.createTicket(point)),
            if (widget.tickets.isNotEmpty) ...[
              heading('Phiếu yêu cầu gần đây'),
              for (final ticket in widget.tickets.take(3))
                AmiTicketCard(
                    incident: ticket,
                    onTap: () => widget.openTicket?.call(ticket))
            ],
          ],
          if (points.isEmpty && knownCount == 0)
            const Panel(
                Text('Chưa có danh sách điểm đo AMI trong phạm vi đơn vị.')),
        ]));
  }

  Widget _buildLive() {
    if (loading && report == null) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    }
    if (report == null && loadError != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('Tình trạng điểm đo hôm nay'),
        Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Không tải được thống kê AMI: $loadError'),
          const SizedBox(height: 8),
          FilledButton.icon(
              onPressed: _loadReport,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'))
        ]))
      ]);
    }
    final currentReport = report;
    final selected = selectedGroup;
    if (currentReport == null) {
      return const Panel(Text('Chưa có dữ liệu thống kê AMI.'));
    }
    final unit =
        currentReport.units.firstOrNull ?? currentReport.groups.firstOrNull;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withBlockSpacing([
          Row(children: [
            Expanded(child: heading('Tỉ lệ kết nối và có dữ liệu')),
            IconButton(
                tooltip: 'Làm mới thống kê',
                onPressed: _loadReport,
                icon: const Icon(Icons.refresh))
          ]),
          if (loading)
            const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(minHeight: 2)),
          if (loadError != null)
            Panel(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                  'Chưa cập nhật được dữ liệu mới. Đang hiển thị dữ liệu trước đó.'),
              Text(loadError!, style: Theme.of(context).textTheme.bodySmall),
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                      onPressed: _loadReport,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại')))
            ])),
          if (unit != null) _AmiQualityPanel(summary: unit),
          if (currentReport.groups.isNotEmpty) ...[
            heading('Đơn vị / danh mục'),
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final group in currentReport.groups)
                    Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                            label: Text(group.name),
                            selected: group.categoryId == selected?.categoryId,
                            onSelected: (_) => _selectGroup(group)))
                ])),
            for (final group in currentReport.groups)
              _AmiGroupSummary(group: group),
          ],
          heading('Điểm đo chưa có dữ liệu trong ngày'),
          if (selected == null)
            const Panel(
                Text('Không có danh mục điểm đo trong phạm vi tài khoản.'))
          else if (loadingMeters)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator()))
          else if (meterError != null)
            Panel(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Không tải được danh sách điểm đo: $meterError'),
                  TextButton(
                      onPressed: () => _selectGroup(selected),
                      child: const Text('Thử lại'))
                ]))
          else if (missingMeters.isEmpty)
            const Panel(Text('Không có điểm đo thiếu dữ liệu trong ngày.'))
          else
            for (final meter in missingMeters) _liveMissingMeter(meter),
          if (widget.tickets.isNotEmpty) ...[
            heading('Phiếu yêu cầu gần đây'),
            for (final ticket in widget.tickets.take(3))
              AmiTicketCard(
                  incident: ticket,
                  onTap: () => widget.openTicket?.call(ticket))
          ],
        ]));
  }

  Widget _liveMissingMeter(AmiMissingMeter meter) {
    final point = AmiMeterPoint.fromMissingMeter(meter);
    final type = point.identifierType;
    final canonical = type == null
        ? null
        : widget.repository!.confirmedMeterId(type, point.asset.id);
    final ticket = canonical == null
        ? null
        : widget.tickets
            .where((ticket) =>
                ticket.device == canonical && ticket.stage != Stage.closed)
            .firstOrNull;
    return _MissingMeterCard(
        point: point,
        ticket: ticket,
        onOpen: ticket == null || widget.openTicket == null
            ? null
            : () => widget.openTicket!(ticket),
        onCreate: widget.canCreateTicket == true && type != null
            ? () => widget.createTicket(point)
            : null);
  }
}

class _LegendRow extends StatelessWidget {
  final String label;
  final Color color;
  final int count;
  const _LegendRow(this.label, this.color, this.count);

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 7),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
        Text('$count', style: const TextStyle(fontWeight: FontWeight.w700))
      ]));
}

class _AmiQualityPanel extends StatelessWidget {
  final AmiQualityGroup summary;
  const _AmiQualityPanel({required this.summary});

  @override
  Widget build(BuildContext context) {
    final totalPoints = summary.totalPoints < 0 ? 0 : summary.totalPoints;
    final successfulReads =
        summary.successfulReads.clamp(0, totalPoints).toInt();
    final noData = totalPoints - successfulReads;
    return Panel(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(summary.name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      const SizedBox(height: 12),
      Row(children: [
        SizedBox(
            width: 130,
            height: 130,
            child: CustomPaint(
                painter:
                    _AmiPiePainter(withData: successfulReads, noData: noData),
                child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${summary.totalPoints}',
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w800)),
                  const Text('điểm đo', style: TextStyle(fontSize: 11))
                ])))),
        const SizedBox(width: 16),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _LegendRow('Có dữ liệu', Colors.teal, successfulReads),
          _LegendRow('Chưa có dữ liệu', Colors.orange, noData),
          const Divider(height: 20),
          Text('Tỉ lệ có dữ liệu: ${_amiPercentText(summary.dataPercent)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Tỉ lệ kết nối: ${_amiPercentText(summary.onlinePercent)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('Kết nối: ${summary.onlineCount}/${summary.totalPoints}',
              style: Theme.of(context).textTheme.bodySmall)
        ]))
      ])
    ]));
  }
}

class _AmiGroupSummary extends StatelessWidget {
  final AmiQualityGroup group;
  const _AmiGroupSummary({required this.group});

  @override
  Widget build(BuildContext context) =>
      Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(group.name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 10),
        _AmiRatioBar(
            key: ValueKey('ami-data-ratio-${group.categoryId}'),
            label: 'Có dữ liệu (${group.successfulReads}/${group.totalPoints})',
            percent: group.dataPercent,
            color: Colors.teal),
        const SizedBox(height: 10),
        _AmiRatioBar(
            key: ValueKey('ami-no-data-ratio-${group.categoryId}'),
            label:
                'Chưa có dữ liệu (${group.noDataCount}/${group.totalPoints})',
            percent: group.dataPercent == null
                ? null
                : (100 - group.dataPercent!).clamp(0, 100).toDouble(),
            color: Colors.orange)
      ]));
}

class _AmiRatioBar extends StatelessWidget {
  final String label;
  final double? percent;
  final Color color;

  const _AmiRatioBar(
      {super.key,
      required this.label,
      required this.percent,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final normalizedPercent = percent?.clamp(0, 100).toDouble();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
        Text(_amiPercentText(percent),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))
      ]),
      const SizedBox(height: 5),
      if (normalizedPercent == null)
        Text('Chưa có tỷ lệ', style: Theme.of(context).textTheme.bodySmall)
      else
        ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: normalizedPercent / 100,
                minHeight: 8,
                color: color,
                backgroundColor: color.withValues(alpha: 0.16)))
    ]);
  }
}

String _amiPercentText(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(2).replaceAll('.', ',')}%';

class _MissingMeterCard extends StatelessWidget {
  final AmiMeterPoint point;
  final VoidCallback? onCreate;
  final VoidCallback? onOpen;
  final Incident? ticket;
  const _MissingMeterCard(
      {required this.point, this.onCreate, this.onOpen, this.ticket});

  @override
  Widget build(BuildContext context) =>
      Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.speed_outlined, color: Colors.orange)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(point.asset.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 3),
                Text(
                    '${point.identifierType?.label ?? 'Định danh chưa xác định'}: ${point.asset.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall)
              ])),
          const SizedBox(width: 8),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20)),
              child: const Text('Thiếu dữ liệu',
                  style: TextStyle(
                      color: Colors.deepOrange,
                      fontSize: 11,
                      fontWeight: FontWeight.w700)))
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Icon(Icons.wifi_tethering_outlined,
              size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 7),
          Expanded(
              child: Text(point.connectionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall))
        ]),
        const SizedBox(height: 12),
        if (onOpen != null)
          OutlinedButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.assignment_outlined),
              label: Text('Mở phiếu: ${ticket!.stage.label}'))
        else if (onCreate != null)
          FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.assignment_add),
              label: const Text('Tạo phiếu yêu cầu xử lý'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44)))
      ]));
}

class _AmiPiePainter extends CustomPainter {
  final int withData, noData;
  const _AmiPiePainter({required this.withData, required this.noData});

  @override
  void paint(Canvas canvas, Size size) {
    final values = [withData, noData];
    final colors = [Colors.teal, Colors.orange];
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return;
    final bounds = Offset.zero & size;
    final rect = bounds.deflate(8);
    var start = -math.pi / 2;
    for (final (index, value) in values.indexed) {
      if (value == 0) continue;
      final sweep = 2 * math.pi * value / total;
      canvas.drawArc(
          rect,
          start,
          sweep,
          false,
          Paint()
            ..color = colors[index]
            ..style = PaintingStyle.stroke
            ..strokeWidth = 19
            ..strokeCap = StrokeCap.butt);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_AmiPiePainter oldDelegate) =>
      withData != oldDelegate.withData || noData != oldDelegate.noData;
}

List<Widget> _withBlockSpacing(List<Widget> children) => [
      for (final (index, child) in children.indexed) ...[
        child,
        if (index < children.length - 1) const SizedBox(height: 12)
      ]
    ];

class AmiTicketRequest {
  final String description;
  const AmiTicketRequest(this.description);
}

Future<AmiTicketRequest?> requestAmiTicket(
    BuildContext context, AmiMeterPoint point,
    {required bool localOnly, String? initialDescription}) {
  return showModalBottomSheet<AmiTicketRequest>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AmiTicketRequestSheet(
          point: point,
          localOnly: localOnly,
          initialDescription: initialDescription));
}

class _AmiTicketRequestSheet extends StatefulWidget {
  final AmiMeterPoint point;
  final bool localOnly;
  final String? initialDescription;
  const _AmiTicketRequestSheet(
      {required this.point, required this.localOnly, this.initialDescription});

  @override
  State<_AmiTicketRequestSheet> createState() => _AmiTicketRequestSheetState();
}

class _AmiTicketRequestSheetState extends State<_AmiTicketRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();

  @override
  void initState() {
    super.initState();
    _description.text = widget.initialDescription ?? '';
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Form(
          key: _formKey,
          child: SingleChildScrollView(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                Text('Tạo phiếu yêu cầu xử lý',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                    '${widget.point.asset.name} • ${widget.point.identifierType?.label ?? 'Định danh'}: ${widget.point.asset.id}'),
                const SizedBox(height: 8),
                Text(
                    widget.localOnly
                        ? 'Đang ở chế độ dữ liệu mẫu; phiếu chỉ lưu trong phiên ứng dụng.'
                        : 'Phiếu sẽ được lưu trên hệ thống SmartGrid và có thể theo dõi tiến độ xử lý.',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _description,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                        labelText: 'Mô tả yêu cầu',
                        hintText:
                            'Kiểm tra kết nối và khôi phục dữ liệu công tơ',
                        border: OutlineInputBorder()),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nhập mô tả xử lý'
                        : null),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      Navigator.pop(
                          context, AmiTicketRequest(_description.text.trim()));
                    },
                    child: const Text('Tạo phiếu')),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Hủy'))
              ]))));
}
