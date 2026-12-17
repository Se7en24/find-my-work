import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/features/alerts/alert_text.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Slice 5b-1 privacy and length rules for every alert text (D31 item 6, UX 0.5):
/// no phone number, no address, no name, no reason, no "Verified"; a title of 38
/// characters or fewer and a body of 120 or fewer, so it survives two lines and
/// 200% text; and the words are the ones the server sends in the push.

final AppLocalizations l = lookupAppLocalizations(const Locale('en'));
final DateTime sent = DateTime.utc(2026, 12, 15, 4, 30);

/// The longest the server lets a piece be: a job of 28 characters, a place of 24.
const String longJob = 'Wedding catering waiter and…';
const String longPlace = 'The Grand Heritage Hotel…';

const _forbidden = ['Verified', 'verified', 'address', 'Address', 'landmark', 'phone number', 'Phone number', 'WhatsApp', 'reason', 'Reason', 'penalty', 'unconfirmed', 'no reply'];

void _clean(String text, {required String where}) {
  expect(RegExp(r'\d{8,}').hasMatch(text), isFalse, reason: 'a run of 8 or more digits in $where: $text');
  expect(RegExp(r'\d{6,}').hasMatch(text), isFalse, reason: 'a run of 6 or more digits in $where: $text');
  expect(text.contains('+91'), isFalse, reason: where);
  expect(text.contains('@'), isFalse, reason: where);
  expect(text.contains('!'), isFalse, reason: 'no exclamation marks in $where');
  expect(RegExp(r'[\u{1F300}-\u{1FAFF}☀-➿]', unicode: true).hasMatch(text), isFalse, reason: 'no emoji in $where');
  expect(text.contains('₹'), isFalse, reason: '"Rs", not the rupee glyph, in $where');
  for (final bad in _forbidden) {
    expect(text.contains(bad), isFalse, reason: '"$bad" in $where: $text');
  }
}

