/** The one place the product name lives. It is a working name: change it here only. */
export const PRODUCT_NAME = 'Find My Work';

/**
 * Where people who cannot use the app ask for their account to be deleted (Google Play needs this page).
 * null until the founder sets up a team address. The release check (scripts/ci/check_site_ready.js) fails while it is null.
 */
export const DELETION_EMAIL: string | null = null;

/** true once the lawyer has approved the wording of the deletion page (the same review as the app's Privacy notice). */
export const DELETION_TEXT_FINAL = false;
