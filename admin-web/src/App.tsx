import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { onAuthStateChanged } from 'firebase/auth';
import {
  Bus,
  LogOut,
  MapPin,
  Pencil,
  Plus,
  Radio,
  ShieldCheck,
  Trash2,
  UserPlus,
  Users,
} from 'lucide-react';
import {
  deleteBus,
  deleteIdLookup,
  deleteStop,
  deleteUser,
  fetchUserProfile,
  preRegisterUser,
  signOutAdmin,
  upsertBus,
  upsertStop,
  upsertUser,
  watchBuses,
  watchIdLookups,
  watchLiveLocations,
  watchStops,
  watchUsers,
} from './adminService';
import { auth } from './firebase';
import { LiveFleetMap } from './components/LiveFleetMap';
import { LoginView } from './components/LoginView';
import { ModalDialog } from './components/ModalDialog';
import { StopPickerMap } from './components/StopPickerMap';
import type { AppRole, BusInfo, BusStop, IdLookup, LiveLocation, UserProfile } from './types';

type Tab = 'fleet' | 'buses' | 'users';

function formatTime(ms: number): string {
  if (!ms) return 'Never';
  return new Date(ms).toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
}

export function App() {
  const [authReady, setAuthReady] = useState(false);
  const [admin, setAdmin] = useState<UserProfile | null>(null);
  const [tab, setTab] = useState<Tab>('fleet');

  const [buses, setBuses] = useState<BusInfo[]>([]);
  const [users, setUsers] = useState<UserProfile[]>([]);
  const [lookups, setLookups] = useState<IdLookup[]>([]);
  const [locations, setLocations] = useState<Record<string, LiveLocation>>({});
  const [stopsByBus, setStopsByBus] = useState<Record<string, BusStop[]>>({});

  const [roleFilter, setRoleFilter] = useState<AppRole | 'all'>('all');
  const [userSearch, setUserSearch] = useState('');

  const [toast, setToast] = useState<{ message: string; isError?: boolean } | null>(null);

  // Dialog states
  const [busModalOpen, setBusModalOpen] = useState(false);
  const [editingBus, setEditingBus] = useState<BusInfo | null>(null);

  const [userModalOpen, setUserModalOpen] = useState(false);
  const [editingUser, setEditingUser] = useState<UserProfile | null>(null);

  const [stopsBus, setStopsBus] = useState<BusInfo | null>(null);
  const [confirmState, setConfirmState] = useState<{
    title: string;
    message: string;
    onConfirm: () => Promise<void>;
  } | null>(null);

  function showToast(message: string, isError = false) {
    setToast({ message, isError });
  }

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(null), 3200);
    return () => window.clearTimeout(timer);
  }, [toast]);

  useEffect(() => {
    return onAuthStateChanged(auth, async (fbUser) => {
      if (!fbUser) {
        setAdmin(null);
        setAuthReady(true);
        return;
      }

      try {
        const profile = await fetchUserProfile(fbUser.uid);
        if (profile?.role === 'admin') {
          setAdmin(profile);
        } else {
          await signOutAdmin();
          setAdmin(null);
        }
      } catch {
        setAdmin(null);
      } finally {
        setAuthReady(true);
      }
    });
  }, []);

  useEffect(() => {
    if (!admin) return;
    const unsubBuses = watchBuses(setBuses, (err) => showToast(err.message, true));
    const unsubUsers = watchUsers(setUsers, (err) => showToast(err.message, true));
    const unsubLookups = watchIdLookups(setLookups, (err) => showToast(err.message, true));
    const unsubLocs = watchLiveLocations(setLocations, (err) => showToast(err.message, true));
    return () => {
      unsubBuses();
      unsubUsers();
      unsubLookups();
      unsubLocs();
    };
  }, [admin]);

  useEffect(() => {
    if (!admin || buses.length === 0) {
      setStopsByBus({});
      return;
    }
    const unsubs = buses.map((bus) =>
      watchStops(
        bus.id,
        (stops) => {
          setStopsByBus((prev) => ({ ...prev, [bus.id]: stops }));
        },
        () => {},
      ),
    );
    return () => {
      for (const unsub of unsubs) unsub();
    };
  }, [admin, buses]);

  const pendingInvites = useMemo(() => {
    const activeIds = new Set(
      users.map((u) => u.identifier.trim().toUpperCase().replace(/\s+/g, '')),
    );
    return lookups.filter((l) => !activeIds.has(l.identifier.trim().toUpperCase()));
  }, [lookups, users]);

  const locationList = useMemo(() => {
    return Object.values(locations).sort((a, b) => {
      if (a.isOnline !== b.isOnline) return a.isOnline ? -1 : 1;
      return a.busId.localeCompare(b.busId);
    });
  }, [locations]);

  const onlineCount = useMemo(
    () => locationList.filter((l) => l.isOnline).length,
    [locationList],
  );
  const waypointsByBus = useMemo(() => {
    const map: Record<string, Array<{ lat: number; lng: number }>> = {};
    for (const bus of buses) {
      if (bus.routeWaypoints && bus.routeWaypoints.length >= 2) {
        map[bus.id] = bus.routeWaypoints;
      }
    }
    return map;
  }, [buses]);

  const studentCount = useMemo(
    () => users.filter((u) => u.role === 'student').length,
    [users],
  );
  const driverCount = useMemo(
    () => users.filter((u) => u.role === 'driver').length,
    [users],
  );

  const filteredUsers = useMemo(() => {
    const q = userSearch.trim().toLowerCase();
    return users.filter((u) => {
      if (roleFilter !== 'all' && u.role !== roleFilter) return false;
      if (!q) return true;
      return (
        u.fullName.toLowerCase().includes(q) ||
        u.identifier.toLowerCase().includes(q) ||
        (u.assignedBusId ?? '').toLowerCase().includes(q)
      );
    });
  }, [users, roleFilter, userSearch]);

  if (!authReady) {
    return (
      <main className="auth-page">
        <p>Loading Admin Dashboard...</p>
      </main>
    );
  }

  if (!admin) {
    return <LoginView onSignedIn={(profile) => setAdmin(profile)} />;
  }

  return (
    <div className="app-shell">
      <aside className="sidebar">
        <div className="sidebar-brand">
          <div className="brand-icon" aria-hidden="true">
            <ShieldCheck size={20} />
          </div>
          <div>
            <strong>Bus Tracker</strong>
            <span>Admin Console</span>
          </div>
        </div>

        <nav className="sidebar-nav" aria-label="Dashboard sections">
          <button
            type="button"
            className={`nav-item ${tab === 'fleet' ? 'active' : ''}`}
            onClick={() => setTab('fleet')}
          >
            <Radio size={18} />
            Live Fleet
          </button>
          <button
            type="button"
            className={`nav-item ${tab === 'buses' ? 'active' : ''}`}
            onClick={() => setTab('buses')}
          >
            <Bus size={18} />
            Buses & Stops
          </button>
          <button
            type="button"
            className={`nav-item ${tab === 'users' ? 'active' : ''}`}
            onClick={() => setTab('users')}
          >
            <Users size={18} />
            Users
          </button>
        </nav>

        <div className="sidebar-footer">
          <div className="admin-meta">
            <strong>{admin.fullName || admin.identifier}</strong>
            <span>{admin.identifier} · Admin</span>
          </div>
          <button type="button" className="btn" onClick={() => void signOutAdmin()}>
            <LogOut size={16} />
            Sign Out
          </button>
        </div>
      </aside>

      <main className="main-area">
        {tab === 'fleet' && (
          <>
            <header className="page-header">
              <div>
                <h1>Live Fleet Overview</h1>
                <p>Real-time morning pickup status across all buses.</p>
              </div>
            </header>

            <section className="kpi-grid" aria-label="Fleet summary">
              <div className="kpi-card">
                <div className="kpi-label">Total Buses</div>
                <div className="kpi-value">{buses.length}</div>
              </div>
              <div className="kpi-card">
                <div className="kpi-label">Online Now</div>
                <div className="kpi-value">{onlineCount}</div>
              </div>
              <div className="kpi-card">
                <div className="kpi-label">Students</div>
                <div className="kpi-value">{studentCount}</div>
              </div>
              <div className="kpi-card">
                <div className="kpi-label">Drivers</div>
                <div className="kpi-value">{driverCount}</div>
              </div>
            </section>

            <section className="card">
              <div className="card-header">
                <h2>Live Fleet Map</h2>
                <span className={`badge ${onlineCount > 0 ? 'badge-live' : 'badge-offline'}`}>
                  <span className="dot" aria-hidden="true" />
                  {onlineCount} active
                </span>
              </div>
              <LiveFleetMap
                locations={locationList}
                stopsByBus={stopsByBus}
                waypointsByBus={waypointsByBus}
              />
            </section>

            <section className="card">
              <div className="card-header">
                <h2 id="fleet-table-title">Latest Bus Telemetry</h2>
              </div>
              {locationList.length === 0 ? (
                <div className="empty-state">No live location records yet.</div>
              ) : (
                <div
                  tabIndex={0}
                  role="region"
                  aria-labelledby="fleet-table-title"
                  className="table-wrapper"
                >
                  <table>
                    <caption className="sr-only">Latest live location for each bus</caption>
                    <thead>
                      <tr>
                        <th>Bus ID</th>
                        <th>Status</th>
                        <th>Latitude</th>
                        <th>Longitude</th>
                        <th>Speed</th>
                        <th>Last Updated</th>
                      </tr>
                    </thead>
                    <tbody>
                      {locationList.map((loc) => (
                        <tr key={loc.busId}>
                          <th scope="row">{loc.busId}</th>
                          <td data-label="Status">
                            <span className={`badge ${loc.isOnline ? 'badge-live' : 'badge-offline'}`}>
                              <span className="dot" aria-hidden="true" />
                              {loc.isOnline ? 'Live' : 'Offline'}
                            </span>
                          </td>
                          <td data-label="Latitude" className="mono">{loc.latitude.toFixed(5)}</td>
                          <td data-label="Longitude" className="mono">{loc.longitude.toFixed(5)}</td>
                          <td data-label="Speed">{(loc.speedMps * 3.6).toFixed(1)} km/h</td>
                          <td data-label="Last Updated">{formatTime(loc.updatedAtMs)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </section>
          </>
        )}

        {tab === 'buses' && (
          <>
            <header className="page-header">
              <div>
                <h1 id="buses-table-title">Buses & Pickup Stops</h1>
                <p>Add buses, assign drivers, and manage ordered morning pickup stops.</p>
              </div>
              <button
                type="button"
                className="btn btn-primary"
                onClick={() => {
                  setEditingBus(null);
                  setBusModalOpen(true);
                }}
              >
                <Plus size={16} />
                Add Bus
              </button>
            </header>

            <section className="card">
              {buses.length === 0 ? (
                <div className="empty-state">No buses added yet. Click &quot;Add Bus&quot; to get started.</div>
              ) : (
                <div
                  tabIndex={0}
                  role="region"
                  aria-labelledby="buses-table-title"
                  className="table-wrapper"
                >
                  <table>
                    <caption className="sr-only">List of all school buses and actions</caption>
                    <thead>
                      <tr>
                        <th>Bus ID</th>
                        <th>Route Name</th>
                        <th>Plate Number</th>
                        <th>Driver UID</th>
                        <th>Status</th>
                        <th>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {buses.map((bus) => (
                        <tr key={bus.id}>
                          <th scope="row">{bus.id}</th>
                          <td data-label="Route Name">{bus.routeName}</td>
                          <td data-label="Plate Number">{bus.plateNumber}</td>
                          <td data-label="Driver UID" className="mono">
                            {bus.driverUid || 'Unassigned'}
                          </td>
                          <td data-label="Status">
                            <span className={`badge ${bus.isActive ? 'badge-live' : 'badge-offline'}`}>
                              <span className="dot" aria-hidden="true" />
                              {bus.isActive ? 'Live' : 'Offline'}
                            </span>
                          </td>
                          <td data-label="Actions">
                            <div className="row-actions">
                              <button
                                type="button"
                                className="btn btn-icon"
                                title="Manage stops"
                                aria-label={`Manage stops for ${bus.id}`}
                                onClick={() => setStopsBus(bus)}
                              >
                                <MapPin size={16} />
                              </button>
                              <button
                                type="button"
                                className="btn btn-icon"
                                title="Edit bus"
                                aria-label={`Edit ${bus.id}`}
                                onClick={() => {
                                  setEditingBus(bus);
                                  setBusModalOpen(true);
                                }}
                              >
                                <Pencil size={16} />
                              </button>
                              <button
                                type="button"
                                className="btn btn-icon danger"
                                title="Delete bus"
                                aria-label={`Delete ${bus.id}`}
                                onClick={() =>
                                  setConfirmState({
                                    title: `Delete ${bus.id}?`,
                                    message: 'This removes the bus record from Firestore.',
                                    onConfirm: async () => {
                                      await deleteBus(bus.id);
                                      showToast(`Deleted bus ${bus.id}.`);
                                    },
                                  })
                                }
                              >
                                <Trash2 size={16} />
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </section>
          </>
        )}

        {tab === 'users' && (
          <>
            <header className="page-header">
              <div>
                <h1 id="users-table-title">Users</h1>
                <p>Pre-register users by ID, name, & bus. Users choose their own email & password on first sign-up.</p>
              </div>
              <button
                type="button"
                className="btn btn-primary"
                onClick={() => {
                  setEditingUser(null);
                  setUserModalOpen(true);
                }}
              >
                <UserPlus size={16} />
                Add User
              </button>
            </header>

            <div className="toolbar">
              <div className="filter-pills" role="group" aria-label="Filter by role">
                {(['all', 'student', 'driver', 'admin'] as const).map((r) => (
                  <button
                    key={r}
                    type="button"
                    className={`pill ${roleFilter === r ? 'active' : ''}`}
                    onClick={() => setRoleFilter(r)}
                  >
                    {r === 'all' ? 'All' : `${r[0].toUpperCase()}${r.slice(1)}s`}
                  </button>
                ))}
              </div>
              <input
                type="search"
                className="search-input"
                aria-label="Search users"
                placeholder="Search name, ID, or bus..."
                value={userSearch}
                onChange={(e) => setUserSearch(e.target.value)}
              />
            </div>

            <section className="card">
              {filteredUsers.length === 0 ? (
                <div className="empty-state">No users match your filter.</div>
              ) : (
                <div
                  tabIndex={0}
                  role="region"
                  aria-labelledby="users-table-title"
                  className="table-wrapper"
                >
                  <table>
                    <caption className="sr-only">Directory of students, drivers, and admins</caption>
                    <thead>
                      <tr>
                        <th>ID</th>
                        <th>Full Name</th>
                        <th>Role</th>
                        <th>Assigned Bus</th>
                        <th>Pickup Stop</th>
                        <th>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {filteredUsers.map((u) => (
                        <tr key={u.uid}>
                          <th scope="row" className="mono">{u.identifier}</th>
                          <td data-label="Full Name">{u.fullName}</td>
                          <td data-label="Role">
                            <span className="badge badge-role">{u.role}</span>
                          </td>
                          <td data-label="Assigned Bus">{u.assignedBusId || '—'}</td>
                          <td data-label="Pickup Stop">{u.pickupStopId || '—'}</td>
                          <td data-label="Actions">
                            <div className="row-actions">
                              <button
                                type="button"
                                className="btn btn-icon"
                                title="Edit user"
                                aria-label={`Edit ${u.identifier}`}
                                onClick={() => {
                                  setEditingUser(u);
                                  setUserModalOpen(true);
                                }}
                              >
                                <Pencil size={16} />
                              </button>
                              <button
                                type="button"
                                className="btn btn-icon danger"
                                title="Delete user"
                                aria-label={`Delete ${u.identifier}`}
                                onClick={() =>
                                  setConfirmState({
                                    title: `Delete ${u.identifier}?`,
                                    message: 'This removes the user profile and ID lookup entry.',
                                    onConfirm: async () => {
                                      await deleteUser(u);
                                      showToast(`Deleted ${u.identifier}.`);
                                    },
                                  })
                                }
                              >
                                <Trash2 size={16} />
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </section>

            {pendingInvites.length > 0 && (
              <section className="card">
                <div className="card-header">
                  <h2 id="pending-table-title">Pending Activation ({pendingInvites.length})</h2>
                  <span className="badge badge-offline">Waiting for user sign-up</span>
                </div>
                <div
                  tabIndex={0}
                  role="region"
                  aria-labelledby="pending-table-title"
                  className="table-wrapper"
                >
                  <table>
                    <caption className="sr-only">Pre-registered users waiting to create their account</caption>
                    <thead>
                      <tr>
                        <th>ID</th>
                        <th>Full Name</th>
                        <th>Role</th>
                        <th>Assigned Bus</th>
                        <th>Pickup Stop</th>
                        <th>Actions</th>
                      </tr>
                    </thead>
                    <tbody>
                      {pendingInvites.map((invite) => (
                        <tr key={invite.identifier}>
                          <th scope="row" className="mono">{invite.identifier}</th>
                          <td data-label="Full Name">{invite.fullName || '—'}</td>
                          <td data-label="Role">
                            <span className="badge badge-role">{invite.role}</span>
                          </td>
                          <td data-label="Assigned Bus">{invite.assignedBusId || '—'}</td>
                          <td data-label="Pickup Stop">
                            {invite.role === 'student' ? invite.pickupStopId || '—' : '—'}
                          </td>
                          <td data-label="Actions">
                            <button
                              type="button"
                              className="btn btn-icon danger"
                              title="Remove invite"
                              aria-label={`Remove invite for ${invite.identifier}`}
                              onClick={() =>
                                setConfirmState({
                                  title: `Remove invite ${invite.identifier}?`,
                                  message: 'They will no longer be able to create an account with this ID.',
                                  onConfirm: async () => {
                                    await deleteIdLookup(invite.identifier);
                                    showToast(`Removed invite ${invite.identifier}.`);
                                  },
                                })
                              }
                            >
                              <Trash2 size={16} />
                            </button>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </section>
            )}
          </>
        )}
      </main>

      <BusFormDialog
        open={busModalOpen}
        existing={editingBus}
        onClose={() => setBusModalOpen(false)}
        onSaved={(bus) => {
          setBusModalOpen(false);
          showToast(`Saved bus ${bus.id}.`);
        }}
        onError={(msg) => showToast(msg, true)}
      />

      <UserFormDialog
        open={userModalOpen}
        existing={editingUser}
        buses={buses}
        stopsByBus={stopsByBus}
        onClose={() => setUserModalOpen(false)}
        onSaved={(identifier) => {
          setUserModalOpen(false);
          showToast(`Saved ${identifier}.`);
        }}
        onError={(msg) => showToast(msg, true)}
      />

      <StopsDialog
        bus={stopsBus}
        onClose={() => setStopsBus(null)}
        onError={(msg) => showToast(msg, true)}
      />

      <ModalDialog
        open={Boolean(confirmState)}
        title={confirmState?.title ?? 'Confirm'}
        onClose={() => setConfirmState(null)}
      >
        <p style={{ margin: 0 }}>{confirmState?.message}</p>
        <div className="dialog-actions">
          <button
            type="button"
            className="btn"
            autoFocus
            onClick={() => setConfirmState(null)}
          >
            Cancel
          </button>
          <button
            type="button"
            className="btn btn-danger"
            onClick={async () => {
              const action = confirmState?.onConfirm;
              setConfirmState(null);
              if (!action) return;
              try {
                await action();
              } catch (err) {
                showToast(err instanceof Error ? err.message : 'Action failed.', true);
              }
            }}
          >
            Delete
          </button>
        </div>
      </ModalDialog>

      {toast && (
        <div className={`toast ${toast.isError ? 'error' : ''}`} role="status">
          {toast.message}
        </div>
      )}
    </div>
  );
}

function BusFormDialog({
  open,
  existing,
  onClose,
  onSaved,
  onError,
}: {
  open: boolean;
  existing: BusInfo | null;
  onClose: () => void;
  onSaved: (bus: BusInfo) => void;
  onError: (msg: string) => void;
}) {
  const [id, setId] = useState('');
  const [routeName, setRouteName] = useState('');
  const [plateNumber, setPlateNumber] = useState('');
  const [driverUid, setDriverUid] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (!open) return;
    setId(existing?.id ?? '');
    setRouteName(existing?.routeName ?? '');
    setPlateNumber(existing?.plateNumber ?? '');
    setDriverUid(existing?.driverUid ?? '');
  }, [open, existing]);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    try {
      const bus: BusInfo = {
        id: id.trim(),
        routeName: routeName.trim(),
        plateNumber: plateNumber.trim(),
        driverUid: driverUid.trim() || null,
        isActive: existing?.isActive ?? false,
      };
      await upsertBus(bus);
      onSaved(bus);
    } catch (err) {
      onError(err instanceof Error ? err.message : 'Failed to save bus.');
    } finally {
      setSaving(false);
    }
  }

  return (
    <ModalDialog
      open={open}
      title={existing ? `Edit Bus ${existing.id}` : 'Add Bus'}
      onClose={onClose}
    >
      <form className="form-stack" onSubmit={handleSubmit}>
        <div className="field">
          <label htmlFor="bus-id">Bus ID</label>
          <input
            id="bus-id"
            value={id}
            onChange={(e) => setId(e.target.value)}
            placeholder="e.g. bus-02"
            disabled={Boolean(existing) || saving}
            required
          />
        </div>
        <div className="field">
          <label htmlFor="bus-route">Route Name</label>
          <input
            id="bus-route"
            value={routeName}
            onChange={(e) => setRouteName(e.target.value)}
            placeholder="e.g. North Gate Morning"
            disabled={saving}
            required
          />
        </div>
        <div className="field">
          <label htmlFor="bus-plate">Plate Number</label>
          <input
            id="bus-plate"
            value={plateNumber}
            onChange={(e) => setPlateNumber(e.target.value)}
            placeholder="e.g. TS-09-AB-1234"
            disabled={saving}
            required
          />
        </div>
        <div className="field">
          <label htmlFor="bus-driver">Assigned Driver UID (optional)</label>
          <input
            id="bus-driver"
            value={driverUid}
            onChange={(e) => setDriverUid(e.target.value)}
            placeholder="Firebase Auth UID of the driver"
            disabled={saving}
          />
        </div>
        <div className="dialog-actions">
          <button type="button" className="btn" onClick={onClose} disabled={saving}>
            Cancel
          </button>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            {saving ? 'Saving...' : 'Save Bus'}
          </button>
        </div>
      </form>
    </ModalDialog>
  );
}

function UserFormDialog({
  open,
  existing,
  buses,
  stopsByBus,
  onClose,
  onSaved,
  onError,
}: {
  open: boolean;
  existing: UserProfile | null;
  buses: BusInfo[];
  stopsByBus: Record<string, BusStop[]>;
  onClose: () => void;
  onSaved: (identifier: string) => void;
  onError: (msg: string) => void;
}) {
  const [role, setRole] = useState<AppRole>('student');
  const [identifier, setIdentifier] = useState('');
  const [fullName, setFullName] = useState('');
  const [assignedBusId, setAssignedBusId] = useState('');
  const [pickupStopId, setPickupStopId] = useState('');
  const [loginEmail, setLoginEmail] = useState('');
  const [formError, setFormError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  const availableStops = stopsByBus[assignedBusId] ?? [];

  useEffect(() => {
    if (!open) return;
    setRole(existing?.role ?? 'student');
    setIdentifier(existing?.identifier ?? '');
    setFullName(existing?.fullName ?? '');
    setAssignedBusId(existing?.assignedBusId ?? '');
    setPickupStopId(existing?.pickupStopId ?? '');
    setLoginEmail('');
    setFormError(null);
  }, [open, existing]);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    try {
      const normalizedId = identifier.trim().toUpperCase().replace(/\s+/g, '');
      if (existing) {
        await upsertUser(
          {
            uid: existing.uid,
            role,
            identifier: normalizedId,
            fullName: fullName.trim(),
            assignedBusId: assignedBusId.trim() || null,
            pickupStopId: role === 'student' ? pickupStopId.trim() || null : null,
          },
          loginEmail,
          existing.identifier,
        );
      } else {
        await preRegisterUser({
          identifier: normalizedId,
          role,
          fullName: fullName.trim(),
          assignedBusId: assignedBusId.trim() || null,
          pickupStopId: role === 'student' ? pickupStopId.trim() || null : null,
        });
      }
      onSaved(normalizedId);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Failed to save user.';
      setFormError(msg);
      onError(msg);
    } finally {
      setSaving(false);
    }
  }

  return (
    <ModalDialog
      open={open}
      title={existing ? `Edit ${existing.identifier}` : 'Pre-Register User'}
      onClose={onClose}
    >
      <form className="form-stack" onSubmit={handleSubmit}>
        <div className="field">
          <label htmlFor="user-role">Role</label>
          <select
            id="user-role"
            value={role}
            onChange={(e) => setRole(e.target.value as AppRole)}
            disabled={saving}
          >
            <option value="student">Student</option>
            <option value="driver">Driver</option>
            <option value="admin">Admin</option>
          </select>
        </div>
        <div className="form-grid">
          <div className="field">
            <label htmlFor="user-identifier">University No. / Driver ID</label>
            <input
              id="user-identifier"
              value={identifier}
              onChange={(e) => setIdentifier(e.target.value)}
              placeholder="e.g. SG25ADI001"
              disabled={saving}
              required
            />
          </div>
          <div className="field">
            <label htmlFor="user-name">Full Name</label>
            <input
              id="user-name"
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              disabled={saving}
              required
            />
          </div>
        </div>
        {existing && (
          <div className="field">
            <label htmlFor="user-email">Update Login Email (optional)</label>
            <input
              id="user-email"
              type="email"
              value={loginEmail}
              onChange={(e) => setLoginEmail(e.target.value)}
              placeholder="user@email.com"
              disabled={saving}
            />
          </div>
        )}
        <div className={role === 'student' ? 'form-grid' : 'field'}>
          <div className="field">
            <label htmlFor="user-bus">Assigned Bus</label>
            <select
              id="user-bus"
              value={assignedBusId}
              onChange={(e) => {
                setAssignedBusId(e.target.value);
                setPickupStopId('');
              }}
              disabled={saving}
            >
              <option value="">— None —</option>
              {buses.map((b) => (
                <option key={b.id} value={b.id}>
                  {b.id} · {b.routeName}
                </option>
              ))}
            </select>
          </div>
          {role === 'student' && (
            <div className="field">
              <label htmlFor="user-stop">Pickup Stop</label>
              <select
                id="user-stop"
                value={pickupStopId}
                onChange={(e) => setPickupStopId(e.target.value)}
                disabled={saving || !assignedBusId}
              >
                <option value="">
                  {!assignedBusId
                    ? 'Select a bus first'
                    : availableStops.length === 0
                      ? 'No stops added yet'
                      : '— Select stop —'}
                </option>
                {availableStops.map((stop) => (
                  <option key={stop.id} value={stop.id}>
                    {stop.order}. {stop.name} ({stop.id})
                  </option>
                ))}
              </select>
            </div>
          )}
        </div>
        {formError && (
          <div className="error-banner" role="alert">
            {formError}
          </div>
        )}
        <div className="dialog-actions">
          <button type="button" className="btn" onClick={onClose} disabled={saving}>
            Cancel
          </button>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            {saving ? 'Saving...' : existing ? 'Save Changes' : 'Pre-Register User'}
          </button>
        </div>
      </form>
    </ModalDialog>
  );
}

function StopsDialog({
  bus,
  onClose,
  onError,
}: {
  bus: BusInfo | null;
  onClose: () => void;
  onError: (msg: string) => void;
}) {
  const [stops, setStops] = useState<BusStop[]>([]);
  const [editingStopId, setEditingStopId] = useState<string | null>(null);
  const [stopId, setStopId] = useState('');
  const [name, setName] = useState('');
  const [lat, setLat] = useState('');
  const [lng, setLng] = useState('');
  const [order, setOrder] = useState('1');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (!bus) {
      setStops([]);
      setEditingStopId(null);
      return;
    }
    return watchStops(bus.id, setStops, (err) => onError(err.message));
  }, [bus, onError]);

  const parsedLat = Number(lat);
  const parsedLng = Number(lng);
  const selectedPoint =
    lat !== '' && lng !== '' && Number.isFinite(parsedLat) && Number.isFinite(parsedLng)
      ? { lat: parsedLat, lng: parsedLng }
      : null;

  function resetForm(nextOrder?: number) {
    setEditingStopId(null);
    setStopId('');
    setName('');
    setLat('');
    setLng('');
    setOrder(String(nextOrder ?? stops.length + 1));
  }

  function startEditStop(stop: BusStop) {
    setEditingStopId(stop.id);
    setStopId(stop.id);
    setName(stop.name);
    setLat(stop.latitude.toFixed(6));
    setLng(stop.longitude.toFixed(6));
    setOrder(String(stop.order));
  }

  async function handleSaveStop(e: FormEvent) {
    e.preventDefault();
    if (!bus) return;
    setSaving(true);
    try {
      const nextOrder = Number(order);
      const idToSave =
        editingStopId ??
        (stopId.trim() || `stop-${stops.length + 1}`);
      await upsertStop({
        id: idToSave,
        busId: bus.id,
        name: name.trim(),
        latitude: Number(lat),
        longitude: Number(lng),
        order: nextOrder,
      });
      resetForm(nextOrder + 1);
    } catch (err) {
      onError(err instanceof Error ? err.message : 'Failed to save stop.');
    } finally {
      setSaving(false);
    }
  }

  return (
    <ModalDialog
      open={Boolean(bus)}
      title={bus ? `Pickup Stops · ${bus.id}` : 'Pickup Stops'}
      onClose={onClose}
    >
      <p style={{ margin: 0, fontSize: '0.84rem', color: 'var(--text-muted)' }}>
        Click anywhere on the map to place or move a pickup stop pin. Click an orange stop to edit it.
      </p>

      {bus && (
        <StopPickerMap
          stops={stops}
          selectedPoint={selectedPoint}
          onPickPoint={(pt) => {
            setLat(pt.lat.toFixed(6));
            setLng(pt.lng.toFixed(6));
            if (!editingStopId && !stopId.trim()) {
              setStopId(`stop-${stops.length + 1}`);
            }
          }}
          onSelectStop={startEditStop}
        />
      )}

      <div className="stops-list">
        {stops.length === 0 ? (
          <p style={{ margin: 0, color: 'var(--text-muted)', fontSize: '0.9rem' }}>
            No stops configured yet.
          </p>
        ) : (
          stops.map((stop) => (
            <div key={stop.id} className="stop-row">
              <div className="stop-row-info">
                <span className="stop-order">{stop.order}</span>
                <div>
                  <strong>{stop.name}</strong>
                  <span className="mono">
                    {stop.id} · {stop.latitude.toFixed(4)}, {stop.longitude.toFixed(4)}
                  </span>
                </div>
              </div>
              <div className="row-actions">
                <button
                  type="button"
                  className="btn btn-icon"
                  aria-label={`Edit stop ${stop.name}`}
                  onClick={() => startEditStop(stop)}
                >
                  <Pencil size={15} />
                </button>
                <button
                  type="button"
                  className="btn btn-icon danger"
                  aria-label={`Delete stop ${stop.name}`}
                  onClick={() => bus && void deleteStop(bus.id, stop.id)}
                >
                  <Trash2 size={16} />
                </button>
              </div>
            </div>
          ))
        )}
      </div>

      <form className="form-stack" onSubmit={handleSaveStop}>
        <div className="form-grid">
          <div className="field">
            <label htmlFor="stop-id">Stop ID</label>
            <input
              id="stop-id"
              value={stopId}
              onChange={(e) => setStopId(e.target.value)}
              placeholder={`stop-${stops.length + 1}`}
              disabled={Boolean(editingStopId)}
              required
            />
          </div>
          <div className="field">
            <label htmlFor="stop-order">Order</label>
            <input
              id="stop-order"
              type="number"
              min="1"
              value={order}
              onChange={(e) => setOrder(e.target.value)}
              required
            />
          </div>
        </div>
        <div className="field">
          <label htmlFor="stop-name">Stop Name</label>
          <input
            id="stop-name"
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="e.g. Main Gate"
            required
          />
        </div>
        <div className="form-grid">
          <div className="field">
            <label htmlFor="stop-lat">Latitude</label>
            <input
              id="stop-lat"
              type="number"
              step="any"
              value={lat}
              onChange={(e) => setLat(e.target.value)}
              placeholder="Click map"
              required
            />
          </div>
          <div className="field">
            <label htmlFor="stop-lng">Longitude</label>
            <input
              id="stop-lng"
              type="number"
              step="any"
              value={lng}
              onChange={(e) => setLng(e.target.value)}
              placeholder="Click map"
              required
            />
          </div>
        </div>
        <div className="dialog-actions">
          {editingStopId && (
            <button type="button" className="btn" onClick={() => resetForm()}>
              Cancel Edit
            </button>
          )}
          <button type="button" className="btn" onClick={onClose}>
            Close
          </button>
          <button type="submit" className="btn btn-primary" disabled={saving}>
            {saving ? 'Saving...' : editingStopId ? 'Update Stop' : 'Add Stop'}
          </button>
        </div>
      </form>
    </ModalDialog>
  );
}
