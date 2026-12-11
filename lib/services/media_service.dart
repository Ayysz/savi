import 'dart:convert';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/inventaris.dart';

class MediaService {
  final String userId;
  final SupabaseClient client;
  MediaService(this.userId, this.client);
  Future<Directory> directory(String name) async {
    final root = await getApplicationDocumentsDirectory();
    return Directory('${root.path}/savi/$userId/$name').create(recursive: true);
  }

  Future<String?> pick(ImageSource source) async {
    final image = await ImagePicker().pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1280,
    );
    if (image == null) return null;
    final dir = await directory('original');
    final file = await File(image.path)
        .copy('${dir.path}/${const Uuid().v4()}.jpg');
    return file.path;
  }

  Future<File?> photo(String bucket, String? key, String? local) async {
    if (local != null && File(local).existsSync()) return File(local);
    if (key == null || key.isEmpty) return null;
    final dir = await directory('cache');
    final dest = File('${dir.path}/$bucket-${Uri.encodeComponent(key)}');
    if (await dest.exists()) return dest;
    final bytes = await client.storage.from(bucket).download(key);
    final temp = File('${dest.path}.${const Uuid().v4()}.part');
    await temp.writeAsBytes(bytes, flush: true);
    return temp.rename(dest.path);
  }

  Future<void> clearCache() async {
    await (await directory('cache')).delete(recursive: true);
  }

  Future<void> clearOriginals() async {
    await (await directory('original')).delete(recursive: true);
  }
}

class LocationService {
  static Future<LatLng> gps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const SaviException('Aktifkan layanan lokasi di pengaturan HP.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const SaviException('Izinkan akses lokasi di pengaturan aplikasi.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
    return LatLng(pos.latitude, pos.longitude);
  }

  static Future<String?> address(LatLng point) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'accept-language': 'id',
    });
    final r = await http
        .get(uri, headers: {'User-Agent': 'Savi/1.0 (com.unpam.sipeh02.savi)'})
        .timeout(const Duration(seconds: 5));
    return r.statusCode == 200
        ? jsonDecode(utf8.decode(r.bodyBytes))['display_name'] as String?
        : null;
  }
}
