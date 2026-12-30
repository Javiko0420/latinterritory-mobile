import 'package:flutter_test/flutter_test.dart';
import 'package:latinterritory/shared/utils/date_only.dart';

void main() {
  test('keeps the picked calendar day in any time zone', () {
    expect(dateOnlyToIso(DateTime(1990, 5, 15)), '1990-05-15T00:00:00.000Z');
  });

  test('keeps the calendar day of a date loaded from the API', () {
    expect(
      dateOnlyToIso(DateTime.parse('1990-05-15T00:00:00.000Z')),
      '1990-05-15T00:00:00.000Z',
    );
  });
}
