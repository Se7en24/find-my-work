// The ONLY file that touches supabase-js (SA-25). It exposes Auth/MFA methods, get_my_admin_role and RPCs named admin_*.
// No table reads or writes, no storage, no realtime, no functions. A unit test scans this file for that.
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { config } from './config';
import { ApiError, mapError, mapAuthError, type AuthFailure, type RawError } from './lib/errors';
import { decodeClaims, type Claims } from './lib/jwt';

// ---------- storage: sessionStorage only (dies with the tab), memory fallback ----------
const mem = new Map<string, string>();
const sessionStore = {
  getItem(k: string): string | null {
    try { return window.sessionStorage.getItem(k); } catch { return mem.get(k) ?? null; }
  },
  setItem(k: string, v: string): void {
    try { window.sessionStorage.setItem(k, v); } catch { mem.set(k, v); }
  },
  removeItem(k: string): void {
    try { window.sessionStorage.removeItem(k); } catch { /* ignore */ }
    mem.delete(k);
  },
};

let client: SupabaseClient | null = null;
function sb(): SupabaseClient {
  if (!client) {
    client = createClient(config.supabaseUrl, config.publishableKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false, storage: sessionStore, storageKey: 'fmw-admin-session' },
      global: { fetch: (input, init) => fetch(input, { ...init, credentials: 'omit' }) },
    });
  }
  return client;
}

// ---------- types of the existing admin functions (docs/SLICE0_LOG.md, Slice 2 backend) ----------
export type AdminRole = 'admin' | 'moderator';

/** D30: 'recheck' is an approved employer whose changed details wait for a check. */
export type ApprovalState = 'waiting' | 'approved' | 'rejected' | 'recheck' | 'recheck_rejected';
export type QueueFilter = 'new' | 'changed' | 'no_answer' | 'rejected';
export interface EmployerItem {
  employer_id: string; business_name: string | null; new_business_name: string | null; display_label: string | null; business_type: string | null;
  area_id: number | string | null; area_name: string | null; contact_name: string | null; phone_masked: string | null; signed_up_at: string;
  assisted_onboarding: boolean; held_jobs: number; kind: 'new' | 'change'; approval_state: ApprovalState; reason_code: string | null;
  submitted_at: string; due_at: string | null; late: boolean; details_version: number; call_attempts: number; last_call_attempt_at: string | null;
  hiring_paused: boolean;
}
export interface EmployerDetails {
  business_name: string | null; business_type: string | null; area_id: number | null; area_name: string | null;
  lat: number | null; lng: number | null; address_text: string | null;
}
export interface EmployerReview {
  employer_id: string; approval_state: ApprovalState; details_version: number; reason_code: string | null; submitted_at: string; due_at: string | null;
  verification_level: string; hiring_paused: boolean; pause_reason: string | null; contact_name: string | null; signed_up_at: string; phone_masked: string | null;
  current: EmployerDetails; pending: EmployerDetails | null; changed_fields: string[]; pin_moved_m: number | null; live_jobs: number; confirmed_workers: number;
  call_attempts: number; last_call_attempt_at: string | null; history: Array<{ decision: string; reason_code: string | null; at: string }>;
}
export type RevealPurpose = 'verify' | 'recheck' | 'follow_up';
export interface PauseResult { ok: boolean; hiring_paused: boolean; changed: boolean; live_jobs: number; confirmed_workers: number }
export interface HeldJobItem {
  job_id: string; title: string; description: string; requirements: string | null; category_slug: string; category_label: string | null;
  pay_type: string; amount_inr: number; pay_flag: 'low' | 'high' | null; start_at: string; end_at: string; needed_count: number; backup_count: number;
  location_exposure: string | null; created_at: string; screening_score: number | null; screening_matches: unknown; employer_id: string;
  employer_label: string | null; business_name: string | null; business_type: string | null; phone_masked: string | null;
  verification_level: string | null; first_job_cleared: boolean; employer_approval_state: ApprovalState;
}
export interface CategoryItem { slug: string; label_en: string; sort_order: number; is_active: boolean; jobs_count: number; seekers_count: number }
export interface AuditItem {
  id: number; created_at: string; actor_id: string | null; actor_kind: string; action: string; target_type: string | null; target_id: string | null;
  details: Record<string, unknown> | null;
}
export interface ChangeResult { ok: boolean; changed?: boolean; code?: string }

