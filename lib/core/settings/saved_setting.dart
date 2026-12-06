import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's saved preferences. Overridden in `main()` once they are loaded.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not loaded'),
);

/// A yes or no setting saved across launches under [key]; [fallback] until
/// it is chosen.
///
/// ```dart
/// final cardImagesEnabledProvider =
///     NotifierProvider<SavedBool, bool>(() => SavedBool('cardImages'));
/// ```
class SavedBool extends Notifier<bool> {
  SavedBool(this.key, {this.fallback = true});

  final String key;
  final bool fallback;

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(key) ?? fallback;

  void set(bool value) {
    ref.read(sharedPreferencesProvider).setBool(key, value);
    state = value;
  }
}

/// One of [values] saved across launches by its name under [key];
/// [fallback] until one is chosen, or when the saved name is no longer one.
class SavedChoice<T extends Enum> extends Notifier<T> {
  SavedChoice(this.key, this.values, this.fallback);

  final String key;
  final List<T> values;
  final T fallback;

  @override
  T build() => values.asNameMap()[ref.read(sharedPreferencesProvider).getString(key)] ?? fallback;

  void select(T value) {
    ref.read(sharedPreferencesProvider).setString(key, value.name);
    state = value;
  }
}

/// A number between [lowest] and [highest] saved across launches under [key];
/// [fallback] until it is set.
class SavedNumber extends Notifier<double> {
  SavedNumber(this.key, {required this.fallback, required double min, required double max})
      : lowest = min,
        highest = max;

  final String key;
  final double fallback;
  final double lowest;
  final double highest;

  @override
  double build() => ref.read(sharedPreferencesProvider).getDouble(key) ?? fallback;

  void set(double value) {
    final clamped = value.clamp(lowest, highest).toDouble();
    ref.read(sharedPreferencesProvider).setDouble(key, clamped);
    state = clamped;
  }
}
