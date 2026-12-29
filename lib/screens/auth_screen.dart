import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class AuthScreen extends StatefulWidget {
  /// true jika ditampilkan sebagai gerbang awal aplikasi (menyediakan tombol
  /// "Lanjut sebagai Tamu").
  final bool standalone;
  final VoidCallback? onSuccess;
  final VoidCallback? onSkipGuest;

  const AuthScreen({
    super.key,
    this.standalone = false,
    this.onSuccess,
    this.onSkipGuest,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _register = false;
  bool _loading = false;
  bool _hidePass = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _finishAuth() async {
    if (!mounted) return;
    if (widget.onSuccess != null) {
      widget.onSuccess!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    final res = _register
        ? await AuthService.signUp(
            _nameCtrl.text.trim(),
            email,
            pass,
            phone: _phoneCtrl.text.trim(),
          )
        : await AuthService.signIn(email, pass);
    if (!mounted) return;
    if (res.ok) {
      await _finishAuth();
      return;
    }
    setState(() {
      _loading = false;
      if (res.needsConfirm) {
        _register = false;
        _info = 'Akun dibuat. Cek email kamu untuk konfirmasi, lalu masuk.';
      } else {
        _error = res.message;
      }
    });
  }

  Future<void> _forgot() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _info = null;
        _error = 'Isi email di atas dulu, lalu ketuk "Lupa kata sandi?".';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    final res = await AuthService.resetPassword(email);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res.ok) {
        _info =
            'Jika email terdaftar, tautan pemulihan kata sandi telah dikirim.';
      } else {
        _error = res.message;
      }
    });
  }


  Future<void> _openServerConfigDialog() async {
    final ctrl = TextEditingController65
      (text: ApiClient.baseUrl);
    ServerHealthResult? testRes;
    bool testing = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Koneksi Backend MySQL/XAMPP'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Server REST API',
                    hintText: 'http://10.0.2.2:4000',
                    helperText:
                        'Emulator: http://10.0.2.2:4000\nHP fisik: http://IP-WIFI-LAPTOP:4000\nKosongkan untuk Mode Database Lokal.',
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('Emulator 10.0.2.2'),
                      onPressed: () =>
                          setLocal(() => ctrl.text = 'http://10.0.2.2:4000'),
                    ),
                    ActionChip(
                      label: const Text('Mode Lokal'),
                      onPressed: () => setLocal(() => ctrl.text = ''),
                    ),
                  ],
                ),
                if (testRes != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    testRes!.message,
                    style: TextStyle(
                      fontSize: 12,
                      color: testRes!.ok
                          ? Colors.green.shade800
                          : Theme.of(ctx).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: testing
                  ? null
                  : () async {
                      final u = ctrl.text.trim();
                      if (u.isEmpty) {
                        setLocal(() {
                          testRes = const ServerHealthResult(
                            ok: true,
                            latencyMs: 0,
                            message: 'URL kosong = Mode Database Lokal aktif.',
                          );
                        });
                        return;
                      }
                      setLocal(() => testing = true);
                      final r = await ApiClient.checkHealth(targetBaseUrl: u);
                      if (ctx.mounted) {
                        setLocal(() {
                          testing = false;
                          testRes = r;
                        });
                      }
                    },
              child: Text(testing ? 'Mengecek...' : 'Tes Koneksi'),
            ),
            FilledButton(
              onPressed: testing
                  ? null
                  : () async {
                      final u = ctrl.text.trim();
                      await Backend.applyRuntimeServerUrl(u);
                      authNotifier.value = null;
                      await AuthService.init();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (mounted) {
      setState(() {
        _error = null;
        _info = Backend.isRestApi
            ? 'Terhubung ke backend: ${ApiClient.baseUrl}'
            : 'Mode aktif: ${Backend.modeLabel}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 14,
                20,
                28,
              ),
              decoration: const BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (!widget.standalone && Navigator.canPop(context))
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                        )
                      else
                        const SizedBox(width: 48),
                      const Spacer(),
                      InkWell(
                        onTap: _loading ? null : _openServerConfigDialog,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.dns_rounded,
                                  size: 14, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                Backend.modeLabel,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.tune_rounded,
                                  size: 13, color: Colors.white70),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const AppLogo(size: 74, onRed: true),
                  const SizedBox(height: 10),
                  Text(
                    _register ? 'Buat Akun InaSafe' : 'Selamat Datang di InaSafe',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Sistem Siaga Bencana, Pelaporan Terverifikasi & Command Center',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            icon: Icon(Icons.login),
                            label: Text('Masuk'),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: Icon(Icons.person_add),
                            label: Text('Daftar'),
                          ),
                        ],
                        selected: {_register},
                        onSelectionChanged: _loading
                            ? null
                            : (s) => setState(() {
                                  _register = s.first;
                                  _error = null;
                                  _info = null;
                                }),
                      ),
                      const SizedBox(height: 18),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_register) ...[
                                  TextFormField(
                                    controller: _nameCtrl,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Nama lengkap',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    validator: (v) =>
                                        (v == null || v.trim().length < 2)
                                            ? 'Nama wajib diisi'
                                            : null,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _phoneCtrl,
                                    keyboardType: TextInputType.phone,
                                    decoration: const InputDecoration(
                                      labelText: 'Nomor HP / WhatsApp (opsional)',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Email tidak valid'
                                          : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _passCtrl,
                                  obscureText: _hidePass,
                                  decoration: InputDecoration(
                                    labelText: 'Kata sandi',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _hidePass
                                          ? 'Tampilkan'
                                          : 'Sembunyikan',
                                      icon: Icon(_hidePass
                                          ? Icons.visibility
                                          : Icons.visibility_off),
                                      onPressed: () => setState(
                                          () => _hidePass = !_hidePass),
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.length < 6)
                                      ? 'Minimal 6 karakter'
                                      : null,
                                ),
                                if (_register) ...[
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _confirmCtrl,
                                    obscureText: _hidePass,
                                    decoration: const InputDecoration(
                                      labelText: 'Konfirmasi kata sandi',
                                      prefixIcon: Icon(Icons.verified_user_outlined),
                                    ),
                                    validator: (v) => v != _passCtrl.text
                                        ? 'Konfirmasi kata sandi tidak cocok'
                                        : null,
                                  ),
                                ],
                                if (_error != null)
                                  Container(
                                    margin: const EdgeInsets.only(top: 12),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: cs.errorContainer,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                          color: cs.onErrorContainer,
                                          fontSize: 13),
                                    ),
                                  ),
                                if (_info != null)
                                  Container(
                                    margin: const EdgeInsets.only(top: 12),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      _info!,
                                      style: TextStyle(
                                          color: Colors.green.shade800,
                                          fontSize: 13),
                                    ),
                                  ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  height: 50,
                                  child: FilledButton(
                                    onPressed: _loading ? null : _submit,
                                    child: _loading
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2))
                                        : Text(_register
                                            ? 'Buat Akun Sekarang'
                                            : 'Masuk'),
                                  ),
                                ),
                                if (!_register)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _loading ? null : _forgot,
                                      child: const Text('Lupa kata sandi?'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (widget.standalone && widget.onSkipGuest != null) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _loading ? null : widget.onSkipGuest,
                          icon: const Icon(Icons.explore_outlined),
                          label: const Text('Lanjut sebagai Tamu (Tanpa Login)'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
