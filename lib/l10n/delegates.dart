import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

/// The app's localization delegates: its own strings, then Material,
/// Cupertino and widget strings from `material_ui` (the generated list
/// takes them from `flutter_localizations`, whose Material strings the
/// `material_ui` widgets do not see: French would fall back to English
/// in their dialogs, with a warning at every launch).
const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
