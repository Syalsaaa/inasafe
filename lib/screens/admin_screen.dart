import 'package:flutter/material.dart';
import '../models/admin_models.dart';
import '../models/models.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/remote_reports.dart';
import '../utils/format.dart';
import '../widgets/illustrations.dart';
import '../widgets/report_widgets.dart';
import '../widgets/ui.dart';

/// InaSafe v6.0 Admin Command Center (5 Tab):
/// 1. Ringkasan KPI & Analitik
/// 2. Moderasi Laporan Anti-Hoaks
/// 3. Database Pengguna & Admin
/// 4. Siaran Peringatan Dini (Broadcast)
/// 5. Fasilitas Darurat & Log Audit Sistem
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = authNotifier.value;
    if (user == null || !user.isAdmin) {
      return Scaffold(
        appBar: GradientAppBar(title: const Text('Panel Admin')),
        body: const EmptyState(
          kind: IllustrationKind.settings,
          title: 'Akses ditolak',
          message:
              'Halaman ini khusus Admin & Petugas BPBD InaSafe. Masuk dengan akun admin di halaman Profil.',
        ),
      );
    }

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: GradientAppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Admin Command Center'),
              Text(
                '${user.name} • ${user.role.label} • ${Backend.modeLabel}',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.dashboard_rounded), text: 'Ringkasan'),
              Tab(icon: Icon(Icons.fact_check_rounded), text: 'Laporan'),
              Tab(icon: Icon(Icons.manage_accounts_rounded), text: 'Pengguna & Admin'),
              Tab(icon: Icon(Icons.campaign_rounded), text: 'Siaran'),
              Tab(icon: Icon(Icons.local_hospital_rounded), text: 'Fasilitas & Audit'),
            ],
          ),
        ),
        body: const TabBarView(children: [
          _OverviewTab(),
          _ReportsModerationTab(),
          _UsersAdminTab(),
          _BroadcastsTab(),
          _FacilitiesAuditTab(),
        ]),
      ),
    );
  }
}

// =========================================================================
// TAB 1: RINGKASAN KPI & ANALITIK
// =========================================================================
class _OverviewTab extends StatefulWidget {
  const _OverviewTab();

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  AdminDashboardStats? _stats;
  String? _err;

