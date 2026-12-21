import 'package:material_ui/material_ui.dart';
import 'components.dart';
import 'scada_view.dart';
import 'scada_charts.dart';
import 'stations_repository.dart';

class DeviceTelemetry extends StatefulWidget {
  final StationsRepository repository;
  final String? rmuId;
  final bool chartsOnly;
  final int refreshVersion;
  final String stationCode, deviceId, deviceType;
  const DeviceTelemetry(
      {super.key,
      required this.repository,
      required this.stationCode,
      required this.deviceId,
      this.rmuId,
      this.deviceType = '',
      this.chartsOnly = false,
      this.refreshVersion = 0});

  @override
  State<DeviceTelemetry> createState() => _DeviceTelemetryState();
}

class _DeviceTelemetryState extends State<DeviceTelemetry> {
  List<DeviceReading>? readings;
  Object? error;
  bool loading = true;
  int requestVersion = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload({bool reset = false}) async {
    if (loading && requestVersion > 0 && !reset) return;
    final version = ++requestVersion;
    setState(() {
      loading = true;
      error = null;
      if (reset) readings = null;
    });
    try {
      final result = widget.rmuId != null
          ? await widget.repository.loadSnapshot(
              widget.stationCode, widget.deviceId, rmuId: widget.rmuId)
          : await widget.repository
              .loadDeviceData(widget.stationCode, widget.deviceId);
      if (!mounted || version != requestVersion) return;
      setState(() {
        readings = result;
      });
    } catch (failure) {
      if (!mounted || version != requestVersion) return;
      setState(() {
        error = failure;
        // Do not retain data after access is revoked.
        if (failure is StationApiException &&
            [401, 403].contains(failure.status)) {
          readings = null;
        }
      });
    } finally {
      if (mounted && version == requestVersion) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant DeviceTelemetry oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changedDevice = oldWidget.rmuId != widget.rmuId ||
        oldWidget.stationCode != widget.stationCode ||
        oldWidget.deviceId != widget.deviceId ||
        oldWidget.repository != widget.repository;
    if (changedDevice || oldWidget.refreshVersion != widget.refreshVersion) {
      reload(reset: changedDevice);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading(widget.chartsOnly ? 'Biểu đồ thiết bị' : 'Dữ liệu thiết bị'),
        SizedBox(
            height: 3,
            child: loading && readings != null
                ? const LinearProgressIndicator(minHeight: 2)
                : null),
        // Keep the content in the same widget slot during refreshes.
        if (readings != null)
          readings!.isEmpty
              ? const Text('Chưa có dữ liệu cho thiết bị này.')
              : widget.chartsOnly
                  ? ScadaCharts(
                      readings: readings!, deviceType: widget.deviceType)
                  : ScadaView(
                      includeBays: widget.rmuId != null,
                      readings: readings!,
                      deviceType: widget.deviceType)
        else if (loading)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator())),
        if (error != null)
          Text(
              readings == null
                  ? 'Không tải được dữ liệu. $error'
                  : 'Chưa cập nhật được dữ liệu. Đang hiển thị bản ghi trước. $error',
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        TextButton.icon(
            onPressed: loading ? null : reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Tải lại dữ liệu')),
      ]));
}
