import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/inventaris.dart';

abstract interface class SaviRemoteBackend {
  Future<Data> push(String entity, String id, String op, Data payload);
  Future<List<Data>> pull(String entity, String? since, int offset);
  Future<Data?> find(String entity, String id);
}

class SupabaseRemoteBackend implements SaviRemoteBackend {
  final SupabaseClient client;
  SupabaseRemoteBackend(this.client);
  Future<String> upload(String bucket, String key, String file) async {
    await client.storage
        .from(bucket)
        .upload(
          key,
          File(file),
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return key;
  }

  @override
  Future<Data?> find(String entity, String id) =>
      client.from(entity).select().eq('id', id).maybeSingle();
  @override
  Future<Data> push(String entity, String id, String op, Data payload) async {
    final changes = Data.from(payload)..remove('stok_tersedia');
    final photo = changes.remove('foto_local_path') as String?;
    if (photo != null) {
      final filename = File(photo).uri.pathSegments.last;
      changes['foto_url'] = await upload('foto-barang', '$id/$filename', photo);
    }
    if (op == 'insert') {
      await client
          .from(entity)
          .upsert(
            {'id': id, ...changes},
            onConflict: 'id',
            ignoreDuplicates: true,
          );
    } else {
      var query = client.from(entity).update(changes).eq('id', id);
      if (entity == 'peminjaman') query = query.eq('status', 'menunggu');
      final updated = await query.select().maybeSingle();
      if (updated != null) return updated;
      final current = await find(entity, id);
      if (current != null &&
          changes.entries.every((e) => current[e.key] == e.value)) {
        return current;
      }
      throw const SaviException(
        'Perubahan ditolak. Data sudah berubah atau izin tidak mencukupi.',
      );
    }
    return (await find(entity, id)) ??
        (throw const SaviException('Data tidak ditemukan di server.'));
  }

  @override
  Future<List<Data>> pull(String entity, String? since, int offset) async {
    var query = client.from(entity).select();
    if (since != null) query = query.gte('updated_at', since);
    return await query
        .order('updated_at')
        .order('id')
        .range(offset, offset + 199);
  }
}
