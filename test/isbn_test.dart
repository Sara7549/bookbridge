import 'package:bookbridge/providers/scan_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cleanIsbn', () {
    test('accepts a valid ISBN-13', () {
      expect(cleanIsbn('9780735211292'), '9780735211292');
    });

    test('ignores spaces and hyphens', () {
      expect(cleanIsbn('978-0-7352-1129-2'), '9780735211292');
      expect(cleanIsbn(' 978 0735211292 '), '9780735211292');
    });

    test('rejects an ISBN-13 with a wrong check digit (misread barcode)', () {
      expect(cleanIsbn('9780735211293'), isNull);
    });

    test('rejects barcodes that are not books', () {
      expect(cleanIsbn('5012345678900'), isNull);
    });

    test('accepts valid ISBN-10 numbers, including a trailing X', () {
      expect(cleanIsbn('0306406152'), '0306406152');
      expect(cleanIsbn('080442957x'), '080442957X');
    });

    test('rejects an ISBN-10 with a wrong check digit', () {
      expect(cleanIsbn('0306406153'), isNull);
    });

    test('rejects text and wrong lengths', () {
      expect(cleanIsbn(''), isNull);
      expect(cleanIsbn('hello'), isNull);
      expect(cleanIsbn('12345'), isNull);
    });
  });
}
