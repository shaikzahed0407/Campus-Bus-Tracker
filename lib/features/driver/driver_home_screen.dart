import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/models/live_location.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/location_service.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({
    super.key,
    required this.profile,
    required this.authService,
    this.locationService,
  });

  final UserProfile profile;
  final AuthService authService;
  final LocationService? locationService;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  static const _minPublishInterval = Duration(seconds: 3);

  late final LocationService _locationService;
  StreamSubscription<LiveLocation>? _locationSub;
  Timer? _retryTimer;
  DateTime? _lastPublishAt;
  LiveLocation? _lastLocation;
  LiveLocation? _pendingLocation;

  bool _isTripActive = false;
  bool _isBusy = false;
  bool _isUploading = false;
  int _consecutiveUploadFailures = 0;
  int? _lastSyncedAtMs;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? FirebaseLocationService();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _locationSub?.cancel();
    super.dispose();
  }

  String? get _busId {
    final id = widget.profile.assignedBusId?.trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  Future<void> _startTrip() async {
    final busId = _busId;
    if (busId == null) {
      setState(() {
        _errorMessage =
            'No bus is assigned to your account. Ask your admin to assign one.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await _locationService.ensurePermission();
      await _locationService.setBusOnline(busId, isOnline: true);

      _lastPublishAt = null;
      _pendingLocation = null;
      _consecutiveUploadFailures = 0;
      _lastSyncedAtMs = null;

      _locationSub = _locationService.positionStream(busId).listen(
        (location) {
          if (!mounted) return;
          setState(() {
            _lastLocation = location;
          });

          _pendingLocation = location;
          final now = DateTime.now();
          final shouldThrottle = _lastPublishAt != null &&
              now.difference(_lastPublishAt!) < _minPublishInterval &&
              _consecutiveUploadFailures == 0;
          if (!shouldThrottle) {
            _uploadPendingLocation();
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _errorMessage = 'Lost GPS signal. Check location settings.';
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isTripActive = true;
      });
    } on LocationFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to start the trip: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _uploadPendingLocation() async {
    final location = _pendingLocation;
    if (location == null || _isUploading) {
      return;
    }

    _isUploading = true;
    _lastPublishAt = DateTime.now();
    _retryTimer?.cancel();

    try {
      await _locationService.publishLocation(location);
      if (!mounted) return;
      final wasSameLocation = identical(_pendingLocation, location);
      if (wasSameLocation) {
        _pendingLocation = null;
      }
      setState(() {
        _consecutiveUploadFailures = 0;
        _lastSyncedAtMs = location.updatedAtMs;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _consecutiveUploadFailures += 1;
        _errorMessage =
            'Sync delayed (attempt $_consecutiveUploadFailures). Will retry automatically.';
      });
      _retryTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && _isTripActive && _pendingLocation != null) {
          _uploadPendingLocation();
        }
      });
    } finally {
      _isUploading = false;
    }
  }

  Future<void> _stopTrip() async {
    final busId = _busId;
    final sub = _locationSub;
    _locationSub = null;
    _retryTimer?.cancel();
    _pendingLocation = null;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      sub?.cancel();
      if (busId != null) {
        await _locationService.setBusOnline(busId, isOnline: false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Stopped GPS locally, but failed to mark bus offline.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTripActive = false;
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    if (_isTripActive) {
      await _stopTrip();
    }
    await widget.authService.signOut();
  }

  String _formatUpdatedAt(int updatedAtMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busLabel = _busId != null ? 'Bus: $_busId' : 'Bus: Not assigned yet';
    final loc = _lastLocation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Console'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: _isBusy ? null : _handleLogout,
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
                      Chip(
                        label: Text(_isTripActive ? 'Live' : 'Offline'),
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.circle,
                          size: 10,
                          color: _isTripActive
                              ? Colors.green.shade700
                              : theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Card(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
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
                          _isTripActive
                              ? 'Sharing live GPS updates to students every few seconds.'
                              : 'Tap below to start broadcasting your live bus location.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (loc != null) ...[
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'Lat: ${loc.latitude.toStringAsFixed(5)}   '
                                  'Lng: ${loc.longitude.toStringAsFixed(5)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Speed: ${(loc.speedMps * 3.6).toStringAsFixed(1)} km/h · '
                                  '${_lastSyncedAtMs != null ? 'Synced ${_formatUpdatedAt(_lastSyncedAtMs!)}' : 'Updated ${_formatUpdatedAt(loc.updatedAtMs)}'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: _isBusy
                              ? null
                              : (_isTripActive ? _stopTrip : _startTrip),
                          style: FilledButton.styleFrom(
                            backgroundColor: _isTripActive
                                ? theme.colorScheme.error
                                : theme.colorScheme.primary,
                          ),
                          icon: _isBusy
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
