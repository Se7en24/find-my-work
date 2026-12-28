import '../../../core/format.dart';
import '../../../data/employer/job_models.dart';
import '../../../data/identity/models.dart';
import 'post_logic.dart';

/// A draft older than this is dropped.
const Duration draftMaxAge = Duration(days: 7);

/// Eight or more digits, with the spaces and marks people put in a number.
final RegExp _phoneLike = RegExp(r'\+?\d(?:[\s\-.()]*\d){7,}');

/// Typed text without anything that looks like a phone number: the server
/// refuses numbers in a job, and none is written to the phone's storage.
String stripPhoneNumbers(String text) => text.replaceAll(_phoneLike, '');

/// Only what the draft needs to come back. Errors, banners and touch marks of
/// one visit are not kept.
Map<String, dynamic> draftToJson(PostDraft d, DateTime nowUtc) => {
  'request_id': d.requestId,
  'category': d.categorySlug,
  'filled_note': d.filledNoteShown,
  'title': stripPhoneNumbers(d.title),
  'title_touched': d.titleTouched,
  'day': FmwFormat.dayKey(d.dayFor(nowUtc)),
  'start_min': d.startMin,
  'end_min': d.endMin,
  'start_touched': d.startTouched,
  'end_touched': d.endTouched,
  'amount': stripPhoneNumbers(d.amount),
  'pay_type': d.payType.wire,
  'pay_type_touched': d.payTypeTouched,
  'needed': d.needed,
  'backups': d.backups,
  'backups_touched': d.backupsTouched,
  'place': d.place.name,
  if (d.otherPin != null) ...{'lat': d.otherPin!.lat, 'lng': d.otherPin!.lng},
  'kind': d.otherKind?.name,
  'landmark': stripPhoneNumbers(d.landmark),
  'description': stripPhoneNumbers(d.description),
  'description_touched': d.descriptionTouched,
  'reqs': [for (final r in d.reqs) r.name],
};

/// The draft as saved. A day that has passed becomes Tomorrow.
PostDraft? draftFromJson(Map<String, dynamic> j, DateTime nowUtc) {
  try {
    final id = j['request_id'];
    if (id is! String) return null;
    final d = PostDraft(requestId: id)
      ..categorySlug = j['category'] as String?
      ..filledNoteShown = j['filled_note'] == true
      ..title = (j['title'] as String?) ?? ''
      ..titleTouched = j['title_touched'] == true
      ..startMin = (j['start_min'] as num?)?.toInt() ?? 9 * 60
      ..endMin = (j['end_min'] as num?)?.toInt() ?? 17 * 60
      ..startTouched = j['start_touched'] == true
      ..endTouched = j['end_touched'] == true
      ..amount = (j['amount'] as String?) ?? ''
      ..payType = PayType.parse(j['pay_type'] as String?)
      ..payTypeTouched = j['pay_type_touched'] == true
      ..needed = (j['needed'] as num?)?.toInt() ?? 1
      ..backups = (j['backups'] as num?)?.toInt() ?? 0
      ..backupsTouched = j['backups_touched'] == true
      ..place = PlaceChoice.values.asNameMap()[j['place']] ?? PlaceChoice.saved
      ..otherKind = PlaceKind.values.asNameMap()[j['kind']]
      ..landmark = (j['landmark'] as String?) ?? ''
      ..description = (j['description'] as String?) ?? ''
      ..descriptionTouched = j['description_touched'] == true
      ..reqs = {
        if (j['reqs'] is List)
          for (final r in j['reqs'] as List) ?ReqChip.values.asNameMap()[r],
      };
    final lat = j['lat'];
    final lng = j['lng'];
    if (lat is num && lng is num) d.otherPin = GeoPoint(lat.toDouble(), lng.toDouble());
    final day = DateTime.tryParse('${j['day']}T00:00:00Z');
    final today = Ist.day(nowUtc);
    final tomorrow = today.add(const Duration(days: 1));
    if (day == null || day.isBefore(today)) {
      d.dateMode = DateMode.tomorrow;
    } else if (FmwFormat.dayKey(day) == FmwFormat.dayKey(today)) {
      d.dateMode = DateMode.today;
    } else if (FmwFormat.dayKey(day) == FmwFormat.dayKey(tomorrow)) {
      d.dateMode = DateMode.tomorrow;
    } else {
      d
        ..dateMode = DateMode.custom
        ..customDay = DateTime.utc(day.year, day.month, day.day);
    }
    return d;
  } catch (_) {
    return null;
  }
}