  @override
  void initState() {
    super.initState();
    AdminService.version.addListener(_load);
    RemoteReports.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AdminService.version.removeListener(_load);
    RemoteReports.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await AdminService.getStats();
      if (mounted) setState(() => _stats = s);
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    if (s == null && _err == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_err != null) {
      return Center(child: Text('Gagal memuat ringkasan: $_err'));
    }
    final cs = Theme.of(context).colorScheme;
    final totalReports =
        s!.pendingReports + s.verifiedReports + s.rejectedReports;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader('Metrik Operasional Real-Time'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _KpiCard(
                label: 'Menunggu Verifikasi',
                value: '${s.pendingReports}',
                icon: Icons.hourglass_top_rounded,
                color: const Color(0xFFB45309),
              ),
              _KpiCard(
                label: 'Terverifikasi',
                value: '${s.verifiedReports}',
                icon: Icons.verified_rounded,
                color: const Color(0xFF2E7D32),
              ),
              _KpiCard(
                label: 'Total Akun / Admin',
                value: '${s.totalUsers} / ${s.totalAdmins}',
                icon: Icons.people_alt_rounded,
                color: const Color(0xFF1565C0),
              ),
              _KpiCard(
                label: 'Siaran Aktif',
                value: '${s.activeBroadcasts}',
                icon: Icons.campaign_rounded,
                color: const Color(0xFFC62828),
              ),
              _KpiCard(
                label: 'Rata-rata Anti-Hoaks',
                value: '${s.avgConfidence}/100',
                icon: Icons.security_rounded,
                color: const Color(0xFF6A1B9A),
              ),
              _KpiCard(
                label: 'Fasilitas Darurat',
                value: '${s.verifiedFacilities}',
                icon: Icons.local_hospital_rounded,
                color: const Color(0xFF00838F),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const SectionHeader('Distribusi Laporan per Jenis Bencana'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: s.byDisasterType.isEmpty
                  ? const Text('Belum ada data laporan masuk.')
                  : Column(
                      children: [
                        for (final e in s.byDisasterType.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(e.key,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    Text('${e.value} laporan',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: cs.onSurfaceVariant)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    minHeight: 8,
                                    value: totalReports == 0
                                        ? 0
                                        : e.value / totalReports,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.w900, color: color),
              ),
            ]),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================================================================
// TAB 2: MODERASI LAPORAN ANTI-HOAKS
// =========================================================================
class _ReportsModerationTab extends StatefulWidget {
  const _ReportsModerationTab();

  @override
  State<_ReportsModerationTab> createState() => _ReportsModerationTabState();
}

class _ReportsModerationTabState extends State<_ReportsModerationTab> {
  ReportStatus _filter = ReportStatus.menunggu;
  List<IncidentReport>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    RemoteReports.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    RemoteReports.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await RemoteReports.byStatus(_filter);
      if (!mounted) return;
      setState(() {
        _items = l;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat laporan.');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _set(IncidentReport r, ReportStatus s, {String? reason}) async {
    try {
      await RemoteReports.setStatus(r.id, s, reason: reason);
      _snack('Status laporan #${r.shortId} diubah: ${s.label}');
    } catch (e) {
      _snack('Gagal mengubah status: $e');
    }
  }

  Future<void> _reject(IncidentReport r) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? err;
        return StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Tolak Laporan'),
            content: TextField(
              controller: ctrl,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: 'Alasan penolakan (wajib, dilihat pelapor)',
                errorText: err,
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal')),
              FilledButton(
                onPressed: () {
                  final t = ctrl.text.trim();
                  if (t.length < 5) {
                    setS(() => err = 'Minimal 5 karakter');
                    return;
                  }
                  Navigator.pop(ctx, t);
                },
                child: const Text('Tolak'),
              ),
            ],
          ),
        );
      },
    );
    ctrl.dispose();
    if (reason != null) await _set(r, ReportStatus.ditolak, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: SegmentedButton<ReportStatus>(
            segments: const [
              ButtonSegment(
                  value: ReportStatus.menunggu, label: Text('Menunggu')),
              ButtonSegment(
                  value: ReportStatus.terverifikasi,
                  label: Text('Terverifikasi')),
              ButtonSegment(
                  value: ReportStatus.ditolak, label: Text('Ditolak')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) {
              setState(() {
                _filter = s.first;
                _items = null;
              });
              _load();
            },
          ),
        ),
        Expanded(
          child: _items == null && _error == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (_error != null)
                        Center(child: Text(_error!))
                      else if (_items!.isEmpty)
                        const EmptyState(
                          kind: IllustrationKind.verified,
                          title: 'Antrean bersih',
                          message: 'Tidak ada laporan pada status ini.',
                        )
                      else
                        for (final r in _items!)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: () => showReportDetail(context, r,
                                        remote: true,
                                        mine: false,
                                        showReporter: true),
                                    child: Row(children: [
                                      CircleAvatar(child: Icon(r.type.icon)),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                                '${r.type.label} • #${r.shortId}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            Text(
                                                '${fmtDateTime(r.occurredAt)} • ${r.reporterName ?? '-'}',
                                                style: const TextStyle(
                                                    fontSize: 12)),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right),
                                    ]),
                                  ),
                                  const SizedBox(height: 8),
                                  Text('Lokasi: ${r.locationText}'),
                                  const SizedBox(height: 4),
                                  Text(r.description,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis),
                                  if (r.status == ReportStatus.ditolak &&
                                      r.rejectionReason != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                          'Alasan: ${r.rejectionReason}',
                                          style:
                                              const TextStyle(fontSize: 12.5)),
                                    ),
                                  Builder(builder: (_) {
                                    final score = r.effectiveConfidence;
                                    final color = score >= 75
                                        ? const Color(0xFF2E7D32)
                                        : (score >= 50
                                            ? const Color(0xFFB45309)
                                            : const Color(0xFFC62828));
                                    return Container(
                                      margin: const EdgeInsets.only(top: 8),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'Skor Anti-Hoaks: $score/100'
                                        ' • ${r.lat != null ? 'GPS valid' : 'Tanpa GPS'}'
                                        ' • ${r.corroborationCount} laporan sekitar',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: color),
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 10),
                                  Wrap(spacing: 8, runSpacing: 6, children: [
                                    if (r.status != ReportStatus.terverifikasi)
                                      FilledButton.icon(
                                        onPressed: () => _set(
                                            r, ReportStatus.terverifikasi),
                                        icon: const Icon(Icons.check, size: 18),
                                        label: const Text('Verifikasi'),
                                      ),
                                    if (r.status != ReportStatus.ditolak)
                                      OutlinedButton.icon(
                                        onPressed: () => _reject(r),
                                        icon: const Icon(Icons.close, size: 18),
                                        label: const Text('Tolak'),
                                      ),
                                    if (r.status != ReportStatus.menunggu)
                                      TextButton(
                                        onPressed: () =>
                                            _set(r, ReportStatus.menunggu),
                                        child: const Text('Ke Menunggu'),
                                      ),
                                    IconButton(
                                      tooltip: 'Hapus laporan',
                                      onPressed: () async {
                                        await RemoteReports.delete(r.id,
                                            photoPaths: r.photoPaths);
                                        _snack('Laporan dihapus');
                                      },
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ]),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

// =========================================================================
// TAB 3: DATABASE PENGGUNA & ADMIN
// =========================================================================
class _UsersAdminTab extends StatefulWidget {
  const _UsersAdminTab();

  @override
  State<_UsersAdminTab> createState() => _UsersAdminTabState();
}

class _UsersAdminTabState extends State<_UsersAdminTab> {
  List<ManagedUser>? _users;
  String _search = '';
  String _roleFilter = 'all';

  @override
  void initState() {
    super.initState();
    AdminService.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AdminService.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await AdminService.listUsers();
      if (mounted) setState(() => _users = list);
    } catch (_) {
      if (mounted) setState(() => _users = []);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _openCreateUserDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final agencyCtrl = TextEditingController(text: 'BPBD / InaSafe');
    var role = UserRole.admin;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Tambah Admin / Akun Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama lengkap'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Kata sandi (min 6 karakter)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Nomor HP'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: agencyCtrl,
                  decoration: const InputDecoration(labelText: 'Instansi'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<UserRole>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role / Akses'),
                  items: UserRole.values
                      .map((r) =>
                          DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => role = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().length < 2 ||
                    !emailCtrl.text.contains('@') ||
                    passCtrl.text.length < 6) {
                  _snack('Lengkapi nama, email valid, dan sandi min 6 karakter.');
                  return;
                }
                try {
                  await AdminService.createUser(
                    fullName: nameCtrl.text,
                    email: emailCtrl.text,
                    password: passCtrl.text,
                    phone: phoneCtrl.text,
                    role: role,
                    agency: agencyCtrl.text,
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  _snack(e.toString().replaceFirst('Exception: ', ''));
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    phoneCtrl.dispose();
    agencyCtrl.dispose();
    if (ok == true) _snack('Akun baru ditambahkan ke database.');
  }

  Future<void> _editUser(ManagedUser u) async {
    var role = u.role;
    var status = u.status;
    var trust = u.trustScore.toDouble();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Kelola ${u.fullName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(u.email, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: UserRole.values
                    .map((r) =>
                        DropdownMenuItem(value: r, child: Text(r.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setS(() => role = v);
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akun Aktif'),
                subtitle: Text(
                    status == 'aktif' ? 'Dapat masuk & melapor' : 'Ditangguhkan'),
                value: status == 'aktif',
                onChanged: (v) => setS(() => status = v ? 'aktif' : 'suspend'),
              ),
              const SizedBox(height: 8),
              Text('Skor Reputasi (Trust Score): ${trust.round()}/100'),
              Slider(
                min: 0,
                max: 100,
                divisions: 20,
                value: trust,
                onChanged: (v) => setS(() => trust = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                await AdminService.updateUser(
                  u.id,
                  role: role,
                  status: status,
                  trustScore: trust.round(),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _snack('Data pengguna diperbarui.');
  }

  @override
  Widget build(BuildContext context) {
    final me = authNotifier.value;
    final list = (_users ?? const []).where((u) {
      if (_roleFilter == 'staff' && !u.role.isStaff) return false;
      if (_roleFilter == 'warga' && u.role.isStaff) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        return u.fullName.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      floatingActionButton: (me?.canManageUsers ?? false)
          ? FloatingActionButton.extended(
              onPressed: _openCreateUserDialog,
              icon: const Icon(Icons.person_add),
              label: const Text('Tambah Admin'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari nama atau email...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _roleFilter,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Semua')),
                  DropdownMenuItem(value: 'staff', child: Text('Admin/Petugas')),
                  DropdownMenuItem(value: 'warga', child: Text('Warga')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _roleFilter = v);
                },
              ),
            ]),
          ),
          Expanded(
            child: _users == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final u = list[i];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  u.role.color.withValues(alpha: 0.16),
                              child: Icon(
                                u.role.isStaff
                                    ? Icons.admin_panel_settings
                                    : Icons.person,
                                color: u.role.color,
                              ),
                            ),
                            title: Row(children: [
                              Expanded(
                                child: Text(u.fullName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: u.role.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  u.role.label,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: u.role.color),
                                ),
                              ),
                            ]),
                            subtitle: Text(
                              '${u.email}\n'
                              'Trust: ${u.trustScore}/100 - Status: ${u.status.toUpperCase()}'
                              '${u.agency.isNotEmpty ? ' - ${u.agency}' : ''}',
                            ),
                            isThreeLine: true,
                            trailing: (me?.canManageUsers ?? false)
                                ? IconButton(
                                    tooltip: 'Edit role & status',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _editUser(u),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// TAB 4: SIARAN PERINGATAN DINI (BROADCAST)
// =========================================================================
class _BroadcastsTab extends StatefulWidget {
  const _BroadcastsTab();

  @override
  State<_BroadcastsTab> createState() => _BroadcastsTabState();
}

class _BroadcastsTabState extends State<_BroadcastsTab> {
  List<BroadcastAlert>? _items;

  @override
  void initState() {
    super.initState();
    AdminService.broadcastVersion.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AdminService.broadcastVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await AdminService.listBroadcasts();
    if (mounted) setState(() => _items = l);
  }

  Future<void> _createDialog() async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final regionCtrl = TextEditingController(text: 'Semua Wilayah');
    var severity = 'waspada';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Kirim Siaran Peringatan Dini'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Judul peringatan'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: msgCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Isi imbauan / arahan'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: regionCtrl,
                  decoration: const InputDecoration(labelText: 'Wilayah sasaran'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: severity,
                  decoration: const InputDecoration(labelText: 'Tingkat Siaga'),
                  items: const [
                    DropdownMenuItem(value: 'info', child: Text('INFO')),
                    DropdownMenuItem(value: 'waspada', child: Text('WASPADA')),
                    DropdownMenuItem(value: 'siaga', child: Text('SIAGA')),
                    DropdownMenuItem(value: 'awas', child: Text('AWAS')),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => severity = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty ||
                    msgCtrl.text.trim().isEmpty) {
                  return;
                }
                await AdminService.createBroadcast(
                  title: titleCtrl.text,
                  message: msgCtrl.text,
                  severity: severity,
                  regionName: regionCtrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Siarkan Sekarang'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    msgCtrl.dispose();
    regionCtrl.dispose();
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Siaran peringatan aktif & tampil di Beranda pengguna.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createDialog,
        icon: const Icon(Icons.campaign),
        label: const Text('Buat Siaran'),
      ),
      body: _items == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                children: [
                  if (_items!.isEmpty)
                    const EmptyState(
                      kind: IllustrationKind.verified,
                      title: 'Belum ada siaran',
                      message:
                          'Ketuk "Buat Siaran" untuk mengirim peringatan dini ke Beranda pengguna.',
                    )
                  else
                    for (final b in _items!)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: b.color,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    b.severityLabel,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(b.regionName,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                ),
                                Switch(
                                  value: b.active,
                                  onChanged: (v) =>
                                      AdminService.toggleBroadcast(b.id, v),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () =>
                                      AdminService.deleteBroadcast(b.id),
                                ),
                              ]),
                              const SizedBox(height: 4),
                              Text(b.title,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(b.message),
                              const SizedBox(height: 6),
                              Text(
                                'Oleh ${b.createdByName} • ${fmtDateTime(b.createdAt)}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}

// =========================================================================
// TAB 5: FASILITAS DARURAT & LOG AUDIT SISTEM
// =========================================================================
class _FacilitiesAuditTab extends StatefulWidget {
  const _FacilitiesAuditTab();

  @override
  State<_FacilitiesAuditTab> createState() => _FacilitiesAuditTabState();
}

class _FacilitiesAuditTabState extends State<_FacilitiesAuditTab> {
  List<AdminFacility> _facilities = const [];
  List<SystemAuditLog> _logs = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    AdminService.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AdminService.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final f = await AdminService.listFacilities();
      final l = await AdminService.listAuditLogs();
      if (mounted) {
        setState(() {
          _facilities = f;
          _logs = l;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addFacilityDialog() async {
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final latCtrl = TextEditingController(text: '0.5071');
    final lngCtrl = TextEditingController(text: '101.4478');
    var type = 'rumah_sakit';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Tambah Fasilitas Darurat'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Nama fasilitas')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: const [
                    DropdownMenuItem(
                        value: 'rumah_sakit', child: Text('Rumah Sakit')),
                    DropdownMenuItem(value: 'bpbd', child: Text('BPBD')),
                    DropdownMenuItem(value: 'damkar', child: Text('Damkar')),
                    DropdownMenuItem(
                        value: 'puskesmas', child: Text('Puskesmas')),
                    DropdownMenuItem(
                        value: 'evakuasi', child: Text('Pos Evakuasi')),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => type = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'Alamat')),
                const SizedBox(height: 8),
                TextField(
                    controller: phoneCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Telepon darurat')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                        controller: latCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Latitude')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                        controller: lngCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Longitude')),
                  ),
                ]),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    addrCtrl.text.trim().isEmpty) {
                  return;
                }
                await AdminService.addFacility(
                  name: nameCtrl.text,
                  type: type,
                  address: addrCtrl.text,
                  phone: phoneCtrl.text,
                  lat: double.tryParse(latCtrl.text) ?? 0.0,
                  lng: double.tryParse(lngCtrl.text) ?? 0.0,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    addrCtrl.dispose();
    phoneCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFacilityDialog,
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Fasilitas'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
          children: [
            SectionHeader('Database Fasilitas Darurat (${_facilities.length})'),
            for (final f in _facilities)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.local_hospital_outlined),
                  title: Text(f.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${f.typeLabel} • ${f.address}${f.phone.isNotEmpty ? ' • ${f.phone}' : ''}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => AdminService.deleteFacility(f.id),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            SectionHeader('Log Audit Sistem (${_logs.length})'),
            if (_logs.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Belum ada catatan audit.'),
                ),
              )
            else
              for (final log in _logs.take(30))
                Card(
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.history_toggle_off),
                    title: Text('${log.action} • ${log.target}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${log.actorName} (${log.actorRole}) - ${fmtDateTime(log.createdAt)}'
                      '${log.details.isNotEmpty ? "\n${log.details}" : ""}',
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
