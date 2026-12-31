import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../notifications/notifications.dart';

class PersonalAccountView extends StatelessWidget {
  final String displayName;
  final String accountType;
  final String? username;
  final Widget? avatar;
  final List<Widget> sections;

  const PersonalAccountView({
    super.key,
    required this.displayName,
    required this.accountType,
    this.username,
    this.avatar,
    this.sections = const [],
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [scheme.primaryContainer, scheme.surfaceContainer],
              ),
            ),
            child: Row(
              children: [
                avatar ??
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: scheme.primary,
                      child: Icon(Icons.person_outline,
                          color: scheme.onPrimary, size: 28),
                    ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(accountType,
                          style: Theme.of(context).textTheme.bodyMedium),
                      if (username != null && username!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(username!,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                      const SizedBox(height: 8),
                      Text('$appName • $appVersion',
                          style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        PersonalAccountSection(
            title: 'Thông báo',
            icon: Icons.notifications_outlined,
            children: [
              NotificationSettingsTile(controller: pushNotifications)
            ]),
        ...sections,
      ],
    );
  }
}

class PersonalAccountSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const PersonalAccountSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: scheme.surfaceContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Icon(icon, color: scheme.primary, size: 20),
                const SizedBox(width: 10),
                Text(title,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          ...children,
        ],
      ),
    );
  }
}
