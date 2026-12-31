import 'package:material_ui/material_ui.dart';

import 'domain.dart';

class IncidentHistory extends StatelessWidget {
  final Incident incident;
  const IncidentHistory(this.incident, {super.key});

  @override
  Widget build(BuildContext context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: incident.historyEvents.isNotEmpty
          ? [
              for (final event in incident.historyEvents)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history),
                    title: Text(event.action),
                    subtitle: Text([
                      if (event.note.isNotEmpty) event.note,
                      'Tài khoản ${event.actorId} • ${incidentTime(event.createdAt.toIso8601String())}'
                    ].join('\n')))
            ]
          : [
              for (final entry in incident.history)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history),
                    title: Text(entry))
            ]);
}
