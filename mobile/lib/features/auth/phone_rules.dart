/// Phone number rules of UX 2.1.2 (the server repeats them).
enum PhoneCheck { incomplete, badStart, tooLong, ok }

/// Keeps digits only and removes a pasted country code (`91` on 12 digits) or
/// trunk zero (`0` on 11 digits).
String normalisePhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  return d;
}

PhoneCheck checkPhone(String digits) {
  if (digits.isNotEmpty && !RegExp('^[6-9]').hasMatch(digits)) return PhoneCheck.badStart;
  if (digits.length > 10) return PhoneCheck.tooLong;
  if (digits.length < 10) return PhoneCheck.incomplete;
  return PhoneCheck.ok;
}

/// "98765 43210" for display in the code screen, "+91 98765 43210" with prefix.
String formatPhone(String digits10) =>
    digits10.length == 10 ? '+91 ${digits10.substring(0, 5)} ${digits10.substring(5)}' : '+91 $digits10';
