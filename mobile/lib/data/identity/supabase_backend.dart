import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../core/mode.dart';
import 'api_error.dart';
import 'models.dart';
import 'repositories.dart';

/// Turns anything thrown by the Supabase client into an [ApiError].
/// [duringLogin] tells GoTrue refusals apart: a 4xx while sending or checking
/// a code is a code problem, not a session problem.
ApiError mapSupabaseError(Object e, {bool duringLogin = false}) {
  if (e is ApiError) return e;
  if (e is sb.PostgrestException) {
    final code = e.code ?? '';
    if (code == '42501' || code == 'PGRST301' || code == 'PGRST303') return const ApiError(ApiErrorCode.unauthorized);
    if (code == '22P02') return const ApiError(ApiErrorCode.invalidMode);
    final mapped = ApiErrorCode.fromServer(e.message);
    if (mapped != ApiErrorCode.unknown) return ApiError(mapped, hint: e.hint);
    return const ApiError(ApiErrorCode.server);
  }
  if (e is sb.AuthRetryableFetchException) return const ApiError(ApiErrorCode.network);
  if (e is sb.AuthException) {
    final status = e.statusCode ?? '';
    final code = e.code ?? '';
    if (code == 'over_sms_send_rate_limit' || code == 'over_request_rate_limit' || status == '429') {
      return ApiError(ApiErrorCode.otpRateLimited, retryAfter: _secondsIn(e.message));
    }
    if (code == 'sms_send_failed') return const ApiError(ApiErrorCode.otpSmsFailed);
    if (duringLogin && (status == '400' || status == '403' || status == '422')) {
      return const ApiError(ApiErrorCode.otpInvalid);
    }
    if (status == '401') return const ApiError(ApiErrorCode.unauthorized);
    return const ApiError(ApiErrorCode.server);
  }
  if (e is SocketException || e is TimeoutException || e is HttpException || e is sb.AuthRetryableFetchException) {
    return const ApiError(ApiErrorCode.network);
  }
  // http's ClientException and friends: any other transport failure.
  final type = e.runtimeType.toString();
  if (type.contains('ClientException') || type.contains('Socket') || type.contains('Handshake')) {
    return const ApiError(ApiErrorCode.network);
  }
  return const ApiError(ApiErrorCode.unknown);
}

/// "For security purposes, you can only request this after 59 seconds."
Duration? _secondsIn(String message) {
  final m = RegExp(r'(\d+)\s*second').firstMatch(message);
  if (m == null) return null;
  return Duration(seconds: int.parse(m.group(1)!));
}

/// Real implementation of both interfaces on top of supabase_flutter.
class SupabaseBackend implements AuthRepository, IdentityApi {
  SupabaseBackend(this._client);

  final sb.SupabaseClient _client;

  sb.GoTrueClient get _auth => _client.auth;

  @override
  bool get hasSession => _auth.currentSession != null;

  @override
  Stream<void> get sessionEnded => _auth.onAuthStateChange
      .where((s) => s.event == sb.AuthChangeEvent.signedOut && s.session == null)
      // Our own signOut() also emits signedOut; the controller ignores it when
      // it is already signed out locally.
      .map((_) {});

  @override
  String? get ownPhone {
    final phone = _client.auth.currentUser?.phone;
    if (phone == null || phone.isEmpty) return null;
    return phone.startsWith('+') ? phone : '+$phone';
  }

  @override
  Future<void> requestCode(String phoneE164) async {
    try {
      await _auth.signInWithOtp(phone: phoneE164);
    } catch (e) {
      throw mapSupabaseError(e, duringLogin: false);
    }
  }

  @override
  Future<void> verifyCode(String phoneE164, String code) async {
    try {
      await _auth.verifyOTP(phone: phoneE164, token: code, type: sb.OtpType.sms);
    } catch (e) {
      throw mapSupabaseError(e, duringLogin: true);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut(scope: sb.SignOutScope.local);
    } catch (_) {
      // The local session is already removed before the server is told.
    }
  }

