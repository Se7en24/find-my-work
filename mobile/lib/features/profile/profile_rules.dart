import '../../data/identity/models.dart';

enum NameCheck { ok, empty, chars, tooLong }

final RegExp _nameChars = RegExp(r"^[\p{L}\p{M} .'\-]+$", unicode: true);

/// Seeker name (UX 2.1.9): 2 to 40 characters, letters, spaces, dots,
/// apostrophes and hyphens, no digits.
NameCheck checkPersonName(String raw) {
  final t = raw.trim();
  if (t.length < 2) return NameCheck.empty;
  if (t.runes.length > 40) return NameCheck.tooLong;
  if (!_nameChars.hasMatch(t)) return NameCheck.chars;
  return NameCheck.ok;
}

/// Employer name (UX 2.1.10): 2 to 60 characters; letters, digits, spaces and . , & ' -
NameCheck checkBusinessName(String raw) {
  final t = raw.trim();
  if (t.length < 2) return NameCheck.empty;
  if (t.runes.length > 60) return NameCheck.tooLong;
  if (!RegExp(r"^[\p{L}\p{M}\p{N} .,&'\-]+$", unicode: true).hasMatch(t)) return NameCheck.chars;
  return NameCheck.ok;
}

/// "Arun Kumar" becomes "Arun K."; one word stays as it is.
String maskedName(String raw) {
  final parts = raw.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first;
  return '${parts.first} ${String.fromCharCode(parts.last.runes.first)}.';
}

enum AddressCheck { ok, empty, tooLong }

AddressCheck checkAddress(String raw) {
  final t = raw.trim();
  if (t.length < 5) return AddressCheck.empty;
  if (t.runes.length > 120) return AddressCheck.tooLong;
  return AddressCheck.ok;
}

/// The area whose centre is nearest to [p], or null when the list is empty.
Area? nearestArea(List<Area> areas, GeoPoint p) {
  Area? best;
  var bestD = double.infinity;
  for (final a in areas) {
    final dLat = a.centre.lat - p.lat;
    final dLng = (a.centre.lng - p.lng) * 0.985; // cos(9.6 degrees)
    final d = dLat * dLat + dLng * dLng;
    if (d < bestD) {
      bestD = d;
      best = a;
    }
  }
  return best;
}

const List<int> radiusChoices = [2, 5, 10, 15, 25];
const int maxSkills = 5;
