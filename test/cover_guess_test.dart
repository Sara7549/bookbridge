import 'package:bookbridge/services/gemini_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CoverGuess', () {
    test('builds the exact search first and the plain text last', () {
      const guess = CoverGuess('The Undercover Economist', 'Tim Harford');
      expect(guess.queries, [
        'intitle:"The Undercover Economist" inauthor:"Tim Harford"',
        'intitle:"The Undercover Economist"',
        'The Undercover Economist Tim Harford',
      ]);
    });

    test('skips the author search when the author is unknown', () {
      const guess = CoverGuess('Dune', null);
      expect(guess.queries, ['intitle:"Dune"', 'Dune']);
      expect(guess.searchText, 'Dune');
    });

    test('removes quotes that would break the search', () {
      const guess = CoverGuess('The "Big" Book', null);
      expect(guess.queries.first, 'intitle:"The Big Book"');
    });
  });
}
