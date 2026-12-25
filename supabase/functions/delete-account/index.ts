// Deletes the signed-in user's account (Google Play requires this in the app).
// If they are the last parent in a family, that family and its receipt photos
// are erased too; a family another parent still belongs to is left untouched.
// POST with a user token and the body {"confirm":"DELETE"}.
// No secrets of its own: SUPABASE_URL, SUPABASE_ANON_KEY and
// SUPABASE_SERVICE_ROLE_KEY come from the platform. Keep verify_jwt on.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { cors, json } from '../_shared/http.ts';
import { deleteAccount, type DeleteDeps } from './logic.ts';

const BUCKET = 'receipts';
// Files listed and removed per round.
const PAGE = 100;

const url = Deno.env.get('SUPABASE_URL')!;
const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);

const deps: DeleteDeps = {
  async userId(authorization) {
    if (!authorization) return null;
    const client = createClient(url, Deno.env.get('SUPABASE_ANON_KEY')!, {
      global: { headers: { Authorization: authorization } },
    });
    const { data, error } = await client.auth.getUser();
    // A rejected token is "signed out"; an auth service that cannot be reached is a failure.
    if (error && (!error.status || error.status >= 500)) throw error;
    return data.user?.id ?? null;
  },
  async prepare(userId) {
    const { data, error } = await admin.rpc('prepare_account_deletion', { uid: userId });
    if (error) throw error;
    return (data ?? []) as string[];
  },
  async listReceipts(prefix) {
    const { data, error } = await admin.storage.from(BUCKET).list(prefix, {
      limit: PAGE,
      sortBy: { column: 'name', order: 'asc' },
    });
    if (error) throw error;
    // Storage reports a sub-folder as an entry without an id.
    return (data ?? []).map((o) => ({ name: o.name, isFolder: o.id === null }));
  },
  async removeReceipts(paths) {
    // Storage does not treat a path that is already gone as an error.
    const { error } = await admin.storage.from(BUCKET).remove(paths);
    if (error) throw error;
  },
  async erase(userId, clearedFamilies) {
    const { data, error } = await admin.rpc('erase_account_data', {
      uid: userId,
      cleared_families: clearedFamilies,
    });
    if (error) throw error;
    return { erased: (data?.erased ?? []) as string[], kept: (data?.kept ?? []) as string[] };
  },
  async deleteUser(userId) {
    const { error } = await admin.auth.admin.deleteUser(userId);
    // 404: a call running at the same moment already deleted this user.
    if (error && error.status !== 404) throw error;
  },
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return json(405, { error: 'method_not_allowed' });
  try {
    const body = await req.json().catch(() => null);
    const r = await deleteAccount(deps, req.headers.get('authorization'), body);
    return json(r.status, r.body);
  } catch (e) {
    // The reason goes to the function log only, never to the caller.
    console.error('delete-account failed:', e instanceof Error ? e.message : e);
    return json(500, { error: 'server_error' });
  }
});
