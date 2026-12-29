import 'package:flutter/material.dart';
import '../widgets/illustrations.dart';
import '../data/checklist_data.dart';
import '../services/profile_store.dart';
import '../widgets/ui.dart';

class ChecklistScreen extends StatefulWidget {
  const ChecklistScreen({super.key});

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  Set<String> _done = {};
  bool _loaded = false;

  int get _total =>
      prepChecklist.values.fold<int>(0, (sum, l) => sum + l.length);

  @override
  void initState() {
    super.initState();
    ProfileStore.loadChecklist().then((s) {
      if (!mounted) return;
      setState(() {
        _done = s;
        _loaded = true;
      });
    });
  }

  void _toggle(String item, bool v) {
    setState(() => v ? _done.add(item) : _done.remove(item));
    ProfileStore.saveChecklist(_done);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _total == 0 ? 0.0 : _done.length / _total;
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Tas Siaga Bencana'),
        actions: [
          IconButton(
            tooltip: 'Reset',
            icon: const Icon(Icons.restart_alt),
            onPressed: () {
              setState(() => _done = {});
              ProfileStore.saveChecklist(_done);
            },
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
          const IllustrationBanner(
            kind: IllustrationKind.checklist,
            title: 'Tas Siaga',
            subtitle: 'Siapkan perlengkapan sebelum bencana datang.',
            height: 112,
          ),
          const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kesiapan: ${_done.length} dari $_total item',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                              value: progress, minHeight: 10),
                        ),
                        const SizedBox(height: 6),
                        Text(progress == 1
                            ? 'Tas siagamu sudah lengkap!'
                            : 'Centang item yang sudah kamu siapkan.'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in prepChecklist.entries)
                  Card(
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      title: Text(entry.key,
                          style:
                              const TextStyle(fontWeight: FontWeight.bold)),
                      children: [
                        for (final item in entry.value)
                          CheckboxListTile(
                            value: _done.contains(item),
                            onChanged: (v) => _toggle(item, v ?? false),
                            title: Text(item),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
