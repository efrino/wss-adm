import '../models/api_response.dart';
import '../models/user_model.dart';
import 'api_service.dart';
import '../config/api_config.dart';

class UserService {
  /// Get NIK Data
  static Future<ApiResponse<UserModel>> getNikData(String nik) async {
    if (nik.isEmpty) {
      return ApiResponse.error('NIK tidak boleh kosong');
    }

    final response = await ApiService.get(
      ApiConfig.nikData,
      params: {'nik': nik},
    );

    if (response.success && response.data != null) {
      // Check if data is valid
      if (response.data!['nik'] != null) {
        final user = UserModel.fromJson(response.data!);
        return ApiResponse.success(user, message: 'Data operator ditemukan');
      } else {
        return ApiResponse.error('NIK tidak ditemukan');
      }
    }

    return ApiResponse.error(response.message);
  }
}