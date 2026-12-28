enum ShaparakStatus { unrelated, official, fake }

/// Tells the real Shaparak payment gateway from sites that imitate it.
class ShaparakGuard {
  const ShaparakGuard._();

  static const officialDomain = 'shaparak.ir';
  static const _brand = 'shaparak';

  /// Spellings too far from the brand for the one-typo check below.
  static const _knownFakes = ['shprk', 'shaprk', 'shparak', 'shapark'];

  /// Characters that phishing domains swap in because they look alike.
  static const _lookAlikes = {
    '0': 'o',
    '1': 'l',
    '3': 'e',
    '4': 'a',
    '5': 's',
    '@': 'a',
  };

  static ShaparakStatus check(String host) {
    final name = host.toLowerCase();
    if (name == officialDomain || name.endsWith('.$officialDomain')) {
      return ShaparakStatus.official;
    }
    return name.split(RegExp(r'[.\-_]')).any(_imitatesBrand)
        ? ShaparakStatus.fake
        : ShaparakStatus.unrelated;
  }

  static bool _imitatesBrand(String label) {
    final plain = label.split('').map((c) => _lookAlikes[c] ?? c).join();
    if (plain.contains(_brand) || _knownFakes.any(plain.contains)) return true;
    return isOneTypoAway(plain, _brand);
  }

  /// One added, missing, changed or swapped letter between [text] and [name].
  static bool isOneTypoAway(String text, String name) {
    if ((text.length - name.length).abs() > 1) return false;
    var start = 0;
    while (start < text.length &&
        start < name.length &&
        text[start] == name[start]) {
      start++;
    }
    var end = 0;
    while (end < text.length - start &&
        end < name.length - start &&
        text[text.length - 1 - end] == name[name.length - 1 - end]) {
      end++;
    }
    final changed = text.substring(start, text.length - end);
    final original = name.substring(start, name.length - end);
    if (changed.length <= 1 && original.length <= 1) return true;
    return changed.length == 2 &&
        original.length == 2 &&
        changed[0] == original[1] &&
        changed[1] == original[0];
  }
}
