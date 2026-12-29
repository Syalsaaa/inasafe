import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../models/models.dart';

RiskRegion _region(String id, String name, double lat, double lng) =>
    RiskRegion(id: id, name: name, center: LatLng(lat, lng));

/// Daftar kota untuk peta risiko. Hanya koordinat pusat kota; tingkat bahaya
/// diambil langsung dari BNPB InaRISK (lib/services/risk_service.dart).
/// Fasilitas darurat diambil dari OpenStreetMap (facility_service.dart).
class AppData {
  static final regions = <RiskRegion>[
    _region('bna', 'Banda Aceh', 5.5483, 95.3238),
    _region('mdn', 'Medan', 3.5952, 98.6722),
    _region('pdg', 'Padang', -0.9471, 100.4172),
    _region('pku', 'Pekanbaru', 0.5071, 101.4478),
    _region('btm', 'Batam', 1.0456, 104.0305),
    _region('tpi', 'Tanjungpinang', 0.9187, 104.4554),
    _region('jmb', 'Jambi', -1.6101, 103.6131),
    _region('plg', 'Palembang', -2.9761, 104.7754),
    _region('bkl', 'Bengkulu', -3.8004, 102.2655),
    _region('pgk', 'Pangkalpinang', -2.1316, 106.1169),
    _region('blp', 'Bandar Lampung', -5.3971, 105.2668),
    _region('srg', 'Serang', -6.1201, 106.1503),
    _region('jkt', 'Jakarta', -6.2088, 106.8456),
    _region('tng', 'Tangerang', -6.1783, 106.6319),
    _region('bks', 'Bekasi', -6.2383, 106.9756),
    _region('dpk', 'Depok', -6.4025, 106.7942),
    _region('bgr', 'Bogor', -6.5971, 106.806),
    _region('skb', 'Sukabumi', -6.9277, 106.93),
    _region('bdg', 'Bandung', -6.9175, 107.6191),
    _region('crb', 'Cirebon', -6.7063, 108.557),
    _region('smg', 'Semarang', -6.9667, 110.4167),
    _region('clc', 'Cilacap', -7.7261, 109.0154),
    _region('slo', 'Surakarta', -7.5755, 110.8243),
    _region('jog', 'Yogyakarta', -7.7956, 110.3695),
    _region('sby', 'Surabaya', -7.2575, 112.7521),
    _region('mlg', 'Malang', -7.9797, 112.6304),
    _region('dps', 'Denpasar', -8.6705, 115.2126),
    _region('mtr', 'Mataram', -8.5833, 116.1167),
    _region('kpg', 'Kupang', -10.1772, 123.607),
    _region('ptk', 'Pontianak', -0.0263, 109.3425),
    _region('plk', 'Palangka Raya', -2.2161, 113.9135),
    _region('bjm', 'Banjarmasin', -3.3186, 114.5944),
    _region('bpn', 'Balikpapan', -1.2379, 116.8529),
    _region('smr', 'Samarinda', -0.5022, 117.1536),
    _region('trk', 'Tarakan', 3.3, 117.6333),
    _region('mnd', 'Manado', 1.4748, 124.8421),
    _region('gto', 'Gorontalo', 0.5435, 123.0568),
    _region('plu', 'Palu', -0.8917, 119.8707),
    _region('mmj', 'Mamuju', -2.6748, 118.8886),
    _region('mks', 'Makassar', -5.1477, 119.4327),
    _region('kdi', 'Kendari', -3.9985, 122.513),
    _region('amb', 'Ambon', -3.6954, 128.1814),
    _region('tte', 'Ternate', 0.7833, 127.3667),
    _region('mkw', 'Manokwari', -0.8615, 134.062),
    _region('srn', 'Sorong', -0.8762, 131.2558),
    _region('jyp', 'Jayapura', -2.5337, 140.7181),
    _region('mrk', 'Merauke', -8.4932, 140.4018),
  ];


  /// Nomor layanan darurat nasional. Pastikan diverifikasi sebelum rilis.
  static const contacts = <EmergencyContact>[
    EmergencyContact('Darurat Umum', '112', Icons.emergency),
    EmergencyContact('Ambulans / Medis', '119', Icons.medical_services),
    EmergencyContact('Pemadam Kebakaran', '113', Icons.local_fire_department),
    EmergencyContact('Polisi', '110', Icons.local_police),
    EmergencyContact('Basarnas (SAR)', '115', Icons.sailing),
  ];

  static const tips = <String>[
    'Kenali jalur evakuasi dan titik kumpul terdekat dari rumahmu.',
    'Simpan nomor darurat 112 di kontak favorit HP.',
    'Isi daya HP dan power bank sebelum cuaca ekstrem.',
    'Saat gempa: Drop, Cover, Hold On. Jangan berlari keluar saat guncangan.',
    'Jika berada di pantai dan gempa terasa kuat, segera menjauh ke tempat tinggi.',
    'Siapkan tas siaga bencana dan periksa isinya setiap 6 bulan.',
    'Sepakati titik kumpul keluarga jika terpisah saat bencana.',
    'Ikuti informasi resmi dari BMKG dan BPBD, jangan mudah percaya hoaks.',
  ];