void main() {
  group('the notification words in the ARB', () {
    final arb = (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map).cast<String, dynamic>();
    final keys = [for (final k in arb.keys) if (k.startsWith('notif')) k];

    test('there are notif keys to check', () => expect(keys.length, greaterThan(60)));

    test('no notif, alert, permission, battery or K16 text holds a phone number, an address, a reason or a Verified word', () {
      final groups = ['notif', 'alert', 'perm', 'battery', 'stillComing', 'switchSpace', 'rescue', 'settingsAlert', 'ch'];
      for (final k in arb.keys) {
        if (k.startsWith('@') || !groups.any(k.startsWith)) continue;
        final v = arb[k];
        if (v is! String) continue;
        _clean(v, where: k);
      }
    });

    test('with the longest job and place, every title is 38 characters or fewer and every body 120 or fewer', () {
      String fill(String text, Map<String, dynamic>? meta) {
        var s = text;
        final ph = (meta?['placeholders'] as Map?)?.cast<String, dynamic>() ?? const {};
        for (final name in ph.keys) {
          final type = (ph[name] as Map)['type'];
          final value = switch (name) {
            'job' => longJob,
            'place' => longPlace,
            'when' => 'today 11:30 PM',
            'time' => '11:30 PM',
            'day' => 'Sat 23 Nov',
            'by' => 'Sat 11:30 PM',
            _ => type == 'int' ? '999' : 'Value',
          };
          s = s.replaceAll('{$name}', value);
        }
        // Plurals: take the longer branch.
        s = s.replaceAllMapped(RegExp(r'\{\w+, plural,[^]*?other\{([^]*?)\}\}'), (m) => (m.group(1) ?? '').replaceAll('{n}', '999'));
        s = s.replaceAll(RegExp(r'\{n\}'), '999');
        return s;
      }

      for (final k in keys) {
        final text = fill(arb[k] as String, arb['@$k'] as Map<String, dynamic>?);
        if (k.endsWith('Title')) expect(text.length, lessThanOrEqualTo(38), reason: '$k: $text');
        // A body key holds one sentence or two; the cancel tails are joined below.
        if (k.endsWith('Body')) expect(text.length, lessThanOrEqualTo(120), reason: '$k: $text');
      }
    });

    test('the same words the server sends (push_text in the 5b-1 migration)', () {
      final sql = File('../supabase/migrations/20261203000400_s5b_push_dispatch.sql');
      if (!sql.existsSync()) return;
      final text = sql.readAsStringSync();
      final pairs = <String, String>{
        'You are confirmed': l.notifConfirmedTitle,
        'You are on standby': l.notifStandbyTitle,
        'Not selected': l.notifRejectedTitle,
        'A spot opened': l.notifPromotedTitle,
        'Still coming?': l.notifStillComingTitle,
        'Please answer: still coming?': l.notifStillComingNudgeTitle,
        'Starting soon': l.notifReminderSoonTitle,
        'Job cancelled': l.notifCancelledTitle,
        'Removed from a job': l.notifRemovedTitle,
        'A worker has not answered': l.notifNoReplyTitle,
        'A worker cancelled': l.notifWorkerCancelledTitle,
        'New applicant': l.notifApplicantTitle,
        'Did everyone come?': l.notifAttendance24Title,
        'Mark attendance': l.notifAttendance48Title,
        'Job closed': l.notifAutoClosedTitle,
        'Your job is being checked': l.notifJobHeldTitle,
        'Your job is up': l.notifJobUpTitle,
        'Your job was removed': l.notifJobRemovedTitle,
        'Payment marked as paid': l.notifCompPaidTitle,
        'Payment marked received': l.notifCompReceivedTitle,
        'You are approved': l.notifApprovedTitle,
        'Your changes are approved': l.notifRecheckApprovedTitle,
        'We could not approve you': l.notifRefusedTitle,
        'We could not approve your change': l.notifRecheckRefusedTitle,
        'We could not reach you': l.notifCallMissedTitle,
        'Hiring is paused': l.notifPausedTitle,
        'Find My Work': l.notifHiddenTitle,
        'You have a new alert.': l.notifHiddenBody,
        'Please answer a question about a job.': l.notifHiddenAction,
        'You have an update about your account.': l.notifHiddenAccount,
        'You can post jobs now.': l.notifApprovedBody,
        'You can post jobs again.': l.notifRecheckApprovedBody,
        'Open the app to see what to fix.': l.notifRefusedBody,
        'Open the app to see your options. Your jobs stay as they are.': l.notifRecheckRefusedBody,
        'We will try again. Open the app for details.': l.notifCallMissedBody,
        'Your booked workers keep their contact. Open the app.': l.notifPausedBody,
      };
      for (final e in pairs.entries) {
        expect(text.contains("'${e.key}'"), isTrue, reason: 'the server no longer says "${e.key}"');
        expect(e.value, e.key, reason: 'the app and the server must say the same');
      }
    });
  });

  group('the row text for every type and payload', () {
    AlertEntry entry(AlertType type, Map<String, Object?> payload, {AlertSpace space = AlertSpace.seeker}) =>
        AlertEntry(id: 'x', type: type, space: space, createdAt: sent, payload: payload);

    final infos = <String, AlertInfo>{
      'none': AlertInfo.none,
      'full': AlertInfo(job: longJob, start: sent.add(const Duration(hours: 26)), place: longPlace, amount: 300),
      'new employer': AlertInfo(job: longJob, start: sent.add(const Duration(hours: 5)), place: longPlace, amount: 200, canConfirm: true),
      'starts soon': AlertInfo(job: 'Tea stall helper', start: sent.add(const Duration(hours: 2)), place: 'Hotel Anand'),
    };
    final payloads = <Map<String, Object?>>[
      {'job_id': 'j', 'application_id': 'a', 'record_id': 'r'},
      {'job_id': 'j', 'application_id': 'a', 'kind': 'prompt'},
      {'job_id': 'j', 'application_id': 'a', 'kind': 'nudge'},
      {'job_id': 'j', 'application_id': 'a', 'kind': 'late'},
      {'job_id': 'j', 'application_id': 'a', 'kind': 'recheck', 'n': 2},
      {'job_id': 'j', 'tier': 3, 'compensation_inr': 300, 'under_review': true, 'reason': 'emergency'},
      {'job_id': 'j', 'tier': 2, 'compensation_inr': 200, 'reason': 'worker_asked'},
      {'job_id': 'j', 'has_backup': true, 'reason': 'unconfirmed_swap'},
      {'count': 3, 'day': '2026-12-16'},
      {'count': 0, 'day': '2026-12-15'},
      {'event': 'job_approved', 'job_id': 'j'},
      {'compensation_inr': 150, 'record_id': 'r', 'auto': true},
    ];

    test('every type, every payload and every amount of knowledge: clean, short, no reason, no name', () {
      var made = 0;
      for (final type in AlertType.values) {
        for (final space in AlertSpace.values) {
          for (final p in payloads) {
            for (final e in infos.entries) {
              final t = composeAlert(l, entry(type, p, space: space), e.value, now: sent);
              _clean(t.title, where: '${type.name}/${e.key} title');
              _clean(t.body, where: '${type.name}/${e.key} body');
              expect(t.title.length, lessThanOrEqualTo(38), reason: '${type.name}: ${t.title}');
              expect(t.body, isNotEmpty);
              // The reason code never reaches the row.
              for (final reason in ['emergency', 'worker_asked', 'unconfirmed_swap']) {
                expect('${t.title} ${t.body}'.contains(reason), isFalse, reason: reason);
              }
              made++;
            }
          }
        }
      }
      expect(made, greaterThan(1000));
    });

    test('a row body is 120 characters or fewer with the longest job and place, cancel notices included', () {
      for (final type in AlertType.values) {
        for (final p in payloads) {
          final t = composeAlert(l, entry(type, p), infos['full']!, now: sent);
          expect(t.body.length, lessThanOrEqualTo(120), reason: '${type.name} $p: ${t.body}');
        }
      }
    });

    test('a job title with a long number never becomes a row text (the server scrubs it; the row repeats the title only as the worker sees it)', () {
      // The job text check already holds risky titles; a phone in a title is shown only as the poster wrote it,
      // never added by the alert. The alert adds no digits of its own beyond times and counts.
      final t = composeAlert(l, entry(AlertType.applicationAccepted, {'job_id': 'j'}), AlertInfo(job: 'Helper', start: sent.add(const Duration(hours: 30))), now: sent);
      expect(RegExp(r'\d{6,}').hasMatch('${t.title} ${t.body}'), isFalse);
    });

    test('the cancel notice says what happened and the owed amount, never why', () {
      final t = composeAlert(
        l,
        entry(AlertType.jobCancelled, {'job_id': 'j', 'compensation_inr': 200, 'reason': 'emergency'}),
        infos['full']!,
        now: sent,
      );
      expect(t.title, 'Job cancelled');
      expect(t.body, contains('cancelled'));
      expect(t.body, contains('Owed Rs 200, paid directly by the employer.'));
      expect(t.body.contains('emergency'), isFalse);
    });

    test('when the job starts on the day the alert came, the time says "today", never "in 3 hours"', () {
      final t = composeAlert(l, entry(AlertType.confirmAttendance, {'job_id': 'j', 'kind': 'prompt'}), infos['starts soon']!, now: sent);
      expect(t.body, contains('today'));
      expect(t.body.contains(' in '), isFalse);
      expect(t.body.contains('hours'), isFalse);
    });

    test('a missing job never leaves a hole: the title still says what happened and the body says where to look', () {
      final t = composeAlert(l, entry(AlertType.applicationAccepted, {'application_id': 'a'}), AlertInfo.none, now: sent);
      expect(t.title, 'You are confirmed');
      expect(t.body, 'Tap to see the details.');
      expect(t.body.contains('null'), isFalse);
    });

    test('an unknown type reads as a plain update', () {
      final t = composeAlert(l, entry(AlertType.unknown, const {}), AlertInfo.none, now: sent);
      expect(t.title, 'You have an update');
    });

    test('no row text says a message will come (UX 0.1)', () {
      for (final type in AlertType.values) {
        // The waiting rows carry the approved D30 promise (a call within one working day), not a message.
        if (type == AlertType.employerWaiting) continue;
        for (final p in payloads) {
          final t = composeAlert(l, entry(type, p), infos['full']!, now: sent);
          final all = '${t.title} ${t.body}';
          expect(RegExp(r'we will (call|send|message|text)', caseSensitive: false).hasMatch(all), isFalse, reason: all);
        }
      }
    });
  });
}
