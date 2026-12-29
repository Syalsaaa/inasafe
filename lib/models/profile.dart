/// Profil darurat. Golongan darah DIHAPUS di v5.0: lokasi kini menjadi inti
/// aplikasi (lihat LocationController). Data lama yang masih memuat
/// `bloodType` diabaikan saat dibaca dan tidak ditulis ulang.
class EmergencyProfile {
  final String name;
  final String notes;

  const EmergencyProfile({
    this.name = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {'name': name, 'notes': notes};

  factory EmergencyProfile.fromJson(Map<String, dynamic> j) =>
      EmergencyProfile(
        name: (j['name'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
      );
}

/// Lokasi rumah / domisili yang didaftarkan pengguna secara sukarela.
/// BERBEDA dari lokasi saat ini (posisi GPS sekarang). Hanya disimpan di HP.
class HomeLocation {
  final double lat;
  final double lng;
  final String label;
  const HomeLocation({required this.lat, required this.lng, this.label = ''});

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'label': label};

  factory HomeLocation.fromJson(Map<String, dynamic> j) => HomeLocation(
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        label: (j['label'] ?? '') as String,
      );
}

class PersonalContact {
  final String name;
  final String phone;
  const PersonalContact({required this.name, required this.phone});

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};

  factory PersonalContact.fromJson(Map<String, dynamic> j) =>
      PersonalContact(
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
      );
}
