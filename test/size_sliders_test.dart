import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opack/l10n/app_localizations.dart';
import 'package:opack/l10n/delegates.dart';
import 'package:opack/shared/widgets/size_sliders.dart';

void main() {
  testWidgets('the spacing slider snaps to zero from either side', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: CardSpacingSlider(
          sliderKey: const Key('spacing'),
          min: -80,
          max: 24,
          value: 8,
          onChanged: values.add,
        ),
      ),
    ));
    final slider = tester.widget<Slider>(find.byKey(const Key('spacing')));
    for (final v in [3.0, -3.9, 4.0, 5.0, -6.0, 0.0]) {
      slider.onChanged!(v);
    }
    expect(values, [0, 0, 0, 5, -6, 0]);
    expect(const CardSpacingSlider(min: -80, max: 24, value: 0, onChanged: null, snap: 10).magnetic(-9.5), 0);
  });
}
