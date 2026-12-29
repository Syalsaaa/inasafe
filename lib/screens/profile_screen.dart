import '../models/admin_models.dart';
import 'package:flutter/material.dart';
import '../models/profile.dart';
import '../services/profile_store.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import 'admin_screen.dart';
import 'auth_screen.dart';
import 'settings_screen.dart';
import '../services/location_controller.dart';
import '../widgets/illustrations.dart';
import '../widgets/location_widgets.dart';
import '../widgets/ui.dart';
import 'my_reports_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  HomeLocation? _home;
  List<PersonalContact> _contacts = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
    localDataResetNotifier.addListener(_load);
  }

  @override
  void dispose() {
    localDataResetNotifier.removeListener(_load);
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await ProfileStore.loadProfile();
    final c = await ProfileStore.loadContacts();
    final h = await ProfileStore.loadHome();
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = p.name;
      _notesCtrl.text = p.notes;
      _home = h;
      _contacts = c;
      _loaded = true;
    });
  }

  Future<void> _saveProfile() async {
    await ProfileStore.saveProfile(EmergencyProfile(
      name: _nameCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profil tersimpan.')));
  }

  Future<void> _addContact() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Kontak Darurat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Nomor HP'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true) return;

    final phone = phoneCtrl.text.replaceAll(RegExp(r'[\s\-()]'), '');
    final name = nameCtrl.text.trim();
    if (name.isEmpty || phone.length < 5) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Nama dan nomor HP wajib diisi dengan benar.')));
      return;
    }
    setState(() => _contacts = [..._contacts, PersonalContact(name: name, phone: phone)]);
    await ProfileStore.saveContacts(_contacts);
  }

  Future<void> _deleteContact(int i) async {
    setState(() => _contacts = [..._contacts]..removeAt(i));
    await ProfileStore.saveContacts(_contacts);
  }

  Future<void> _setHomeFromCurrent() async {
    final c = locationController;
    final ll = c.latLng;
    if (ll == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Lokasi saat ini belum tersedia. Aktifkan lokasi dulu.')));
      return;
    }
    final h = HomeLocation(lat: ll.latitude, lng: ll.longitude, label: c.label);
    await ProfileStore.saveHome(h);
    if (!mounted) return;
    setState(() => _home = h);
  }

  Future<void> _clearHome() async {
    await ProfileStore.saveHome(null);
    if (!mounted) return;
    setState(() => _home = null);
  }

  /// Lokasi rumah/domisili (opsional, disimpan hanya di HP) + saklar lokasi
  /// + pintasan laporan.
  Widget _locationSettings(BuildContext context) {
    return Card(
      child: Column(children: [
        ListenableBuilder(
          listenable: locationController,
          builder: (_, __) => SwitchListTile(
            secondary: const Icon(Icons.location_on),
            title: const Text('Gunakan lokasi saat ini'),
            subtitle: const Text(
                'Hanya aktif saat aplikasi dibuka. Tidak ada pelacakan di latar belakang dan tidak ada riwayat lokasi yang dikirim ke server.'),
            value: locationController.enabled,
            onChanged: (v) async {
              if (v) {
                await requestLocationWithRationale(context);
                if (!locationController.enabled) {
                  await locationController.setEnabled(true);
                }
              } else {
                await locationController.setEnabled(false);
              }
            },
          ),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.home),
          title: const Text('Lokasi rumah / domisili'),
          subtitle: Text(_home == null
              ? 'Belum diatur. Beda dengan lokasi saat ini; dipakai sebagai cadangan cuaca bila GPS tidak tersedia. Tersimpan hanya di HP.'
              : _home!.label.isEmpty
                  ? '${_home!.lat.toStringAsFixed(4)}, ${_home!.lng.toStringAsFixed(4)}'
                  : _home!.label),
          trailing: _home == null
              ? TextButton(
                  onPressed: _setHomeFromCurrent,
                  child: const Text('Pakai lokasi saat ini'))
              : IconButton(
                  tooltip: 'Hapus lokasi rumah',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _clearHome),
        ),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.assignment_turned_in),
          title: const Text('Laporan Saya'),
          subtitle: const Text('Pantau status laporan kejadianmu'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const MyReportsScreen())),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Profil Darurat'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
              cacheExtent: 10000,
              padding: const EdgeInsets.all(16),
              children: [
                _ProfileHeader(nameCtrl: _nameCtrl),
                const SizedBox(height: 12),
                const _AccountCard(),
                const SizedBox(height: 12),
                const IllustrationBanner(
                  kind: IllustrationKind.profile,
                  title: 'Profil & lokasi darurat',
                  subtitle: 'Lokasi saat ini menggantikan golongan darah di profil.',
                  height: 104,
                ),
                const SizedBox(height: 12),
                const LocationCard(),
                const SizedBox(height: 8),
                _locationSettings(context),
                const SizedBox(height: 12),
                Card(
                  color: cs.primaryContainer,
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Data ini disimpan hanya di HP kamu dan dipakai saat '
                      'menekan "Share My Location" supaya pesan darurat lebih '
                      'lengkap dan otomatis dikirim ke kontak pilihanmu.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Data Diri',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Nama lengkap',
                      prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Catatan medis (alergi, penyakit)',
                      prefixIcon: Icon(Icons.medical_information)),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saveProfile,
                  icon: const Icon(Icons.save),
                  label: const Text('Simpan Profil'),
                ),
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(
                    child: Text('Kontak Darurat Pribadi',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  TextButton.icon(
                    onPressed: _addContact,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah'),
                  ),
                ]),
                if (_contacts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                        'Belum ada kontak. Tambahkan keluarga atau teman '
                        'terdekat yang akan menerima lokasimu saat darurat.'),
                  ),
                for (var i = 0; i < _contacts.length; i++)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(_contacts[i].name),
                      subtitle: Text(_contacts[i].phone),
                      trailing: IconButton(
                        tooltip: 'Hapus kontak ${_contacts[i].name}',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteContact(i),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}


