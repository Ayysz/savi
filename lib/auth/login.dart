import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../models/inventaris.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  bool register = false, hidden = true;
  String nama = '', nim = '', email = '', password = '';
  @override
  Widget build(BuildContext c) {
    final vm = SaviScope.of(c);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: form,
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(26, 28, 26, 32),
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/savi.png',
                          height: 54,
                          width: 54,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Savi',
                            style: TextStyle(
                              fontSize: 29,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.3,
                            ),
                          ),
                          Text('Inventaris UKM'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 46),
                  Text(
                    register ? 'Daftar anggota' : 'Masuk ke Savi',
                    style: Theme.of(c).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    register
                        ? 'Gunakan email aktif untuk mengajukan pinjaman.'
                        : 'Kelola barang dan pinjaman UKM Anda.',
                  ),
                  const SizedBox(height: 26),
                  if (register) ...[
                    field('Nama lengkap', (v) => nama = v),
                    field('NIM / nomor anggota', (v) => nim = v),
                  ],
                  TextFormField(
                    key: const ValueKey('email'),
                    initialValue: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    onChanged: (v) => email = v,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) =>
                        v == null ||
                            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(v.trim())
                        ? 'Masukkan alamat email yang valid.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('password'),
                    initialValue: password,
                    obscureText: hidden,
                    onChanged: (v) => password = v,
                    decoration: InputDecoration(
                      labelText: 'Kata sandi',
                      suffixIcon: IconButton(
                        tooltip: hidden
                            ? 'Tampilkan kata sandi'
                            : 'Sembunyikan kata sandi',
                        icon: Icon(
                          hidden
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => hidden = !hidden),
                      ),
                    ),
                    validator: (v) => v == null || v.length < 6
                        ? 'Gunakan minimal 6 karakter.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  SubmitButton(register ? 'Daftar' : 'Masuk', () async {
                    if (!form.currentState!.validate()) return;
                    if (!vm.online) {
                      throw SaviException(
                        register
                            ? 'Registrasi butuh koneksi internet.'
                            : 'Login pertama butuh koneksi internet.',
                      );
                    }
                    if (register) {
                      final active = await vm.register(
                        nama,
                        nim,
                        email,
                        password,
                      );
                      if (!active && mounted) {
                        setState(() => register = false);
                        toast(
                          context,
                          'Periksa email Anda untuk mengonfirmasi akun.',
                        );
                      }
                    } else {
                      await vm.login(email, password);
                    }
                  }, icon: register ? Icons.person_add_alt : Icons.login),
                  TextButton(
                    onPressed: () => setState(() => register = !register),
                    child: Text(
                      register
                          ? 'Sudah punya akun? Masuk'
                          : 'Belum punya akun? Daftar',
                    ),
                  ),
                  if (!vm.configured)
                    const Text(
                      'Konfigurasi Supabase belum tersedia di build ini.',
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
