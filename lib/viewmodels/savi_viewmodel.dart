import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../helpers/db_helper.dart';
import '../models/inventaris.dart';
import '../services/media_service.dart';
import '../services/notification_service.dart';
import '../services/remote_backend.dart';
import '../services/sync_service.dart';

class SaviViewModel extends ChangeNotifier {
  final SupabaseClient? client;
  final SharedPreferences prefs;
  final NotificationService notifications;
  SaviViewModel(this.client, this.prefs, this.notifications);
  DbHelper? _local;
  SyncService? _sync;
  SupabaseRemoteBackend? _remote;
  MediaService? media;
  String? uid;
  String get email => client?.auth.currentUser?.email ?? '';
  Data profile = {};
  List<Data> barang = [], loans = [], queue = [];
  bool get admin => profile['role'] == 'admin';
  bool online = true, syncing = false, closing = false, _disposed = false;
  bool get configured => client != null;
  String? error, lastSync;
  ThemeMode get theme =>
      ThemeMode.values.byName(prefs.getString('theme') ?? 'system');
  bool get reminder => prefs.getBool('reminder') ?? true;
  int get hour => prefs.getInt('hour') ?? 8;
  int get minute => prefs.getInt('minute') ?? 0;
  StreamSubscription<List<ConnectivityResult>>? _network;
  StreamSubscription<AuthState>? _auth;
  Timer? _retry;
  int _failures = 0;
  Future<void>? _running;
  bool _again = false;
  bool _hasTransport = true;
  void changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    _hasTransport = (await Connectivity().checkConnectivity()).any(
      (v) => v != ConnectivityResult.none,
    );
    online = _hasTransport;
    final session = client?.auth.currentSession;
    if (session != null) await enter(session.user.id);
    _auth = client?.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedOut && uid != null && !closing) {
        unawaited(logout());
      }
    });
    _network = Connectivity().onConnectivityChanged.listen((values) {
      _hasTransport = values.any((v) => v != ConnectivityResult.none);
      online = _hasTransport;
      changed();
      if (online && uid != null) unawaited(sync());
    });
  }

  Future<void> login(String email, String password) async {
    if (client == null) {
      throw const SaviException('Supabase belum dikonfigurasi untuk APK ini.');
    }
    final r = await client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    await enter(r.user!.id);
  }

  Future<bool> register(
    String nama,
    String nim,
    String email,
    String password,
  ) async {
    if (client == null) {
      throw const SaviException('Supabase belum dikonfigurasi untuk APK ini.');
    }
    final r = await client!.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'nama': nama.trim(), 'nim': nim.trim()},
    );
    if (r.session != null) await enter(r.user!.id);
    return r.session != null;
  }

  Future<void> enter(String user) async {
    final db = await DbHelper.open(user);
    _local = db;
    _remote = SupabaseRemoteBackend(client!);
    _sync = SyncService(db, _remote!, userId: user);
    media = MediaService(user, client!);
    final cached = prefs.getString('profile_$user');
    profile = cached == null
        ? {
            'uuid': user,
            'nama':
                client!.auth.currentUser?.userMetadata?['nama'] ?? 'Anggota',
            'role': 'peminjam',
            'nim': '',
          }
        : jsonDecode(cached);
    lastSync = prefs.getString('last_$user');
    uid = user;
    await reload();
    unawaited(sync());
  }

  Future<void> reload() async {
    final db = _local;
    if (db == null || closing) return;
    final result = await Future.wait([
      db.rows('profiles'),
      db.rows('barang'),
      db.rows('peminjaman'),
      db.queue(),
    ]);
    if (_local != db || closing) return;
    final people = {for (final p in result[0]) p['uuid']: p};
    profile = people[uid] ?? profile;
    await prefs.setString('profile_$uid', jsonEncode(profile));
    barang = result[1];
    final names = {for (final b in barang) b['uuid']: b['nama']};
    loans = [
      for (final p in result[2])
        if (admin || p['peminjam_id'] == uid)
          {
            ...p,
            'nama_barang': names[p['barang_id']] ?? 'Barang dihapus',
            'peminjam_nama':
                people[p['peminjam_id']]?['nama'] ?? profile['nama'],
          },
    ];
    queue = result[3];
    changed();
  }

  Future<void> sync({bool retry = false}) {
    if (uid == null || closing || !_hasTransport) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _run(retry).whenComplete(() {
      _running = null;
      if (_again && !closing) {
        _again = false;
        unawaited(sync());
      }
    });
  }

  Future<void> _run(bool retry) async {
    syncing = true;
    error = null;
    changed();
    _retry?.cancel();
    try {
      await _sync!.run(retry: retry);
      online = true;
      _failures = 0;
      lastSync = DateTime.now().toIso8601String();
      await prefs.setString('last_$uid', lastSync!);
    } catch (e) {
      if (networkFailure(e)) {
        online = false;
        _failures++;
        if (_failures <= 5 && !closing) {
          final seconds = [5, 30, 120, 120, 120][_failures - 1];
          _retry = Timer(Duration(seconds: seconds), () => unawaited(sync()));
        }
      } else {
        error = message(e);
      }
    } finally {
      await reload();
      if (!closing && uid != null) {
        try {
          if (!notifications.permissionRequested ||
              (online &&
                  notifications.token == null &&
                  notifications.firebase)) {
            await notifications.register(
              client!,
              uid!,
              () => unawaited(sync()),
            );
          }
          await notifications.reconcile(loans, uid!, reminder, hour, minute);
        } catch (_) {
          /* Gangguan layanan notifikasi tidak membatalkan sinkronisasi data. */
        }
      }
      syncing = false;
      changed();
    }
  }

  static String message(Object e) {
    if (networkFailure(e)) {
      return 'Koneksi ke server terputus. Periksa internet Anda.';
    }
    if (e is AuthException) {
      return switch (e.code) {
        'invalid_credentials' => 'Email atau kata sandi salah.',
        'email_not_confirmed' => 'Konfirmasi email sebelum masuk.',
        'user_already_exists' => 'Email sudah terdaftar.',
        _ => 'Autentikasi gagal. Periksa isian dan koneksi Anda.',
      };
    }
    if (e is PostgrestException) return e.message;
    if (e is SaviException) return e.message;
    return 'Operasi gagal. Periksa izin, koneksi, lalu coba lagi.';
  }

  Future<void> save(String table, String id, String op, Data data) async {
    await _local!.save(table, id, op, data);
    await reload();
    unawaited(sync());
  }

  Future<void> saveBarang(String? id, Data data) async {
    if (!admin) throw const SaviException('Khusus admin.');
    await save(
      'barang',
      id ?? const Uuid().v4(),
      id == null ? 'insert' : 'update',
      data,
    );
  }

  Future<void> deleteBarang(String id) async {
    if (!admin) throw const SaviException('Khusus admin.');
    if (loans.any(
      (p) =>
          p['barang_id'] == id &&
          ['menunggu', 'dipinjam'].contains(p['status']),
    )) {
      throw const SaviException(
        'Barang masih memiliki peminjaman aktif atau menunggu.',
      );
    }
    await save('barang', id, 'delete', {
      'deleted_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> request(Data b, Data p) async {
    final validation = cekPengajuan(
      p['jumlah'],
      b['stok_tersedia'],
      DateTime.parse(p['tanggal_pinjam']),
      DateTime.parse(p['tanggal_jatuh_tempo']),
    );
    if (validation != null) throw SaviException(validation);
    await save('peminjaman', const Uuid().v4(), 'insert', {
      'peminjam_id': uid,
      'barang_id': b['uuid'],
      ...p,
    });
  }

  Future<void> cancel(String id) =>
      save('peminjaman', id, 'update', {'status': 'dibatalkan'});
  Future<void> process(
    String action,
    String id, {
    String? reason,
    String? condition,
    String? note,
    String? photo,
  }) async {
    if (!online) throw const SaviException('Butuh koneksi internet.');
    if (!admin) throw const SaviException('Khusus admin.');
    final params = <String, dynamic>{'p_id': id};
    if (action == 'tolak') params['p_alasan'] = reason;
    if (action == 'kembalikan') {
      if (photo == null) {
        throw const SaviException('Ambil foto kondisi barang.');
      }
      params.addAll({
        'p_kondisi': condition,
        'p_catatan': note,
        'p_foto_url': await _remote!.upload(
          'foto-kondisi',
          '$id/${const Uuid().v4()}.jpg',
          photo,
        ),
      });
    }
    await client!.rpc('${action}_peminjaman', params: params);
    await sync();
  }

  Future<void> discard(Data q) async {
    await _running;
    await _local!.discard(q['entity'], q['entity_uuid']);
    await reload();
    unawaited(sync());
  }

  Future<void> settings({
    ThemeMode? mode,
    bool? enabled,
    TimeOfDay? time,
  }) async {
    if (mode != null) await prefs.setString('theme', mode.name);
    if (enabled != null) await prefs.setBool('reminder', enabled);
    if (time != null) {
      await prefs.setInt('hour', time.hour);
      await prefs.setInt('minute', time.minute);
    }
    changed();
    if (uid != null) {
      await notifications.reconcile(loans, uid!, reminder, hour, minute);
    }
  }

  Future<void> logout() async {
    if (closing) return;
    closing = true;
    _retry?.cancel();
    _again = false;
    try {
      await _running;
      await notifications.logout(client!);
      try {
        await client!.auth
            .signOut(scope: SignOutScope.local)
            .timeout(const Duration(seconds: 5));
      } catch (e) {
        if (client!.auth.currentSession != null || !networkFailure(e)) rethrow;
      }
      final db = _local?.db;
      if (db != null) {
        final file = db.path;
        await db.close();
        await deleteDatabase(file);
      }
      await media?.clearCache();
      await media?.clearOriginals();
      await prefs.remove('profile_$uid');
      await prefs.remove('last_$uid');
      _local = null;
      uid = null;
      profile = {};
      loans = [];
      barang = [];
      queue = [];
      lastSync = null;
      error = null;
    } finally {
      closing = false;
      changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _auth?.cancel();
    _network?.cancel();
    super.dispose();
  }
}
