import 'electrical.dart';
import 'package:material_ui/material_ui.dart';
import 'domain.dart';
import 'components.dart';

class IncidentView extends StatefulWidget {
  final Site site;
  final Incident event;
  final GridRepository repository;
  final ValueChanged<Asset> open;
  final ValueChanged<Incident> changed;
  final bool localOnly;
  const IncidentView(
      this.site, this.event, this.repository, this.open, this.changed,
      {super.key, this.localOnly = false});
  @override
  State<IncidentView> createState() => _IncidentViewState();
}

class _IncidentViewState extends State<IncidentView> {
  bool busy = false;
  final note = TextEditingController();
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final a =
        widget.site.assets.where((asset) => asset.id == e.device).firstOrNull;
    final action = switch (e.stage) {
      Stage.open => 'Tiếp nhận',
      Stage.accepted => 'Giao việc',
      Stage.assigned => 'Xác minh kết quả',
      Stage.verified => 'Đóng phiếu',
      Stage.closed => ''
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading(e.title),
      line(e.id, e.time),
      Text(e.detail),
      const SizedBox(height: 14),
      if (a == null)
        line('Điểm đo', e.device)
      else
        link(a.name, a.id, a.module.icon, () => widget.open(a)),
      heading('Nhật ký xử lý'),
      line('Trạng thái', e.stage.label),
      if (e.assignee != null) line('Đội phụ trách', e.assignee!),
      for (final entry in e.history)
        ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(entry)),
      if (action.isNotEmpty &&
          a != null &&
          widget.site.allows(a, e.needed)) ...[
        const SizedBox(height: 12),
        TextField(
            controller: note,
            decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: e.stage == Stage.accepted
                    ? 'Đội phụ trách'
                    : 'Ghi chú xử lý')),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: busy
                ? null
                : () async {
                    final text = note.text.trim();
                    if (text.isEmpty && e.stage != Stage.open) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Vui lòng nhập thông tin xử lý.')));
                      return;
                    }
                    setState(() => busy = true);
                    try {
                      final assignee = e.stage == Stage.accepted ? text : null;
                      final result = widget.localOnly
                          ? e.advance('$action $text'.trim(),
                              assignee: assignee)
                          : await widget.repository.advance(
                              widget.site.id, e, '$action $text',
                              assignee: assignee);
                      if (mounted) {
                        note.clear();
                        widget.changed(result);
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Không cập nhật được phiếu. Hãy tải lại.')));
                      }
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: Text(action))
      ]
    ]);
  }
}

Future<String?> askReason(BuildContext context, Asset a, Site site) async {
  String reason = '';
  return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
              title: Text(a.command!),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                StatusMark(a.status),
                Text(
                    '${site.title} • ${a.id}\n${site.updated}\nChỉ tạo đề nghị mô phỏng. Không điều khiển thiết bị.'),
                TextField(
                    onChanged: (v) => reason = v.trim(),
                    decoration:
                        const InputDecoration(labelText: 'Lý do yêu cầu'))
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Hủy')),
                FilledButton(
                    onPressed: () {
                      if (reason.isNotEmpty) Navigator.pop(ctx, reason);
                    },
                    child: const Text('Tạo đề nghị'))
              ]));
}
