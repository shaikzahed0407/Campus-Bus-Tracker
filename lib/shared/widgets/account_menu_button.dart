import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';

class AccountMenuAction {
  const AccountMenuAction({
    required this.value,
    required this.label,
    required this.icon,
    required this.onSelected,
    this.isDestructive = false,
  });

  final String value;
  final String label;
  final IconData icon;
  final VoidCallback onSelected;
  final bool isDestructive;
}

class AccountMenuButton extends StatelessWidget {
  const AccountMenuButton({
    super.key,
    required this.profile,
    required this.onLogout,
    this.extraActions = const [],
  });

  final UserProfile profile;
  final VoidCallback onLogout;
  final List<AccountMenuAction> extraActions;

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Campus Bus Tracker'),
        content: const Text(
          'Live morning pickup bus tracking for students, drivers, and admins.\n\n'
          'Version: 1.0.0\n'
          'Maps: OpenStreetMap + OSRM road routing',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName =
        profile.fullName.isNotEmpty ? profile.fullName : profile.identifier;

    return PopupMenuButton<String>(
      tooltip: 'Account menu',
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) {
        if (value == '__logout__') {
          onLogout();
          return;
        }
        if (value == '__about__') {
          _showAboutDialog(context);
          return;
        }
        for (final action in extraActions) {
          if (action.value == value) {
            action.onSelected();
            return;
          }
        }
      },
      itemBuilder: (context) {
        return [
          PopupMenuItem<String>(
            enabled: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  '${profile.identifier} · ${profile.role.name.toUpperCase()}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          for (final action in extraActions)
            PopupMenuItem<String>(
              value: action.value,
              child: Row(
                children: [
                  Icon(
                    action.icon,
                    size: 20,
                    color: action.isDestructive
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      action.label,
                      overflow: TextOverflow.ellipsis,
                      style: action.isDestructive
                          ? TextStyle(color: theme.colorScheme.error)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          const PopupMenuItem<String>(
            value: '__about__',
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 20),
                SizedBox(width: 12),
                Text('About'),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: '__logout__',
            child: Row(
              children: [
                Icon(
                  Icons.logout_rounded,
                  size: 20,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 12),
                Text(
                  'Logout',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
            ),
          ),
        ];
      },
    );
  }
}