// Not built on the server yet: typed so the screens are ready, the call returns "not available" (never invented data).
export type NotAvailable = { available: false };
export interface DashboardCounts {
  as_of: string; employers_waiting: number; employers_late: number; held_jobs: number; held_starting_24h: number; pay_flagged: number;
  /** Unreviewed unsafe and emergency cancel reasons. null for a moderator, who may not read that queue. */
  cancel_reasons_to_review: number | null;
  /** Emergency cancellation reviews waiting for a decision. null for a moderator. */
  compensation_reviews_to_decide: number | null;
  today: {
    new_employers: number; jobs_posted: number; jobs_approved: number; jobs_removed: number;
    new_seekers: number; applications: number; verified: number; admin_actions: number;
  };
}
export interface CancelReasonItem {
  id: number; cancelled_at: string; reason_code: string; flagged: boolean; hours_before_start: number;
  job_title: string | null; employer_name: string | null; worker_name: string | null; reviewed_at: string | null;
}
export interface CancelReasonPage { items: CancelReasonItem[]; nextCursor: string | null; unreviewedFlagged: number }
export interface CompensationIssueItem {
  /** For a review: the incident id (what admin_resolve_cancel_review takes). For an automatically closed row: the record id. */
  id: string; kind: 'review' | 'auto_settled'; created_at: string; source: 'job_cancel' | 'unaccept' | 'auto_settled';
  job_title: string | null; employer_name: string | null; worker_name: string | null; tier: number; hours_before: number | null;
  workers: number; per_worker_inr: number; total_inr: number; reason_code: string | null;
}
export interface CompensationIssuePage { items: CompensationIssueItem[]; nextCursor: string | null; reviewsWaiting: number }
export type ReviewOutcome = 'upheld' | 'waived';
export interface ResolveReviewResult { ok: boolean; changed?: boolean; records?: number }
export interface MetricRow {
  id: string; name: string; unit: 'ratio' | 'hours' | 'count' | 'per_job'; value: number | null; numerator: number | null; denominator: number | null;
  sample_size: number; min_sample: number; decision_grade: boolean; available: boolean; attendance_dependent: boolean; informational: boolean;
  gated_by: string | null; detail: { zero_application_share?: number | null; jobs_without_applicant?: number; weeks?: { week_start: string; seeker: number; employer: number; total: number }[] };
}
export type MetricPeriod = 'all' | '28d' | '7d';
export interface UnpaidItem { id: string; employer_ref: string; employer_name: string | null; job_title: string | null; worker_name: string | null; amount_inr: number; status: 'owed' | 'employer_marked_paid'; created_at: string; days_waiting: number }
export interface UnpaidList { items: UnpaidItem[]; total_records: number; total_inr: number; employers: number }
export interface RevealWarning { employer_id: string; employer_ref: string; employer_name: string | null; opened: number; judged: number; attended: number; unmarked: number }
export interface RevealWarnings { items: RevealWarning[]; window_days: number; min_numbers: number }

// ---------- generic RPC ----------
async function call<T>(name: string, args?: Record<string, unknown>): Promise<T> {
  let res;
  try {
    res = await sb().rpc(name, args ?? {});
  } catch (e) {
    const m = mapError({ message: e instanceof Error ? e.message : '', name: e instanceof Error ? e.name : '', status: 0 });
    throw new ApiError(m.code, m.detail);
  }
  if (res.error) {
    const raw: RawError = { message: res.error.message, code: res.error.code, status: res.status, hint: res.error.hint };
    const m = mapError(raw);
    throw new ApiError(m.code, m.detail);
  }
  return res.data as T;
}

