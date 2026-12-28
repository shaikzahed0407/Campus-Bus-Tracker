import 'package:material_ui/material_ui.dart';

import '../../shared/models/bus_info.dart';
import '../../shared/models/bus_stop.dart';
import '../../shared/models/live_location.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/admin_service.dart';
import '../../shared/services/auth_service.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.profile,
    required this.authService,
    this.adminService,
  });

  final UserProfile profile;
  final AuthService authService;
  final AdminService? adminService;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late final AdminService _adminService;
  int _selectedIndex = 0;
  AppRole? _userRoleFilter;

  late final Stream<List<BusInfo>> _busesStream;
  late final Stream<List<UserProfile>> _usersStream;
  late final Stream<Map<String, LiveLocation>> _locationsStream;

  @override
  void initState() {
    super.initState();
    _adminService = widget.adminService ?? FirebaseAdminService();
    _busesStream = _adminService.watchBuses();
    _usersStream = _adminService.watchUsers();
    _locationsStream = _adminService.watchLiveLocations();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _confirmDelete({
    required String title,
    required String content,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(0, 40),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await onConfirm();
      } catch (e) {
        _showSnackBar('Delete failed: $e', isError: true);
      }
    }
  }

  Future<void> _showBusDialog({BusInfo? existing}) async {
    final formKey = GlobalKey<FormState>();
    final idController = TextEditingController(text: existing?.id ?? '');
    final routeController =
        TextEditingController(text: existing?.routeName ?? '');
    final plateController =
        TextEditingController(text: existing?.plateNumber ?? '');
    final driverUidController =
        TextEditingController(text: existing?.driverUid ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add Bus' : 'Edit Bus ${existing.id}'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: idController,
                    enabled: existing == null,
                    decoration: const InputDecoration(
                      labelText: 'Bus ID',
                      hintText: 'e.g. bus-02',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: routeController,
                    decoration: const InputDecoration(
                      labelText: 'Route Name',
                      hintText: 'e.g. North Gate Morning',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: plateController,
                    decoration: const InputDecoration(
                      labelText: 'Plate Number',
                      hintText: 'e.g. TS-09-AB-1234',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: driverUidController,
                    decoration: const InputDecoration(
                      labelText: 'Assigned Driver UID (optional)',
                      hintText: 'Firebase Auth UID of the driver',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(true);
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final driverUid = driverUidController.text.trim();
      final bus = BusInfo(
        id: idController.text.trim(),
        routeName: routeController.text.trim(),
        plateNumber: plateController.text.trim(),
        driverUid: driverUid.isEmpty ? null : driverUid,
        isActive: existing?.isActive ?? false,
      );
      try {
        await _adminService.upsertBus(bus);
        _showSnackBar('Saved bus ${bus.id}.');
      } catch (e) {
        _showSnackBar('Failed to save bus: $e', isError: true);
      }
    }

    idController.dispose();
    routeController.dispose();
    plateController.dispose();
    driverUidController.dispose();
  }

  Future<void> _showUserDialog({UserProfile? existing}) async {
    final formKey = GlobalKey<FormState>();
    final uidController = TextEditingController(text: existing?.uid ?? '');
    final idController = TextEditingController(text: existing?.identifier ?? '');
    final nameController = TextEditingController(text: existing?.fullName ?? '');
    final busController =
        TextEditingController(text: existing?.assignedBusId ?? '');
    final stopController =
        TextEditingController(text: existing?.pickupStopId ?? '');
    final emailController = TextEditingController();
    var role = existing?.role ?? AppRole.student;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add User Profile' : 'Edit User'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<AppRole>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: AppRole.values
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(r.name.toUpperCase()),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => role = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: uidController,
                      enabled: existing == null,
                      decoration: const InputDecoration(
                        labelText: 'Firebase Auth UID',
                        hintText: 'Copy from Authentication → Users',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: idController,
                      decoration: const InputDecoration(
                        labelText: 'University Number / Driver ID',
                        hintText: 'e.g. SG25ADI001 or DRV001',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: busController,
                      decoration: const InputDecoration(
                        labelText: 'Assigned Bus ID (optional)',
                        hintText: 'e.g. bus-01',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: stopController,
                      decoration: const InputDecoration(
                        labelText: 'Pickup Stop ID (optional)',
                        hintText: 'e.g. stop-1',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailController,
                      decoration: const InputDecoration(
                        labelText: 'Login Email for ID Lookup (optional)',
                        hintText: 'Links ID → email in id_lookups',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(context).pop(true);
                }
              },
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final busId = busController.text.trim();
      final stopId = stopController.text.trim();
      final user = UserProfile(
        uid: uidController.text.trim(),
        role: role,
        identifier: idController.text.trim().toUpperCase(),
        fullName: nameController.text.trim(),
        assignedBusId: busId.isEmpty ? null : busId,
        pickupStopId: stopId.isEmpty ? null : stopId,
      );
      try {
        await _adminService.upsertUser(
          user,
          loginEmail: emailController.text.trim(),
        );
        _showSnackBar('Saved ${user.identifier}.');
      } catch (e) {
        _showSnackBar('Failed to save user: $e', isError: true);
      }
    }

    uidController.dispose();
    idController.dispose();
    nameController.dispose();
    busController.dispose();
    stopController.dispose();
    emailController.dispose();
  }

  Future<void> _showStopsDialog(BusInfo bus) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _BusStopsDialog(
        bus: bus,
        adminService: _adminService,
        onError: (msg) => _showSnackBar(msg, isError: true),
      ),
    );
  }

  String _formatUpdatedAt(int updatedAtMs) {
    if (updatedAtMs <= 0) return 'Never';
    final dt = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tabTitle = switch (_selectedIndex) {
      0 => 'Admin · Buses',
      1 => 'Admin · Users',
      _ => 'Admin · Live Fleet',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(tabTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Text(
                widget.profile.identifier,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: widget.authService.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      floatingActionButton: switch (_selectedIndex) {
        0 => FloatingActionButton.extended(
            onPressed: () => _showBusDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Bus'),
          ),
        1 => FloatingActionButton.extended(
            onPressed: () => _showUserDialog(),
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Add User'),
          ),
        _ => null,
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.directions_bus_outlined),
            selectedIcon: Icon(Icons.directions_bus_rounded),
            label: 'Buses',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Users',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Live Fleet',
          ),
        ],
      ),
      body: SafeArea(
        child: switch (_selectedIndex) {
          0 => _buildBusesTab(theme),
          1 => _buildUsersTab(theme),
          _ => _buildLiveFleetTab(theme),
        },
      ),
    );
  }

  Widget _buildBusesTab(ThemeData theme) {
    return StreamBuilder<List<BusInfo>>(
      stream: _busesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading buses: ${snapshot.error}'),
          );
        }
        final buses = snapshot.data;
        if (buses == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (buses.isEmpty) {
          return const Center(
            child: Text('No buses yet. Tap "Add Bus" to create one.'),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: buses.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final bus = buses[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: bus.isActive
                      ? Colors.green.shade100
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.directions_bus_rounded,
                    color: bus.isActive
                        ? Colors.green.shade800
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                title: Text(
                  '${bus.id} · ${bus.routeName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Plate: ${bus.plateNumber} · '
                  'Driver UID: ${bus.driverUid ?? 'Unassigned'}',
                ),
                trailing: Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(
                      label: Text(bus.isActive ? 'Live' : 'Offline'),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      tooltip: 'Manage stops',
                      onPressed: () => _showStopsDialog(bus),
                      icon: const Icon(Icons.pin_drop_outlined),
                    ),
                    IconButton(
                      tooltip: 'Edit bus',
                      onPressed: () => _showBusDialog(existing: bus),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete bus',
                      onPressed: () => _confirmDelete(
                        title: 'Delete ${bus.id}?',
                        content:
                            'This removes the bus record from Firestore. Students assigned to it will need a new bus.',
                        onConfirm: () => _adminService.deleteBus(bus.id),
                      ),
                      icon: Icon(
                        Icons.delete_outline,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUsersTab(ThemeData theme) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _userRoleFilter == null,
                onSelected: (_) => setState(() => _userRoleFilter = null),
              ),
              FilterChip(
                label: const Text('Students'),
                selected: _userRoleFilter == AppRole.student,
                onSelected: (_) =>
                    setState(() => _userRoleFilter = AppRole.student),
              ),
              FilterChip(
                label: const Text('Drivers'),
                selected: _userRoleFilter == AppRole.driver,
                onSelected: (_) =>
                    setState(() => _userRoleFilter = AppRole.driver),
              ),
              FilterChip(
                label: const Text('Admins'),
                selected: _userRoleFilter == AppRole.admin,
                onSelected: (_) =>
                    setState(() => _userRoleFilter = AppRole.admin),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<UserProfile>>(
            stream: _usersStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Error loading users: ${snapshot.error}'),
                );
              }
              final allUsers = snapshot.data;
              if (allUsers == null) {
                return const Center(child: CircularProgressIndicator());
              }
              final users = _userRoleFilter == null
                  ? allUsers
                  : allUsers.where((u) => u.role == _userRoleFilter).toList();

              if (users.isEmpty) {
                return const Center(child: Text('No users match this filter.'));
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: users.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final user = users[index];
                  final icon = switch (user.role) {
                    AppRole.driver => Icons.badge_outlined,
                    AppRole.admin => Icons.admin_panel_settings_outlined,
                    AppRole.student => Icons.school_outlined,
                  };
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Icon(icon)),
                      title: Text(
                        '${user.fullName} (${user.identifier})',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Role: ${user.role.name} · '
                        'Bus: ${user.assignedBusId ?? 'None'}'
                        '${user.pickupStopId != null ? ' · Stop: ${user.pickupStopId}' : ''}',
                      ),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          IconButton(
                            tooltip: 'Edit user',
                            onPressed: () => _showUserDialog(existing: user),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete user',
                            onPressed: () => _confirmDelete(
                              title: 'Delete ${user.identifier}?',
                              content:
                                  'This removes the user profile and ID lookup entry from Firestore.',
                              onConfirm: () => _adminService.deleteUser(user),
                            ),
                            icon: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLiveFleetTab(ThemeData theme) {
    return StreamBuilder<Map<String, LiveLocation>>(
      stream: _locationsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading live fleet: ${snapshot.error}'),
          );
        }
        final locations = snapshot.data;
        if (locations == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (locations.isEmpty) {
          return const Center(
            child: Text('No live location records yet.'),
          );
        }

        final entries = locations.values.toList()
          ..sort((a, b) {
            if (a.isOnline != b.isOnline) {
              return a.isOnline ? -1 : 1;
            }
            return a.busId.compareTo(b.busId);
          });

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final loc = entries[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: loc.isOnline
                      ? Colors.green.shade100
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    loc.isOnline ? Icons.gps_fixed_rounded : Icons.gps_off_rounded,
                    color: loc.isOnline
                        ? Colors.green.shade800
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                title: Text(
                  loc.busId,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Lat: ${loc.latitude.toStringAsFixed(5)}, '
                  'Lng: ${loc.longitude.toStringAsFixed(5)} · '
                  '${(loc.speedMps * 3.6).toStringAsFixed(1)} km/h · '
                  'Updated ${_formatUpdatedAt(loc.updatedAtMs)}',
                ),
                trailing: Chip(
                  label: Text(loc.isOnline ? 'Live' : 'Offline'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _BusStopsDialog extends StatefulWidget {
  const _BusStopsDialog({
    required this.bus,
    required this.adminService,
    required this.onError,
  });

  final BusInfo bus;
  final AdminService adminService;
  final ValueChanged<String> onError;

  @override
  State<_BusStopsDialog> createState() => _BusStopsDialogState();
}

class _BusStopsDialogState extends State<_BusStopsDialog> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  final _orderController = TextEditingController(text: '1');
  late final Stream<List<BusStop>> _stopsStream;

  @override
  void initState() {
    super.initState();
    _stopsStream = widget.adminService.watchStops(widget.bus.id);
  }

  @override
  void dispose() {
    _idController.dispose();
    _nameController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _orderController.dispose();
    super.dispose();
  }

  Future<void> _addStop() async {
    if (!_formKey.currentState!.validate()) return;

    final stop = BusStop(
      id: _idController.text.trim(),
      busId: widget.bus.id,
      name: _nameController.text.trim(),
      latitude: double.parse(_latController.text.trim()),
      longitude: double.parse(_lngController.text.trim()),
      order: int.parse(_orderController.text.trim()),
    );

    try {
      await widget.adminService.upsertStop(stop);
      _idController.clear();
      _nameController.clear();
      _latController.clear();
      _lngController.clear();
      _orderController.text = '${stop.order + 1}';
    } catch (e) {
      widget.onError('Failed to add stop: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Stops · ${widget.bus.id}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StreamBuilder<List<BusStop>>(
                stream: _stopsStream,
                builder: (context, snapshot) {
                  final stops = snapshot.data ?? const [];
                  if (stops.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No stops configured yet.'),
                    );
                  }
                  return Column(
                    children: stops
                        .map(
                          (stop) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 14,
                              child: Text('${stop.order}'),
                            ),
                            title: Text(stop.name),
                            subtitle: Text(
                              '${stop.id} · ${stop.latitude.toStringAsFixed(4)}, '
                              '${stop.longitude.toStringAsFixed(4)}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete stop',
                              onPressed: () => widget.adminService
                                  .deleteStop(widget.bus.id, stop.id),
                              icon: const Icon(Icons.delete_outline, size: 20),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const Divider(height: 24),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _idController,
                            decoration: const InputDecoration(
                              labelText: 'Stop ID',
                              hintText: 'stop-1',
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Req' : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 80,
                          child: TextFormField(
                            controller: _orderController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Order',
                            ),
                            validator: (v) =>
                                int.tryParse(v?.trim() ?? '') == null
                                    ? 'Num'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Stop Name',
                        hintText: 'e.g. Main Gate',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _latController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Latitude',
                            ),
                            validator: (v) =>
                                double.tryParse(v?.trim() ?? '') == null
                                    ? 'Invalid'
                                    : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _lngController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Longitude',
                            ),
                            validator: (v) =>
                                double.tryParse(v?.trim() ?? '') == null
                                    ? 'Invalid'
                                    : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _addStop,
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: const Text('Add Stop'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
