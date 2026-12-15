import 'package:flutter/material.dart';
import 'package:last_launcher/app.dart';
import 'package:last_launcher/launcher.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final launcher = Launcher(
    prefs: await SharedPreferences.getInstance(),
    appChannel: AppChannel()..initialize(),
  );
  await launcher.start();
  runApp(LastLauncherApp(launcher: launcher));
}
