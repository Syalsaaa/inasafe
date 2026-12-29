import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Jenis bencana / kejadian.
enum DisasterType { banjir, gempa, longsor, tsunami, erupsi, kebakaran, lainnya }

extension DisasterTypeX on DisasterType {
  /// Jenis yang punya data peta risiko.
  static const riskTypes = [
    DisasterType.banjir,
    DisasterType.gempa,
    DisasterType.longsor,
  ];

  String get label => switch (this) {
        DisasterType.banjir => 'Banjir',
        DisasterType.gempa => 'Gempa Bumi',
        DisasterType.longsor => 'Tanah Longsor',
        DisasterType.tsunami => 'Tsunami',
        DisasterType.erupsi => 'Erupsi Gunung Api',
        DisasterType.kebakaran => 'Kebakaran',
        DisasterType.lainnya => 'Lainnya',
      };

  IconData get icon => switch (this) {
        DisasterType.banjir => Icons.water,
        DisasterType.gempa => Icons.vibration,
        DisasterType.longsor => Icons.landslide,
        DisasterType.tsunami => Icons.waves,
        DisasterType.erupsi => Icons.terrain,
        DisasterType.kebakaran => Icons.local_fire_department,
        DisasterType.lainnya => Icons.warning_amber,
      };
}

enum RiskLevel { rendah, sedang, tinggi }

extension RiskLevelX on RiskLevel {
  String get label => switch (this) {
        RiskLevel.rendah => 'Rendah',
        RiskLevel.sedang => 'Sedang',
        RiskLevel.tinggi => 'Tinggi',
      };

  Color get color => switch (this) {
        RiskLevel.rendah => Colors.green,
        RiskLevel.sedang => Colors.orange,
        RiskLevel.tinggi => Colors.red,
      };
}

class RiskRegion {
  final String id;
  final String name;
  final LatLng center;

  const RiskRegion({
    required this.id,
    required this.name,
    required this.center,
  });
}

enum FacilityType { rumahSakit, puskesmas, klinik, kesehatanLain, damkar, bpbd, evakuasi }

extension FacilityTypeX on FacilityType {
  String get label => switch (this) {
        FacilityType.rumahSakit => 'Rumah Sakit',
        FacilityType.puskesmas => 'Puskesmas',
        FacilityType.klinik => 'Klinik',
        FacilityType.kesehatanLain => 'Fasilitas Kesehatan Lain',
        FacilityType.damkar => 'Pemadam Kebakaran',
        FacilityType.bpbd => 'Kantor BPBD',
        FacilityType.evakuasi => 'Titik Evakuasi',
      };

  IconData get icon => switch (this) {
        FacilityType.rumahSakit => Icons.local_hospital,
        FacilityType.puskesmas => Icons.medical_services,
        FacilityType.klinik => Icons.healing,
        FacilityType.kesehatanLain => Icons.medication,
        FacilityType.damkar => Icons.fire_truck,
        FacilityType.bpbd => Icons.account_balance,
        FacilityType.evakuasi => Icons.flag,
      };

  /// Fasilitas layanan kesehatan (bukan lembaga penanggulangan bencana).
  bool get isHealth =>
      this == FacilityType.rumahSakit ||
      this == FacilityType.puskesmas ||
      this == FacilityType.klinik ||
      this == FacilityType.kesehatanLain;

  /// Urutan prioritas saat ditampilkan (kecil = lebih penting).
  int get priority => index;
}

class Facility {
  final String name;
  final FacilityType type;
  final LatLng location;
  final String? phone;
  final String? address;

  /// Sumber data. Semua fasilitas InaSafe berasal dari OpenStreetMap
  /// (disunting relawan), BUKAN data resmi.
  final String source;

  /// true hanya bila InaSafe benar-benar memverifikasi fasilitas ini.
  /// Saat ini tidak ada proses verifikasi, jadi selalu false.
  final bool verified;

  const Facility({
    required this.name,
    required this.type,
    required this.location,
    this.phone,
    this.address,
    this.source = 'OpenStreetMap',
    this.verified = false,
  });
}