// ---------- Auth ----------
export type SignInResult = { ok: true } | { ok: false; failure: AuthFailure };
export async function signIn(email: string, password: string): Promise<SignInResult> {
  try {
    const { error } = await sb().auth.signInWithPassword({ email, password });
    if (error) return { ok: false, failure: mapAuthError({ message: error.message, code: error.code, status: error.status, name: error.name }) };
    return { ok: true };
  } catch {
    return { ok: false, failure: 'network' };
  }
}

export type Assurance = { state: 'signed_out' } | { state: 'no_factor' } | { state: 'needs_code'; factorId: string } | { state: 'aal2' };
export async function assurance(): Promise<Assurance> {
  const { data: s } = await sb().auth.getSession();
  if (!s.session) return { state: 'signed_out' };
  const { data, error } = await sb().auth.mfa.getAuthenticatorAssuranceLevel();
  if (error || !data) return { state: 'signed_out' };
  if (data.currentLevel === 'aal2') return { state: 'aal2' };
  const f = await sb().auth.mfa.listFactors();
  const verified = f.data?.totp?.[0];
  if (data.nextLevel === 'aal2' && verified) return { state: 'needs_code', factorId: verified.id };
  return { state: 'no_factor' };
}

export async function verifiedFactorId(): Promise<string | null> {
  const f = await sb().auth.mfa.listFactors();
  return f.data?.totp?.[0]?.id ?? null;
}

export type CodeResult = { ok: true } | { ok: false; failure: AuthFailure };
export async function verifyCode(factorId: string, code: string): Promise<CodeResult> {
  try {
    const ch = await sb().auth.mfa.challenge({ factorId });
    if (ch.error || !ch.data) return { ok: false, failure: mapAuthError({ message: ch.error?.message, code: ch.error?.code, status: ch.error?.status }) };
    const v = await sb().auth.mfa.verify({ factorId, challengeId: ch.data.id, code });
    if (v.error) return { ok: false, failure: mapAuthError({ message: v.error.message, code: v.error.code, status: v.error.status }) };
    return { ok: true };
  } catch {
    return { ok: false, failure: 'network' };
  }
}

export interface Enrolment { factorId: string; qrSvgDataUri: string; secret: string }
export async function startEnrolment(): Promise<Enrolment | null> {
  try {
    // an earlier unconfirmed attempt is replaced (UX 4.2)
    const f = await sb().auth.mfa.listFactors();
    for (const x of f.data?.all ?? []) if (x.factor_type === 'totp' && x.status !== 'verified') await sb().auth.mfa.unenroll({ factorId: x.id });
    const { data, error } = await sb().auth.mfa.enroll({ factorType: 'totp', issuer: 'Find My Work Admin', friendlyName: 'admin-' + Date.now() });
    if (error || !data) return null;
    return { factorId: data.id, qrSvgDataUri: data.totp.qr_code, secret: data.totp.secret };
  } catch {
    return null;
  }
}

export async function getClaims(): Promise<Claims | null> {
  const { data } = await sb().auth.getSession();
  return data.session ? { ...decodeClaims(data.session.access_token), email: data.session.user.email ?? undefined } : null;
}

export async function signOut(): Promise<void> {
  try { await sb().auth.signOut({ scope: 'local' }); } catch { /* ignore */ }
  try { window.sessionStorage.clear(); } catch { /* ignore */ }
  mem.clear();
}

// ---------- admin functions that exist ----------
export async function getMyAdminRole(): Promise<AdminRole | null> {
  const rows = await call<Array<{ role: AdminRole }> | null>('get_my_admin_role');
  return rows && rows[0] ? rows[0].role : null;
}

