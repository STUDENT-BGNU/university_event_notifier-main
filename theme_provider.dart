import 'package:flutter/material.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  Color get cardColor => _isDarkMode ? const Color(0xFF424242) : Colors.white;
  Color get scaffoldBackgroundColor => _isDarkMode ? const Color(0xFF303030) : const Color(0xFFF5F5F5);
}
