import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'app.dart';
import 'utils/shared_prefs.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize SharedPreferences
  await SharedPrefs.init();

  // Get and save device info
  await _initDeviceInfo();

  runApp(const WssApp());
}

Future<void> _initDeviceInfo() async {
  try {
    final deviceInfo = DeviceInfoPlugin();
    final androidInfo = await deviceInfo.androidInfo;
    final deviceId = '${androidInfo.brand} ${androidInfo.model}';
    await SharedPrefs.saveDeviceId(deviceId);
  } catch (e) {
    await SharedPrefs.saveDeviceId('Unknown Device');
  }
}
