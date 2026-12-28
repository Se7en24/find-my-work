// Build-time configuration (Vite env). Only public values: the Supabase URL, the publishable key and a label. Never a secret key.
export const config = {
  supabaseUrl: (import.meta.env.VITE_SUPABASE_URL as string | undefined) ?? '',
  publishableKey: (import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string | undefined) ?? '',
  envLabel: (import.meta.env.VITE_ENV_LABEL as string | undefined) ?? 'LOCAL',
};

export function configProblem(): string | null {
  if (!config.supabaseUrl || !config.publishableKey) return 'VITE_SUPABASE_URL and VITE_SUPABASE_PUBLISHABLE_KEY are not set.';
  return null;
}