/** Longest waiting first. No filter means new and changed together. The cursor is opaque. */
export async function listApprovalQueue(limit: number, cursor: string | null, filter: QueueFilter | null): Promise<{ items: EmployerItem[]; nextCursor: string | null }> {
  const r = await call<{ items: EmployerItem[]; next_cursor: string | null }>('admin_list_employers_to_verify', { p_limit: limit, p_cursor: cursor, p_filter: filter });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null };
}
export async function listEmployers(limit = 100): Promise<EmployerItem[]> {
  return (await listApprovalQueue(limit, null, null)).items;
}
export async function listHeldJobs(limit = 100): Promise<HeldJobItem[]> {
  const r = await call<{ items: HeldJobItem[] }>('admin_list_held_jobs', { p_limit: limit });
  return r.items ?? [];
}
export async function listCategories(): Promise<CategoryItem[]> {
  const r = await call<{ items: CategoryItem[] }>('admin_list_categories');
  return r.items ?? [];
}
export async function listAudit(limit = 50, cursor: number | null = null): Promise<{ items: AuditItem[]; nextCursor: number | null }> {
  const r = await call<{ items: AuditItem[]; next_cursor: number | null }>('admin_list_audit', { p_limit: limit, p_cursor: cursor });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null };
}

export async function verifyEmployer(id: string, note: string | null, assisted: boolean): Promise<ChangeResult> {
  return call<ChangeResult>('admin_verify_employer', { p_employer_id: id, p_verified: true, p_note: note, p_assisted: assisted });
}
/** Address and exact pin. Fresh code, and EVERY call is recorded in the audit log: never call this on a timer. */
export async function getEmployerReview(id: string): Promise<EmployerReview> {
  return call<EmployerReview>('admin_get_employer_review', { p_employer_id: id });
}
export async function approveEmployer(id: string, version: number, note: string | null): Promise<ChangeResult> {
  return call<ChangeResult>('admin_approve_employer', { p_employer_id: id, p_details_version: version, p_note: note });
}
export async function rejectEmployer(id: string, reason: string, note: string | null, version: number): Promise<{ ok: boolean; approval_state: ApprovalState }> {
  return call<{ ok: boolean; approval_state: ApprovalState }>('admin_reject_employer', { p_employer_id: id, p_reason_code: reason, p_note: note, p_details_version: version });
}
export async function logCallAttempt(id: string): Promise<{ ok: boolean; call_attempts: number }> {
  return call<{ ok: boolean; call_attempts: number }>('admin_log_call_attempt', { p_employer_id: id });
}
export async function setHiringPause(id: string, paused: boolean, reason: string | null, note: string | null): Promise<PauseResult> {
  return call<PauseResult>('admin_set_hiring_pause', { p_employer_id: id, p_paused: paused, p_reason_code: reason, p_note: note });
}
export async function revealPhone(id: string, purpose: RevealPurpose, reason: string | null = null): Promise<string> {
  const r = await call<{ ok: boolean; phone?: string }>('admin_reveal_phone', { p_employer_id: id, p_purpose: purpose, p_reason_code: reason });
  if (!r.ok || !r.phone) throw new ApiError('UNKNOWN', 'REVEAL');
  return r.phone;
}
export async function approveJob(id: string): Promise<ChangeResult> {
  return call<ChangeResult>('admin_approve_job', { p_job_id: id });
}
export async function removeJob(id: string, reason: string): Promise<ChangeResult> {
  return call<ChangeResult>('admin_remove_job', { p_job_id: id, p_reason_code: reason });
}
export async function upsertCategory(slug: string, label: string, sortOrder: number | null, active: boolean | null): Promise<{ ok: boolean; created?: boolean }> {
  return call('admin_upsert_category', { p_slug: slug, p_label_en: label, p_sort_order: sortOrder, p_is_active: active });
}

export async function getDashboardCounts(): Promise<DashboardCounts> {
  return call<DashboardCounts>('admin_dashboard_counts');
}
/** Admin role only. The cursor is opaque: it is passed back exactly as the server gave it. */
export async function listCancelReasons(limit: number, cursor: string | null, includeReviewed: boolean): Promise<CancelReasonPage> {
  const r = await call<{ items: CancelReasonItem[]; next_cursor: string | null; unreviewed_flagged: number }>(
    'admin_list_cancel_reasons', { p_limit: limit, p_cursor: cursor, p_include_reviewed: includeReviewed });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null, unreviewedFlagged: r.unreviewed_flagged ?? 0 };
}
export async function markCancelReasonReviewed(id: number): Promise<ChangeResult> {
  return call<ChangeResult>('admin_mark_cancel_reason_reviewed', { p_id: id });
}

