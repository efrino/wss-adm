class UserModel {
  final String nik;
  final String name;
  final String department;
  final String jobTitle;

  UserModel({
    required this.nik,
    required this.name,
    required this.department,
    required this.jobTitle,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      nik: json['nik']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      jobTitle: json['job_title']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nik': nik,
      'name': name,
      'department': department,
      'job_title': jobTitle,
    };
  }

  String get displayName => name.isNotEmpty ? name : 'Unknown';
  String get initials {
    if (name.isEmpty) return '??';
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }
}
