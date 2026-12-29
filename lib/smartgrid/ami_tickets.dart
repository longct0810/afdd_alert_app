import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'domain.dart';

class AmiTicketCard extends StatelessWidget {
  final Incident incident;
  final VoidCallback onTap;

  const AmiTicketCard({
    super.key,
    required this.incident,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (incident.stage) {
      Stage.open => Colors.orange,
      Stage.accepted => Colors.blue,
      Stage.assigned => Colors.deepOrange,
      Stage.verified => Colors.teal,
      Stage.closed => Colors.blueGrey
    };
    final description = incident.detail.split('\n').first.trim();
    return Panel(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(
                    incident.stage == Stage.closed
                        ? Icons.assignment_turned_in_outlined
                        : Icons.assignment_outlined,
                    color: color)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(incident.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('#${incident.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall)
                ])),
            const SizedBox(width: 8),
            Container(
                constraints: const BoxConstraints(maxWidth: 112),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(incident.stage.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)))
          ]),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium)
          ],
          const Divider(height: 24),
          Row(children: [
            Icon(Icons.schedule, size: 16, color: color),
            const SizedBox(width: 6),
            Flexible(
                child: Text(incidentTime(incident.time),
                    style: Theme.of(context).textTheme.bodySmall)),
            const Spacer(),
            Text('Xem phiếu',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 18, color: Theme.of(context).colorScheme.primary)
          ])
        ]),
        key: ValueKey('ami-ticket-${incident.id}'),
        tap: onTap,
        tint: color.withValues(alpha: .025));
  }
}