  static const guides = <SafetyGuide>[
    SafetyGuide(
      type: DisasterType.banjir,
      before: [
        'Kenali jalur dan tempat evakuasi terdekat.',
        'Siapkan tas siaga: dokumen penting, obat, senter, air minum.',
        'Pantau informasi cuaca dan peringatan dini resmi.',
      ],
      during: [
        'Matikan listrik dan gas bila air mulai masuk rumah.',
        'Segera menuju tempat yang lebih tinggi.',
        'Jangan berjalan atau berkendara melewati arus air.',
      ],
      after: [
        'Kembali ke rumah setelah dinyatakan aman oleh petugas.',
        'Bersihkan rumah, waspadai penyakit akibat air kotor.',
        'Periksa instalasi listrik sebelum digunakan.',
      ],
    ),
    SafetyGuide(
      type: DisasterType.gempa,
      before: [
        'Kenali bagian bangunan yang aman dan jalur keluar.',
        'Amankan lemari dan barang berat agar tidak roboh.',
        'Siapkan tas siaga dan rencana berkumpul keluarga.',
      ],
      during: [
        'Lindungi kepala, berlindung di bawah meja kokoh (Drop, Cover, Hold On).',
        'Jauhi kaca, jendela, dan benda yang bisa jatuh.',
        'Di luar ruangan, menjauh dari bangunan, tiang, dan pohon.',
      ],
      after: [
        'Waspadai gempa susulan.',
        'Periksa diri dan sekitar; beri pertolongan pertama.',
        'Jauhi pantai jika gempa kuat dan ada peringatan tsunami.',
      ],
    ),
    SafetyGuide(
      type: DisasterType.tsunami,
      before: [
        'Kenali daerah rawan tsunami dan jalur evakuasi ke tempat tinggi.',
        'Pahami tanda alam: gempa kuat, air laut surut mendadak, suara gemuruh.',
        'Ikuti latihan evakuasi bila tersedia di daerahmu.',
      ],
      during: [
        'Jika gempa kuat di pantai, jangan menunggu peringatan: segera menjauh dari pantai ke tempat tinggi.',
        'Gunakan jalur evakuasi, hindari sungai dan muara.',
        'Tetap di tempat tinggi sampai ada pernyataan aman dari pihak berwenang.',
      ],
      after: [
        'Tsunami bisa datang berkali-kali, jangan kembali ke pantai terlalu cepat.',
        'Ikuti arahan petugas dan informasi resmi BMKG/BPBD.',
        'Hindari area yang rusak dan kabel listrik yang putus.',
      ],
    ),
    SafetyGuide(
      type: DisasterType.longsor,
      before: [
        'Kenali tanda: retakan tanah, lereng bergeser, air keruh.',
        'Hindari mendirikan bangunan di lereng curam.',
        'Pantau curah hujan tinggi di daerah rawan.',
      ],
      during: [
        'Segera menjauh dari arah longsoran, bergerak ke samping.',
        'Jangan berlindung di bawah tebing atau lereng.',
        'Beri tahu warga sekitar dan hubungi bantuan.',
      ],
      after: [
        'Jangan kembali ke area sebelum dinyatakan aman.',
        'Waspadai longsor susulan.',
        'Laporkan korban atau kerusakan kepada petugas.',
      ],
    ),
    SafetyGuide(
      type: DisasterType.erupsi,
      before: [
        'Kenali status gunung api terdekat dan zona bahaya dari PVMBG.',
        'Siapkan masker, kacamata pelindung, dan tas siaga.',
        'Ketahui jalur dan lokasi pengungsian.',
      ],
      during: [
        'Ikuti perintah evakuasi dan patuhi radius aman yang ditetapkan.',
        'Lindungi pernapasan dengan masker atau kain basah, lindungi mata.',
        'Hindari lembah dan aliran sungai yang bisa dilalui lahar.',
      ],
      after: [
        'Jangan masuk zona bahaya sebelum dinyatakan aman.',
        'Bersihkan abu vulkanik dari atap dengan hati-hati.',
        'Gunakan masker saat membersihkan abu.',
      ],
    ),
    SafetyGuide(
      type: DisasterType.kebakaran,
      before: [
        'Pasang alat pemadam api ringan dan detektor asap.',
        'Periksa kabel listrik dan peralatan gas secara berkala.',
        'Ketahui jalur keluar dan titik kumpul.',
      ],
      during: [
        'Teriak "kebakaran" dan hubungi 113.',
        'Merunduk di bawah asap dan keluar lewat jalur terdekat.',
        'Jangan menggunakan lift. Jangan kembali mengambil barang.',
      ],
      after: [
        'Tunggu pemeriksaan petugas sebelum masuk.',
        'Dapatkan pertolongan medis bila terhirup asap.',
        'Laporkan kejadian dan kerusakan.',
      ],
    ),
  ];
}