/// Fasilitas beserta jarak lurus (garis lurus, bukan jarak tempuh) dari pengguna.
class NearbyFacility {
  final Facility facility;
  final double distanceM;
  const NearbyFacility(this.facility, this.distanceM);

  String get distanceText => distanceM < 1000
      ? '${distanceM.round()} m'
      : '${(distanceM / 1000).toStringAsFixed(distanceM < 10000 ? 1 : 0)} km';
}

class EmergencyContact {
  final String name;
  final String number;
  final IconData icon;
  const EmergencyContact(this.name, this.number, this.icon);
}

class SafetyGuide {
  final DisasterType type;
  final List<String> before;
  final List<String> during;
  final List<String> after;
  const SafetyGuide({
    required this.type,
    required this.before,
    required this.during,
    required this.after,
  });
}

enum ReportStatus { menunggu, terverifikasi, ditolak }

extension ReportStatusX on ReportStatus {
  String get label => switch (this) {
        ReportStatus.menunggu => 'Menunggu Verifikasi',
        ReportStatus.terverifikasi => 'Terverifikasi',
        ReportStatus.ditolak => 'Ditolak',
      };

  Color get color => switch (this) {
        // Cukup gelap agar teks putih pada chip terbaca (kontras >= 4.5:1).
        ReportStatus.menunggu => const Color(0xFFB45309),
        ReportStatus.terverifikasi => const Color(0xFF2E7D32),
        ReportStatus.ditolak => const Color(0xFFC62828),
      };
}

/// Satu entri riwayat/audit sebuah laporan (tabel report_history).
class ReportEvent {
  final String action; // submitted | verified | rejected | reopened | deleted
  final String? actorName;
  final String? actorRole;
  final String? fromStatus;
  final String? toStatus;
  final String? note;
  final DateTime time;
  const ReportEvent({
    required this.action,
    this.actorName,
    this.actorRole,
    this.fromStatus,
    this.toStatus,
    this.note,
    required this.time,
  });

  String get label => switch (action) {
        'submitted' => 'Laporan dikirim',
        'verified' => 'Diverifikasi admin',
        'rejected' => 'Ditolak admin',
        'reopened' => 'Dikembalikan ke antrean',
        'deleted' => 'Laporan dihapus',
        _ => action,
      };

  factory ReportEvent.fromSupabase(Map<String, dynamic> j) => ReportEvent(
        action: (j['action'] ?? '').toString(),
        actorName: j['actor_name'] as String?,
        actorRole: j['actor_role'] as String?,
        fromStatus: j['from_status'] as String?,
        toStatus: j['to_status'] as String?,
        note: j['note'] as String?,
        time: DateTime.tryParse((j['created_at'] ?? '').toString())?.toLocal() ??
            DateTime.now(),
      );
}

class IncidentReport {
  final String id;
  final DisasterType type;
  final String locationText;
  final double? lat;
  final double? lng;
  final String description;

  /// Waktu laporan dikirim (created_at).
  final DateTime time;

  /// Waktu kejadian menurut pelapor. null pada data lama = sama dengan [time].
  final DateTime? incidentAt;
  final String? extraInfo;
  final ReportStatus status;
  final String? reporterName;

  /// Nama admin yang memverifikasi/menolak laporan (jika sudah ditinjau).
  final String? reviewerName;
  final DateTime? reviewedAt;

  /// Alasan penolakan (hanya terisi bila status ditolak).
  final String? rejectionReason;

  /// Foto laporan (maks 3). Mode server: path objek di bucket private
  /// `report-photos`. Mode lokal: path file di HP.
  final List<String> photoPaths;

  /// Indikator verifikasi multi-lapis (anti-hoaks).
  final bool isLiveCapture;
  final int? confidenceScore;
  final int corroborationCount;

  const IncidentReport({
    required this.id,
    required this.type,
    required this.locationText,
    this.lat,
    this.lng,
    required this.description,
    required this.time,
    this.incidentAt,
    this.extraInfo,
    this.status = ReportStatus.menunggu,
    this.reporterName,
    this.reviewerName,
    this.reviewedAt,
    this.rejectionReason,
    this.photoPaths = const [],
    this.isLiveCapture = true,
    this.confidenceScore,
    this.corroborationCount = 1,
  });

