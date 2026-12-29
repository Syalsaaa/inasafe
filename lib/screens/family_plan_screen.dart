import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/family_plan.dart';
import '../models/profile.dart';
import '../services/profile_store.dart';
import '../services/sms_service.dart';
import '../services/family_cloud.dart';
import '../widgets/illustrations.dart';
import '../widgets/ui.dart';

/// Daftar rencana keluarga yang tersimpan. Rencana baru / ubah dibuka di
/// halaman terpisah supaya formulir selalu bersih untuk rencana baru.
class FamilyPlanScreen extends StatefulWidget {
  const FamilyPlanScreen({super.key});

  @override
  State<FamilyPlanScreen> createState() => _FamilyPlanScreenState();
}

class _FamilyPlanScreenState extends State<FamilyPlanScreen> {
  List<FamilyPlan>? _plans;

  @override
  void initState() {
    super.initState();
    localDataResetNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    localDataResetNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await ProfileStore.loadPlans();
    if (mounted) setState(() => _plans = l);
  }

  Future<void> _open([FamilyPlan? plan]) async {
    final saved = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => FamilyPlanEditor(plan: plan)));
    if (saved == true) {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rencana tersimpan di HP ini.')));
    }
  }

  Future<void> _delete(FamilyPlan p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus rencana?'),
        content: Text('"${p.title}" akan dihapus dari HP ini.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await ProfileStore.deletePlan(p.id);
    if (FamilyCloud.available) {
      try {
        await FamilyCloud.delete(p.id);
      } catch (_) {}
    }
    await _load();
  }

  String _date(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final plans = _plans;
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Rencana Keluarga')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Rencana Baru'),
      ),
      body: plans == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                const IllustrationBanner(
                  kind: IllustrationKind.family,
                  title: 'Siapkan keluarga sebelum bencana',
                  subtitle: 'Saat terpisah, rencana ini menentukan di mana bertemu dan siapa menghubungi siapa.',
                  height: 132,
                ),
                const SizedBox(height: 10),
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Cara kerja: 1) isi 4 langkah, 2) sepakati bersama keluarga, '
                      '3) bagikan ke anggota keluarga. Rencana tersimpan di HP dan '
                      'bisa dibuka tanpa internet. Cadangan ke akun bersifat opsional '
                      'dan privat.',
                      style: TextStyle(fontSize: 13, color: cs.onPrimaryContainer),
                    ),
                  ),
                ),
                const SectionHeader('Rencana Tersimpan'),
                if (plans.isEmpty)
                  const EmptyState(
                    kind: IllustrationKind.family,
                    title: 'Belum ada rencana',
                    message: 'Ketuk "Rencana Baru" untuk menyusun titik kumpul, jalur evakuasi, dan kontak keluargamu.',
                  ),
                for (final p in plans)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const GradientIcon(
                                Icons.family_restroom, Color(0xFF43A047),
                                size: 42, radius: 14),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16)),
                                  Text(
                                      '${p.filled} dari ${FamilyPlan.fields.length} isian terisi • ${_date(p.updatedAt)}',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          color: cs.onSurfaceVariant)),
                                ],
                              ),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                              value: p.progress,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(6)),
                          const SizedBox(height: 6),
                          Row(children: [
                            TextButton.icon(
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => FamilyPlanSummary(plan: p))),
                              icon: const Icon(Icons.visibility),
                              label: const Text('Ringkasan'),
                            ),
                            TextButton.icon(
                              onPressed: () => showShareSheet(context, p),
                              icon: const Icon(Icons.send),
                              label: const Text('Bagikan'),
                            ),
                            TextButton.icon(
                              onPressed: () => _open(p),
                              icon: const Icon(Icons.edit),
                              label: const Text('Ubah'),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Hapus rencana ${p.title}',
                              onPressed: () => _delete(p),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Formulir rencana. Rencana baru selalu mulai kosong; "Ubah" memuat isi lama.
class FamilyPlanEditor extends StatefulWidget {
  final FamilyPlan? plan;
  const FamilyPlanEditor({super.key, this.plan});

  @override
  State<FamilyPlanEditor> createState() => _FamilyPlanEditorState();
}

class _FamilyPlanEditorState extends State<FamilyPlanEditor> {
  late final TextEditingController _title = TextEditingController(
      text: widget.plan?.title ?? 'Rencana Keluarga');
  late final Map<String, TextEditingController> _c = {
    for (final k in FamilyPlan.fields.keys)
      k: TextEditingController(text: widget.plan?.values[k] ?? ''),
  };
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = {for (final e in _c.entries) e.key: e.value.text.trim()};
    if (values.values.every((v) => v.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Isi minimal satu kolom sebelum menyimpan.')));
      return;
    }
    setState(() => _saving = true);
    final t = _title.text.trim();
    final plan = FamilyPlan(
      id: widget.plan?.id ?? ProfileStore.newPlanId(),
      title: t.isEmpty ? 'Rencana Keluarga' : t,
      updatedAt: DateTime.now(),
      values: values,
    );
    await ProfileStore.upsertPlan(plan);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(
          title: Text(widget.plan == null ? 'Rencana Baru' : 'Ubah Rencana')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListenableBuilder(
            listenable: Listenable.merge(_c.values.toList()),
            builder: (_, __) {
              final f = _c.values.where((c) => c.text.trim().isNotEmpty).length;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Kelengkapan: $f dari ${_c.length} isian',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                    value: f / _c.length,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8)),
              ]);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Nama rencana', hintText: 'Mis. Rumah Bandung'),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < FamilyPlan.steps.length; i++) ...[
            Row(children: [
              CircleAvatar(radius: 13, child: Text('${i + 1}')),
              const SizedBox(width: 10),
              Expanded(
                child: Text(FamilyPlan.steps[i].$1,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(36, 2, 0, 8),
              child: Text(FamilyPlan.steps[i].$2, style: const TextStyle(fontSize: 12.5)),
            ),
            for (final k in FamilyPlan.steps[i].$3) ...[
              TextField(
                controller: _c[k],
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    labelText: FamilyPlan.fields[k]![0],
                    hintText: FamilyPlan.fields[k]![1]),
              ),
              const SizedBox(height: 12),
            ],
          ],
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
            label: const Text('Simpan Rencana'),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan mudah dibaca satu rencana + cadangan opsional ke akun.
class FamilyPlanSummary extends StatelessWidget {
  final FamilyPlan plan;
  const FamilyPlanSummary({super.key, required this.plan});

  Future<void> _backup(BuildContext context) async {
    final m = ScaffoldMessenger.of(context);
    try {
      await FamilyCloud.push(plan);
      m.showSnackBar(const SnackBar(content: Text('Dicadangkan ke akunmu (privat).')));
    } catch (_) {
      m.showSnackBar(const SnackBar(content: Text('Gagal mencadangkan. Periksa koneksi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: Text(plan.title)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        LinearProgressIndicator(
            value: plan.progress, minHeight: 8, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 6),
        Text('${plan.filled} dari ${FamilyPlan.fields.length} isian terisi'),
        const SizedBox(height: 12),
        for (final e in FamilyPlan.fields.entries)
          Card(
            child: ListTile(
              leading: Icon((plan.values[e.key] ?? '').isEmpty
                  ? Icons.radio_button_unchecked
                  : Icons.check_circle),
              title: Text(e.value[0]),
              subtitle: Text((plan.values[e.key] ?? '').isEmpty
                  ? 'Belum diisi'
                  : plan.values[e.key]!),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => showShareSheet(context, plan),
          icon: const Icon(Icons.send),
          label: const Text('Bagikan ke keluarga'),
        ),
        if (FamilyCloud.available) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _backup(context),
            icon: const Icon(Icons.cloud_upload),
            label: const Text('Cadangkan ke akun (opsional, privat)'),
          ),
        ],
      ]),
    );
  }
}

/// Pilih tujuan: kontak darurat (SMS), aplikasi lain (WhatsApp dll.), atau salin.
Future<void> showShareSheet(BuildContext context, FamilyPlan plan) async {
  final contacts = await ProfileStore.loadContacts();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ShareSheet(plan: plan, contacts: contacts),
  );
}

class _ShareSheet extends StatefulWidget {
  final FamilyPlan plan;
  final List<PersonalContact> contacts;
  const _ShareSheet({required this.plan, required this.contacts});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  late final Set<int> _picked = {
    for (var i = 0; i < widget.contacts.length; i++) i
  };

  String get _text => widget.plan.toShareText();

  Future<void> _sms() async {
    final nums = [
      for (final i in _picked)
        widget.contacts[i].phone.replaceAll(RegExp(r'[^0-9+]'), '')
    ].where((n) => n.isNotEmpty).join(',');
    // Sheet tetap terbuka selama SMS dibuka supaya dialog cadangan
    // (salin / bagikan) punya context yang masih hidup.
    await SmsService.send(context,
        recipients: nums, fullBody: _text, compactBody: _text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final contacts = widget.contacts;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bagikan "${widget.plan.title}"',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 4),
            const Text('Kirim ke siapa?'),
            const SizedBox(height: 8),
            if (contacts.isEmpty)
              Card(
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                      'Belum ada kontak darurat. Tambahkan di tab Profil, atau '
                      'bagikan lewat aplikasi lain di bawah.',
                      style: TextStyle(fontSize: 13)),
                ),
              )
            else ...[
              for (var i = 0; i < contacts.length; i++)
                CheckboxListTile(
                  dense: true,
                  value: _picked.contains(i),
                  onChanged: (v) => setState(
                      () => v == true ? _picked.add(i) : _picked.remove(i)),
                  title: Text(contacts[i].name),
                  subtitle: Text(contacts[i].phone),
                ),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: _picked.isEmpty ? null : _sms,
                icon: const Icon(Icons.sms),
                label: Text('Kirim SMS ke ${_picked.length} kontak'),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(context);
                await SharePlus.instance.share(ShareParams(text: _text));
              },
              icon: const Icon(Icons.share),
              label: const Text('Bagikan lewat WhatsApp / aplikasi lain'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _text));
                if (!context.mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Rencana disalin.')));
              },
              icon: const Icon(Icons.copy),
              label: const Text('Salin teks'),
            ),
          ],
        ),
      ),
    );
  }
}
