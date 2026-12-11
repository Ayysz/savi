import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../models/inventaris.dart';

typedef Reminder = ({int id, tz.TZDateTime at, String body});
List<Reminder> reminders(
  List<Data> loans,
  String uid,
  int hour,
  int minute,
  tz.TZDateTime now,
) {
  final result = <Reminder>[];
  for (final p in loans.where(
    (p) => p['peminjam_id'] == uid && p['status'] == 'dipinjam',
  )) {
    final due = DateTime.parse(p['tanggal_jatuh_tempo']);
    final hex = (p['uuid'] as String).replaceAll('-', '');
    final base = int.parse(hex.substring(0, 8), radix: 16) & 0x3fffffff;
    for (final offset in [-1, 1]) {
      final at = tz.TZDateTime(
        now.location,
        due.year,
        due.month,
        due.day + offset,
        hour,
        minute,
      );
      if (at.isAfter(now)) {
        result.add((
          id: base * 2 + (offset == 1 ? 1 : 0),
          at: at,
          body: offset < 0
              ? 'Pinjaman ${p['nama_barang']} jatuh tempo besok.'
              : 'Pinjaman ${p['nama_barang']} terlambat 1 hari.',
        ));
      }
    }
  }
  return result;
}

class NotificationService {
  final plugin = FlutterLocalNotificationsPlugin();
  static const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'peminjaman',
      'Peminjaman',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );
  StreamSubscription<String>? _tokens;
  StreamSubscription<RemoteMessage>? _messages;
  StreamSubscription<RemoteMessage>? _opened;
  String? token;
  bool firebase = false;
  bool permissionRequested = false;
  Future<void> init() async {
    zones.initializeTimeZones();
    tz.setLocalLocation(
      tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier),
    );
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_savi'),
      ),
    );
    try {
      await Firebase.initializeApp();
      firebase = true;
    } on FirebaseException {
      firebase = false;
    } catch (_) {
      firebase = false;
    }
  }

  Future<void> register(
    SupabaseClient client,
    String uid,
    void Function() changed,
  ) async {
    permissionRequested = true;
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    if (!firebase) return;
    Future<void> save(String value) async {
      if (client.auth.currentUser?.id != uid) return;
      await client.from('device_tokens').upsert({
        'token': value,
        'user_id': uid,
      });
      token = value;
    }

    await _tokens?.cancel();
    await _messages?.cancel();
    await _opened?.cancel();
    _tokens = FirebaseMessaging.instance.onRegistered.listen((t) async {
      try {
        await save(t);
      } catch (_) {
        /* Pendaftaran diulang saat sinkron berikutnya. */
      }
    });
    _messages = FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n != null) {
        unawaited(
          plugin.show(
            id: m.hashCode & 0x7fffffff,
            title: n.title,
            body: n.body,
            notificationDetails: details,
          ),
        );
      }
      changed();
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen((_) => changed());
    await FirebaseMessaging.instance.register();
  }

  Future<void> reconcile(
    List<Data> loans,
    String uid,
    bool enabled,
    int hour,
    int minute,
  ) async {
    final wanted = enabled
        ? reminders(loans, uid, hour, minute, tz.TZDateTime.now(tz.local))
        : <Reminder>[];
    final ids = wanted.map((r) => r.id).toSet();
    for (final previous in await plugin.pendingNotificationRequests()) {
      if (!ids.contains(previous.id)) await plugin.cancel(id: previous.id);
    }
    for (final r in wanted) {
      await plugin.zonedSchedule(
        id: r.id,
        scheduledDate: r.at,
        title: 'Pengingat Savi',
        body: r.body,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> logout(SupabaseClient client) async {
    await _messages?.cancel();
    await _opened?.cancel();
    await _tokens?.cancel();
    await plugin.cancelAll();
    if (firebase) {
      try {
        final old = token;
        if (old != null) {
          await client
              .from('device_tokens')
              .delete()
              .eq('token', old)
              .timeout(const Duration(seconds: 3));
        }
      } catch (_) {
        /* Saat offline token juga dirotasi di perangkat. */
      }
      try {
        await FirebaseMessaging.instance.unregister().timeout(
          const Duration(seconds: 3),
        );
      } catch (_) {}
    }
    token = null;
  }
}