class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<AppUser?>(
      valueListenable: authNotifier,
      builder: (context, user, _) {
        if (user == null) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Text('Akun & Akses Admin',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Chip(
                      label: Text(Backend.modeLabel,
                          style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ]),
                  const SizedBox(height: 4),
                  const Text(
                      'Masuk untuk mengirim laporan terverifikasi, memantau status, atau membuka Panel Admin.'),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AuthScreen())),
                    icon: const Icon(Icons.login),
                    label: const Text('Masuk / Daftar'),
                  ),
                ],
              ),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  CircleAvatar(
                    backgroundColor: user.role.color.withValues(alpha: 0.16),
                    child: Icon(
                      user.isAdmin ? Icons.admin_panel_settings : Icons.person,
                      color: user.role.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name.isEmpty ? user.email : user.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        Text(user.email, style: const TextStyle(fontSize: 12)),
                        Text(
                          'Trust Score: ${user.trustScore}/100 • ${Backend.modeLabel}',
                          style: TextStyle(
                              fontSize: 11, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(user.role.label,
                        style: TextStyle(
                            color: user.role.color,
                            fontWeight: FontWeight.w700,
                            fontSize: 11)),
                    backgroundColor: user.role.color.withValues(alpha: 0.12),
                    visualDensity: VisualDensity.compact,
                  ),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  if (user.isAdmin)
                    FilledButton.icon(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const AdminScreen())),
                      icon: const Icon(Icons.admin_panel_settings),
                      label: const Text('Buka Panel Admin'),
                    ),
                  OutlinedButton.icon(
                    onPressed: AuthService.signOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Keluar'),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Kartu ringkas di atas Profil: avatar inisial, nama, dan wilayah saat ini.
class _ProfileHeader extends StatelessWidget {
  final TextEditingController nameCtrl;
  const _ProfileHeader({required this.nameCtrl});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: nameCtrl,
      builder: (context, v, _) {
        final name = v.text.trim();
        final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0B2A4A), Color(0xFF1F5A96)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              child: Text(initial,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name.isEmpty ? 'Belum diisi' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  ListenableBuilder(
                    listenable: locationController,
                    builder: (_, __) => Text(
                        locationController.hasLocation
                            ? locationController.label
                            : 'Lokasi belum tersedia',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ]),
        );
      },
    );
  }
}