/** The WORKER's number behind one emergency or unsafe cancel reason. Admin role, fresh code, audited, 30 a day. */
export async function revealSafetyPhone(cancelReasonId: number): Promise<string> {
  const r = await call<{ ok: boolean; phone?: string }>('admin_reveal_safety_phone', { p_cancel_reason_id: cancelReasonId });
  if (!r.ok || !r.phone) throw new ApiError('UNKNOWN', 'REVEAL');
  return r.phone;
}

/** Admin role only. Reviews waiting come first, then records the server closed by itself. No phone numbers. The cursor is opaque. */
export async function listCompensationIssues(limit: number, cursor: string | null): Promise<CompensationIssuePage> {
  const r = await call<{ items: CompensationIssueItem[]; next_cursor: string | null; reviews_waiting: number }>(
    'admin_list_compensation_issues', { p_limit: limit, p_cursor: cursor });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null, reviewsWaiting: r.reviews_waiting ?? 0 };
}
/** 'upheld': the money is owed. 'waived': nothing is owed. Admin role, fresh code, audited. */
export async function resolveCancelReview(incidentId: string, outcome: ReviewOutcome): Promise<ResolveReviewResult> {
  return call<ResolveReviewResult>('admin_resolve_cancel_review', { p_incident_id: incidentId, p_outcome: outcome });
}

export interface DisputeItem {
  application_id: string; job_id: string; job_title: string | null; employer_id: string; employer_name: string | null; worker_name: string | null;
  marked_at: string | null; disputed_at: string; dispute_age_hours: number; reason_code: string | null; status: 'open' | 'resolved'; outcome: string | null;
  resolved_at: string | null; employer_marked_90d: number; employer_no_shows_90d: number;
}
export interface DisputePage { items: DisputeItem[]; nextCursor: string | null; openCount: number }
export type DisputeOutcome = 'upheld' | 'rejected';
export interface AnomalyItem { employer_id: string; employer_name: string | null; marked: number; no_shows: number; no_show_share: number; unmarked_jobs: number; window_days: number }

/** Moderator or admin. Open: oldest first. Resolved: newest first. No phone numbers. The cursor is opaque. */
export async function listDisputes(limit: number, cursor: string | null, status: 'open' | 'resolved'): Promise<DisputePage> {
  const r = await call<{ items: DisputeItem[]; next_cursor: string | null; open_count: number }>('admin_list_disputes', { p_limit: limit, p_cursor: cursor, p_status: status });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null, openCount: r.open_count ?? 0 };
}
/** Admin role only, fresh code, audited. */
export async function resolveDispute(applicationId: string, outcome: DisputeOutcome, note: string | null): Promise<{ ok: boolean; changed?: boolean }> {
  return call('admin_resolve_dispute', { p_application_id: applicationId, p_outcome: outcome, p_note: note });
}
export async function listMarkingAnomalies(): Promise<AnomalyItem[]> {
  const r = await call<{ items: AnomalyItem[] }>('admin_list_marking_anomalies');
  return r.items ?? [];
}

export type ReportFilter = 'underage' | 'ping' | 'held';
export type ReportOutcome = 'actioned' | 'dismissed';
export interface ReportItem {
  report_id: string; target_type: 'job' | 'user'; target_id: string; target_label: string | null; employer_name: string | null; job_status: string | null;
  reason: string; underage: boolean; counted: boolean; open_reports_on_target: number; counted_reporters: number; reporter_ref: string; details: string | null;
  created_at: string; age_hours: number; status: string; outcome: string | null; resolved_at: string | null; resolution_code: string | null;
  job_held_by_reports: boolean; founder_ping: boolean;
  /** D34: for a job report only. */
  employer_id: string | null; hiring_paused: boolean | null; job_removed: boolean; job_removable: boolean; job_actioned: boolean;
}
export interface ReportPage { items: ReportItem[]; nextCursor: string | null; openCount: number; underageOpen: number; pingCount: number }
export type UserAction = 'ban' | 'restore' | 'suspend' | 'unsuspend';
export interface UserActionResult { ok: boolean; changed: boolean; suspended_until: string | null; cancelled_jobs: number; released_applications: number }

