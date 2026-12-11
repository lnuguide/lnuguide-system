import 'package:flutter/material.dart';

enum LnuTextSize {
  small('Small', 0.9),
  medium('Medium', 1.0),
  large('Large', 1.2);

  const LnuTextSize(this.label, this.scale);

  final String label;
  final double scale;
}

enum LnuLanguage {
  english('English'),
  filipino('Filipino');

  const LnuLanguage(this.label);

  final String label;
}

/// In-memory settings for this demo. Nothing is saved to a device or account,
/// so every setting returns to its default when the app reloads.
class AppSettings extends ChangeNotifier {
  AppSettings();

  static final instance = AppSettings();

  LnuTextSize _textSize = LnuTextSize.medium;
  bool _highContrast = false;
  bool _largerTargets = false;
  ThemeMode _themeMode = ThemeMode.system;
  bool _pushEnabled = true;
  bool _messageAlerts = true;
  bool _announcementAlerts = true;
  bool _assessmentReminders = true;
  LnuLanguage _language = LnuLanguage.english;

  LnuTextSize get textSize => _textSize;
  bool get highContrast => _highContrast;
  bool get largerTargets => _largerTargets;
  ThemeMode get themeMode => _themeMode;
  bool get pushEnabled => _pushEnabled;
  bool get messageAlerts => _messageAlerts;
  bool get announcementAlerts => _announcementAlerts;
  bool get assessmentReminders => _assessmentReminders;
  LnuLanguage get language => _language;

  void setTextSize(LnuTextSize value) => _update(() => _textSize = value);
  void setHighContrast(bool value) => _update(() => _highContrast = value);
  void setLargerTargets(bool value) => _update(() => _largerTargets = value);
  void setThemeMode(ThemeMode value) => _update(() => _themeMode = value);
  void setPushEnabled(bool value) => _update(() => _pushEnabled = value);
  void setMessageAlerts(bool value) => _update(() => _messageAlerts = value);
  void setAnnouncementAlerts(bool value) =>
      _update(() => _announcementAlerts = value);
  void setAssessmentReminders(bool value) =>
      _update(() => _assessmentReminders = value);
  void setLanguage(LnuLanguage value) => _update(() => _language = value);

  void resetToDefaults() {
    _update(() {
      _textSize = LnuTextSize.medium;
      _highContrast = false;
      _largerTargets = false;
      _themeMode = ThemeMode.system;
      _pushEnabled = true;
      _messageAlerts = true;
      _announcementAlerts = true;
      _assessmentReminders = true;
      _language = LnuLanguage.english;
    });
  }

  void _update(VoidCallback change) {
    change();
    notifyListeners();
  }
}
