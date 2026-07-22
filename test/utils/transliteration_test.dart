import 'package:flutter_test/flutter_test.dart';
import '../../lib/utils/transliteration.dart';

void main() {
  group('Devanagari Transliteration Unit Tests', () {
    test('Strict ASCII Check', () {
      final text = Transliterator.transliteratePhrase('नमस्ते जेवलास का मी जेवले काय झालं खाना खाया क्या तू कुठे आहेस');
      for (int i = 0; i < text.length; i++) {
        expect(text.codeUnitAt(i) <= 0x7F, true, reason: 'Character ${text[i]} is not ASCII');
      }
    });

    test('Test cases from requirements', () {
      expect(Transliterator.transliteratePhrase('जेवलास का'), 'jevlas ka');
      expect(Transliterator.transliteratePhrase('मी जेवले'), 'mi jevle');
      expect(Transliterator.transliteratePhrase('काय झालं'), 'kay zala');
      expect(Transliterator.transliteratePhrase('खाना खाया क्या'), 'khana khaya kya');
      expect(Transliterator.transliteratePhrase('तू कुठे आहेस'), 'tu kuthe ahes');
      expect(Transliterator.transliteratePhrase('नमस्ते'), 'namaste');
    });

    test('Mixed content handling', () {
      expect(Transliterator.transliteratePhrase('मेरा doubt है'), 'mera doubt hai');
      expect(Transliterator.transliteratePhrase('मी study करतोय'), 'mi study kartoy');
    });
  });
}