  Future<Map<String, dynamic>> _rpc(String name, [Map<String, dynamic>? params]) async {
    try {
      final r = await _client.rpc(name, params: params);
      return (r as Map).cast<String, dynamic>();
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }

  WriteResult _result(Map<String, dynamic> r) {
    if (r['ok'] == true) return WriteResult.ok;
    return switch (r['code']) {
      'AGE_NOT_ELIGIBLE' => WriteResult.ageNotEligible,
      'TEXT_REJECTED' => WriteResult.textRejected,
      _ => throw const ApiError(ApiErrorCode.unknown),
    };
  }

  @override
  Future<Me> getMe() async => Me.fromJson(await _rpc('get_me'));

  @override
  Future<PublicConfig> getPublicConfig() async => PublicConfig.fromJson(await _rpc('get_public_config'));

  @override
  Future<void> acceptTerms({required String termsVersion, required String privacyVersion}) async {
    await _rpc('accept_terms', {
      'p_terms_version': termsVersion,
      'p_privacy_version': privacyVersion,
      'p_age_confirmed': true,
      'p_locale': 'en',
    });
  }

  @override
  Future<WriteResult> completeOnboarding(OnboardingInput i) async {
    final dob = i.dateOfBirth;
    final params = <String, dynamic>{
      'p_mode': i.mode.wire,
      'p_display_name': i.displayName,
      'p_dob': '${dob.year.toString().padLeft(4, '0')}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
      'p_area_id': i.areaId,
      'p_lat': i.point?.lat,
      'p_lng': i.point?.lng,
      if (i.mode == AppMode.seeker) ...{
        // Always sent from the app (API/UX note): skills and radius have server defaults, the app is explicit.
        'p_skills': i.skills ?? const <String>[],
        'p_radius_km': i.radiusKm ?? 10,
      } else ...{
        'p_business_name': i.businessName,
        'p_business_type': i.businessType?.wire,
        'p_address_text': i.addressText,
      },
    };
    return _result(await _rpc('complete_onboarding', params));
  }

  @override
  Future<void> setActiveMode(AppMode mode) async {
    await _rpc('set_active_mode', {'p_mode': mode.wire});
  }

  @override
  Future<WriteResult> setupSpace(SpaceSetupInput i) async {
    final details = <String, dynamic>{
      if (i.mode == AppMode.seeker) ...{
        'skills': i.skills,
        'radius_km': i.radiusKm,
        'area_id': ?i.areaId,
        if (i.point != null) ...{'lat': i.point!.lat, 'lng': i.point!.lng},
      } else ...{
        'business_name': i.businessName,
        'business_type': i.businessType?.wire,
        'address_text': ?i.addressText,
        'lat': i.point?.lat,
        'lng': i.point?.lng,
        'area_id': ?i.areaId,
      },
    };
    return _result(await _rpc('setup_space', {'p_mode': i.mode.wire, 'p_details': details}));
  }

  @override
  Future<HiringDetails> getMyHiringDetails() async =>
      HiringDetails.fromJson(await _rpc('get_my_hiring_details')) ?? (throw const ApiError(ApiErrorCode.unknown));

  @override
  Future<HiringSaveResult> updateHiringDetails(HiringUpdate u) async {
    final r = await _rpc('upsert_employer_profile', {
      'p_business_name': u.businessName,
      'p_business_type': u.type.wire,
      'p_address_text': u.addressText,
      'p_lat': u.point.lat,
      'p_lng': u.point.lng,
      'p_area_id': u.areaId,
    });
    if (r['ok'] != true) {
      if (r['code'] == 'TEXT_REJECTED') return const HiringSaveResult(textRejected: true);
      throw const ApiError(ApiErrorCode.unknown);
    }
    return HiringSaveResult(state: ApprovalState.parse(r['approval_state']), staged: r['staged'] == true);
  }

  @override
  Future<void> requestEmployerReview() async {
    await _rpc('request_employer_review');
  }

  @override
  Future<void> withdrawEmployerChange() async {
    await _rpc('withdraw_employer_change');
  }

  @override
  Future<List<Area>> getAreas() async {
    try {
      final rows = await _client.from('areas').select('id,name,centroid').order('name', ascending: true);
      return [
        for (final r in rows)
          if (_pointFromEwkb(r['centroid'] as String?) case final p?)
            Area(id: (r['id'] as num).toInt(), name: r['name'] as String, centre: p),
      ];
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<List<String>> getCategorySlugs() async {
    try {
      final rows = await _client.from('categories').select('slug').order('sort_order', ascending: true);
      return [for (final r in rows) r['slug'] as String];
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }
}

/// PostgREST returns a geography point as EWKB hex:
/// byte order (1), type (4, with the SRID flag), SRID (4), x = longitude (8), y = latitude (8).
GeoPoint? _pointFromEwkb(String? hex) {
  if (hex == null || hex.length < 50) return null;
  try {
    final bytes = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    final data = ByteData.sublistView(bytes);
    final endian = bytes[0] == 1 ? Endian.little : Endian.big;
    final type = data.getUint32(1, endian);
    final hasSrid = (type & 0x20000000) != 0;
    final offset = hasSrid ? 9 : 5;
    return GeoPoint(data.getFloat64(offset + 8, endian), data.getFloat64(offset, endian));
  } catch (_) {
    return null;
  }
}

/// Exposed for tests.
GeoPoint? pointFromEwkbForTest(String? hex) => _pointFromEwkb(hex);
