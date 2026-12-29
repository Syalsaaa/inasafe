import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inasafe/models/gempa.dart';

Map<String, dynamic> gempaJson({
  String potensi = 'Tidak berpotensi tsunami',
  String magnitude = '5.6',
  String dateTime = '2026-12-11T09:30:00+00:00',
}) =>
    {
      'Tanggal': '11 Des 2026',
      'Jam': '16:30:00 WIB',
      'DateTime': dateTime,
      'Coordinates': '-7.70,110.20',
      'Lintang': '7.70 LS',
      'Bujur': '110.20 BT',
      'Magnitude': magnitude,
      'Kedalaman': '10 km',
      'Wilayah': 'Pusat gempa di laut 30 km BaratDaya Bantul',
      'Potensi': potensi,
      'Dirasakan': 'III Bantul',
      'Shakemap': '20261211.mmi.jpg',
    };

String autogempaBody({String potensi = 'Tidak berpotensi tsunami'}) =>
    jsonEncode({
      'Infogempa': {'gempa': gempaJson(potensi: potensi)}
    });

String listBody() => jsonEncode({
      'Infogempa': {
        'gempa': [gempaJson(), gempaJson(magnitude: '5.1')]
      }
    });

Gempa sampleGempa({String potensi = 'Tidak berpotensi tsunami'}) =>
    Gempa.fromJson(gempaJson(potensi: potensi));

/// Menjalankan [body] dengan http.get/post diganti klien tiruan.
Future<T> withClient<T>(
        Future<T> Function() body, Future<http.Response> Function(http.Request) h) =>
    http.runWithClient(body, () => MockClient(h));
