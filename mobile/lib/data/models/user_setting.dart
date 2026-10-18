/// Representasi baris tabel user_setting dari response API Laravel.
class UserSetting {
  const UserSetting({required this.bahasa, required this.kecepatanSuara});

  final String bahasa; // 'id' | 'en'
  final double kecepatanSuara;

  static const defaultValue = UserSetting(bahasa: 'id', kecepatanSuara: 0.5);

  factory UserSetting.fromJson(Map<String, dynamic> json) {
    return UserSetting(
      bahasa: json['bahasa'] as String? ?? defaultValue.bahasa,
      kecepatanSuara:
          _toDouble(json['kecepatan_suara']) ?? defaultValue.kecepatanSuara,
    );
  }

  /// Backend bisa mengirim angka sebagai num (JSON number) atau String
  /// (kolom float PostgreSQL lewat PDO). Terima keduanya.
  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  UserSetting copyWith({String? bahasa, double? kecepatanSuara}) {
    return UserSetting(
      bahasa: bahasa ?? this.bahasa,
      kecepatanSuara: kecepatanSuara ?? this.kecepatanSuara,
    );
  }
}