// Deletes the caller's account. All I/O comes in through `deps` so the rules
// can be tested without a database, storage or the auth service.
//
// Order matters, and every step can be repeated:
//   1. list the families that will be erased (the caller is their only member);
//      this also revokes their open invites so nobody can join meanwhile
//   2. remove those families' receipt files
//   3. erase the account's data in one database transaction
//   4. delete the auth user
// A failure throws and stops there. Files go before rows because rows are the
// only record of which files exist: after a failed step 2 the next call finds
// the same families again and finishes. After a failed step 4 the next call
// finds nothing left to erase and only deletes the user.
import { type Reply, reply } from '../_shared/http.ts';

export interface StorageEntry {
  name: string;
  /** True for a sub-folder, false for a file. */
  isFolder: boolean;
}

export interface DeleteDeps {
  /** User id behind the bearer token, or null when it is not valid. */
  userId(authorization: string | null): Promise<string | null>;
  /** Families that will be erased with this user. Also revokes their open invites. */
  prepare(userId: string): Promise<string[]>;
  /** One page of what the receipts bucket holds directly under `prefix`. Empty when there is nothing. */
  listReceipts(prefix: string): Promise<StorageEntry[]>;
  /** Removes files by full path. A file that is already gone is not an error. */
  removeReceipts(paths: string[]): Promise<void>;
  /**
   * Removes the user's memberships and erases every family left without a
   * member. `clearedFamilies` are the families whose files were just removed;
   * the database refuses to erase any other family.
   */
  erase(userId: string, clearedFamilies: string[]): Promise<{ erased: string[]; kept: string[] }>;
  /** Deletes the sign-in. A user who is already gone is not an error. */
  deleteUser(userId: string): Promise<void>;
}

/** Removes everything under `prefix`, one listing page at a time. */
async function emptyFolder(deps: DeleteDeps, prefix: string): Promise<void> {
  let previousPage = '';
  for (;;) {
    const entries = await deps.listReceipts(prefix);
    if (entries.length === 0) return;

    // Each round must make progress. The same page twice means the removal is
    // not taking effect, and going on would erase the rows and strand the files.
    const page = entries.map((e) => e.name).join('\n');
    if (page === previousPage) throw new Error(`receipt files under ${prefix} are not going away`);
    previousPage = page;

    for (const folder of entries.filter((e) => e.isFolder)) {
      await emptyFolder(deps, `${prefix}/${folder.name}`);
    }
    const files = entries.filter((e) => !e.isFolder).map((e) => `${prefix}/${e.name}`);
    if (files.length > 0) await deps.removeReceipts(files);
  }
}

export async function deleteAccount(
  deps: DeleteDeps,
  authorization: string | null,
  body: unknown,
): Promise<Reply> {
  const user = await deps.userId(authorization);
  if (!user) return reply(401, { error: 'unauthorized' });

  const confirm = typeof body === 'object' && body !== null ? (body as { confirm?: unknown }).confirm : undefined;
  if (confirm !== 'DELETE') return reply(400, { error: 'confirmation_required' });

  const families = await deps.prepare(user);
  for (const family of families) await emptyFolder(deps, family);

  const { erased } = await deps.erase(user, families);
  await deps.deleteUser(user);

  // True when this call erased a family. A call that only finishes an earlier,
  // interrupted one reports false: the family was erased by the first call.
  return reply(200, { deleted: true, family_erased: erased.length > 0 });
}