/** Moderator or admin. Open: Under 18 first, then oldest. The reporter is a masked reference only. No phone numbers. The cursor is opaque. */
export async function listReports(limit: number, cursor: string | null, status: 'open' | 'resolved', filter: ReportFilter | null): Promise<ReportPage> {
  const r = await call<{ items: ReportItem[]; next_cursor: string | null; open_count: number; underage_open: number; ping_count: number }>(
    'admin_list_reports', { p_limit: limit, p_cursor: cursor, p_status: status, p_filter: filter });
  return { items: r.items ?? [], nextCursor: r.next_cursor ?? null, openCount: r.open_count ?? 0, underageOpen: r.underage_open ?? 0, pingCount: r.ping_count ?? 0 };
}
/** Moderator or admin, fresh code, audited. Dismissing can release a hold the reports put on a job. */
export async function resolveReport(id: string, outcome: ReportOutcome, noteCode: string | null): Promise<{ ok: boolean; changed?: boolean; hold_released?: boolean; job_kept_hidden?: boolean }> {
  return call('admin_resolve_report', { p_report_id: id, p_outcome: outcome, p_note_code: noteCode });
}
/** Admin role only, fresh code, audited. Never on an admin or on yourself. */
export async function userAction(userId: string, action: UserAction, reason: string | null, days: number | null): Promise<UserActionResult> {
  return call<UserActionResult>('admin_user_action', { p_user_id: userId, p_action: action, p_reason_code: reason, p_days: days });
}

export interface DeletionItem { user_id: string; ref: string; kind: 'user' | 'minor'; status: string; requested_at: string | null; purge_at: string | null; held_reason: 'compensation' | 'reports' | null; failed: boolean }
export interface DeletionPage { items: DeletionItem[]; failedCount: number; heldCount: number }
/** Moderator or admin. No name and no phone: a masked reference only. */
export async function listDeletions(limit = 100): Promise<DeletionPage> {
  const r = await call<{ items: DeletionItem[]; failed_count: number; held_count: number }>('admin_list_deletions', { p_limit: limit });
  return { items: r.items ?? [], failedCount: r.failed_count ?? 0, heldCount: r.held_count ?? 0 };
}
export interface DeletionRequestResult { ok: boolean; changed: boolean; ref: string; status: string; purge_at: string | null; cancelled_jobs?: number; ended_applications?: number }
/** Admin role only, fresh code, audited without the number. For a request made outside the app, after the owner of the number was confirmed. */
export async function requestDeletion(phone: string): Promise<DeletionRequestResult> {
  return call<DeletionRequestResult>('admin_request_deletion', { p_phone: phone, p_confirmed: true });
}
/** Admin role only, fresh code. Starts the 7 day erasure; a ban with reason under_18 does not. */
export async function flagMinor(userId: string, note: string | null): Promise<{ ok: boolean; changed: boolean; purge_at: string | null; cancelled_jobs: number; released_applications: number }> {
  return call('admin_flag_minor', { p_user_id: userId, p_note: note });
}

// ---------- slice 8: totals and founder lists, admin role only, read only, no phone numbers ----------
export async function getMetrics(period: MetricPeriod): Promise<{ items: MetricRow[]; as_of: string }> {
  return call<{ items: MetricRow[]; as_of: string }>('admin_metrics', { p_period: period });
}
export async function listUnpaid(limit = 200): Promise<UnpaidList> {
  return call<UnpaidList>('admin_list_unpaid', { p_limit: limit });
}
export async function listRevealWarnings(): Promise<RevealWarnings> {
  return call<RevealWarnings>('admin_list_reveal_warnings');
}

// ---------- not wired on this site yet (HANDOFF.md); never invented ----------
export async function reorderCategories(_slugs: string[]): Promise<NotAvailable> { return { available: false }; }