  /// Skor kepercayaan 0–100 (memakai hasil server jika ada, atau estimasi lokal).
  int get effectiveConfidence {
    if (confidenceScore != null) return confidenceScore!.clamp(0, 100);
    var score = 25;
    if (isLiveCapture) score += 20;
    if (lat != null && lng != null) score += 20;
    if (photoPaths.isNotEmpty) score += 15;
    if (description.trim().length >= 20) score += 10;
    if (corroborationCount >= 3) {
      score += 10;
    } else if (corroborationCount == 2) {
      score += 5;
    }
    return score.clamp(0, 100);
  }

  DateTime get occurredAt => incidentAt ?? time;

  /// ID pendek untuk ditampilkan ke pengguna (8 karakter pertama UUID).
  String get shortId {
    final c = id.replaceAll('-', '');
    return (c.length <= 8 ? c : c.substring(0, 8)).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'locationText': locationText,
        'lat': lat,
        'lng': lng,
        'description': description,
        'time': time.toIso8601String(),
        'incidentAt': incidentAt?.toIso8601String(),
        'extraInfo': extraInfo,
        'status': status.name,
        'reporterName': reporterName,
        'reviewerName': reviewerName,
        'reviewedAt': reviewedAt?.toIso8601String(),
        'rejectionReason': rejectionReason,
        'photos': photoPaths,
        'isLiveCapture': isLiveCapture,
        if (confidenceScore != null) 'confidenceScore': confidenceScore,
        'corroborationCount': corroborationCount,
      };

  /// Baris dari tabel `emergency_reports` di Supabase.
  factory IncidentReport.fromSupabase(Map<String, dynamic> j) {
    final typeId = (j['disaster_type_id'] as num?)?.toInt() ??
        DisasterType.values.length;
    final idx = (typeId - 1).clamp(0, DisasterType.values.length - 1).toInt();
    DateTime? dt(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    return IncidentReport(
      id: j['id'].toString(),
      type: DisasterType.values[idx],
      locationText: (j['location_text'] ?? '').toString(),
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      description: (j['description'] ?? '').toString(),
      time: dt(j['created_at']) ?? DateTime.now(),
      incidentAt: dt(j['incident_at']),
      extraInfo: j['extra_info'] as String?,
      status: ReportStatus.values.firstWhere(
        (s) => s.name == j['status'],
        orElse: () => ReportStatus.menunggu,
      ),
      reporterName: j['reporter_name'] as String?,
      reviewerName: j['reviewed_by_name'] as String?,
      reviewedAt: dt(j['reviewed_at']),
      rejectionReason: j['rejection_reason'] as String?,
      photoPaths: ((j['photo_urls'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      isLiveCapture: (j['is_live_capture'] as bool?) ?? true,
      confidenceScore: (j['confidence_score'] as num?)?.toInt(),
      corroborationCount: (j['corroboration_count'] as num?)?.toInt() ?? 1,
    );
  }

  factory IncidentReport.fromJson(Map<String, dynamic> j) => IncidentReport(
        id: j['id'] as String,
        type: DisasterType.values.byName(j['type'] as String),
        locationText: j['locationText'] as String,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        description: j['description'] as String,
        time: DateTime.parse(j['time'] as String),
        incidentAt: j['incidentAt'] == null
            ? null
            : DateTime.tryParse(j['incidentAt'] as String),
        extraInfo: j['extraInfo'] as String?,
        status: ReportStatus.values.byName(j['status'] as String),
        reporterName: j['reporterName'] as String?,
        reviewerName: j['reviewerName'] as String?,
        reviewedAt: j['reviewedAt'] == null
            ? null
            : DateTime.tryParse(j['reviewedAt'] as String),
        rejectionReason: j['rejectionReason'] as String?,
        photoPaths: ((j['photos'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        isLiveCapture: (j['isLiveCapture'] as bool?) ?? true,
        confidenceScore: (j['confidenceScore'] as num?)?.toInt(),
        corroborationCount: (j['corroborationCount'] as num?)?.toInt() ?? 1,
      );
}
