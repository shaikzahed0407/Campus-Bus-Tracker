import 'package:material_ui/material_ui.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({
    super.key,
    required this.profile,
    required this.authService,
  });

  final UserProfile profile;
  final AuthService authService;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  bool _isTripActive = false;

  void _toggleTrip() {
    setState(() {
      _isTripActive = !_isTripActive;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busLabel = widget.profile.assignedBusId != null &&
            widget.profile.assignedBusId!.isNotEmpty
        ? 'Bus: ${widget.profile.assignedBusId}'
        : 'Bus: Not assigned yet';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Console'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: widget.authService.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: _isTripActive
                            ? Colors.green.shade100
                            : theme.colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: _isTripActive
                              ? Colors.green.shade800
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.profile.fullName.isNotEmpty
                                  ? widget.profile.fullName
                                  : 'Driver ID: ${widget.profile.identifier}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.profile.identifier} · $busLabel',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isTripActive
                              ? Icons.gps_fixed_rounded
                              : Icons.gps_off_rounded,
                          size: 64,
                          color: _isTripActive
                              ? Colors.green.shade700
                              : theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isTripActive
                              ? 'Morning Pickup Active'
                              : 'Ready to Start Morning Pickup',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Live GPS updates to students will be wired in Phase 4.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: _toggleTrip,
                          style: FilledButton.styleFrom(
                            backgroundColor: _isTripActive
                                ? theme.colorScheme.error
                                : theme.colorScheme.primary,
                          ),
                          icon: Icon(
                            _isTripActive
                                ? Icons.stop_circle_outlined
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            _isTripActive ? 'Stop Trip' : 'Start Morning Trip',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
