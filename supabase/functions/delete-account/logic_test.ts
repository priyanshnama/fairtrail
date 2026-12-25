import { assertEquals, assertRejects } from 'jsr:@std/assert@1';
import { deleteAccount, type DeleteDeps, type StorageEntry } from './logic.ts';

const USER = 'user-1';
const OTHER = 'user-2';
const SOLO = 'fam-solo';
const SHARED = 'fam-shared';
const GOOD = 'Bearer good';
const CONFIRM = { confirm: 'DELETE' };

/**
 * A small stand-in for the database, the receipts bucket and the auth service.
 * It follows the same rules as the real ones: a family is erased only when its
 * last member leaves and its files were declared removed.
 */
function world(init: {
  members?: Record<string, string[]>;
  files?: string[];
  pageSize?: number;
  over?: Partial<DeleteDeps>;
} = {}) {
  const members = new Map(Object.entries(init.members ?? { [SOLO]: [USER] }));
  const files = new Set(init.files ?? []);
  const users = new Set([USER, OTHER]);
  const calls: string[] = [];
  const pageSize = init.pageSize ?? 100;

  const soleFamilies = (u: string) =>
    [...members].filter(([, m]) => m.length === 1 && m[0] === u).map(([f]) => f).sort();

  const deps: DeleteDeps = {
    userId: (a) => Promise.resolve(a === GOOD && users.has(USER) ? USER : null),
    prepare: (u) => {
      calls.push('prepare');
      return Promise.resolve(soleFamilies(u));
    },
    listReceipts: (prefix) => {
      calls.push(`list ${prefix}`);
      const found = new Map<string, StorageEntry>();
      for (const path of [...files].sort()) {
        if (!path.startsWith(prefix + '/')) continue;
        const [name, ...deeper] = path.slice(prefix.length + 1).split('/');
        found.set(name, { name, isFolder: deeper.length > 0 });
      }
      return Promise.resolve([...found.values()].slice(0, pageSize));
    },
    removeReceipts: (paths) => {
      calls.push(`remove ${paths.length}`);
      for (const p of paths) files.delete(p);
      return Promise.resolve();
    },
    erase: (u, cleared) => {
      calls.push('erase');
      const mine = [...members].filter(([, m]) => m.includes(u)).map(([f]) => f).sort();
      const erased: string[] = [];
      const kept: string[] = [];
      for (const f of mine) {
        if (members.get(f)!.length > 1) kept.push(f);
        else if (cleared.includes(f)) erased.push(f);
        else return Promise.reject(new Error('family_not_prepared'));
      }
      for (const f of kept) members.set(f, members.get(f)!.filter((m) => m !== u));
      for (const f of erased) members.delete(f);
      return Promise.resolve({ erased, kept });
    },
    deleteUser: (u) => {
      calls.push('deleteUser');
      users.delete(u);
      return Promise.resolve();
    },
    ...init.over,
  };
  return { deps, calls, members, files, users };
}

const receipts = (family: string, n: number) =>
  Array.from({ length: n }, (_, i) => `${family}/${String(i).padStart(3, '0')}.jpg`);

Deno.test('a missing or wrong confirmation is refused and nothing is touched', async () => {
  for (const body of [null, undefined, {}, { confirm: 'delete' }, { confirm: 'DELETE ' }, { confirm: true }, 'DELETE', ['DELETE']]) {
    const w = world({ files: receipts(SOLO, 2) });
    const r = await deleteAccount(w.deps, GOOD, body);
    assertEquals(r.status, 400);
    assertEquals(r.body, { error: 'confirmation_required' });
    assertEquals(w.calls, []);
    assertEquals(w.files.size, 2);
    assertEquals(w.users.has(USER), true);
  }
});

Deno.test('a signed-out caller is refused and nothing is touched', async () => {
  for (const auth of [null, 'Bearer bad']) {
    const w = world({ files: receipts(SOLO, 2) });
    const r = await deleteAccount(w.deps, auth, CONFIRM);
    assertEquals(r.status, 401);
    assertEquals(r.body, { error: 'unauthorized' });
    assertEquals(w.calls, []);
  }
});

Deno.test('the only parent: files are removed, then the data is erased, then the user is deleted', async () => {
  const w = world({ files: [...receipts(SOLO, 3), `${SHARED}/keep.jpg`] });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.status, 200);
  assertEquals(r.body, { deleted: true, family_erased: true });
  assertEquals(w.calls, ['prepare', `list ${SOLO}`, 'remove 3', `list ${SOLO}`, 'erase', 'deleteUser']);
  assertEquals([...w.files], [`${SHARED}/keep.jpg`]);
  assertEquals(w.members.has(SOLO), false);
  assertEquals(w.users.has(USER), false);
});

Deno.test('with another parent in the family: no file is removed and the family is kept', async () => {
  const w = world({ members: { [SHARED]: [USER, OTHER] }, files: receipts(SHARED, 2) });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.status, 200);
  assertEquals(r.body, { deleted: true, family_erased: false });
  assertEquals(w.calls, ['prepare', 'erase', 'deleteUser']);
  assertEquals(w.files.size, 2);
  assertEquals(w.members.get(SHARED), [OTHER]);
  assertEquals(w.users.has(USER), false);
});

Deno.test('a user with no family at all is simply deleted', async () => {
  const w = world({ members: {} });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.body, { deleted: true, family_erased: false });
  assertEquals(w.calls, ['prepare', 'erase', 'deleteUser']);
});

Deno.test('alone in one family and sharing another: only the first loses its files and rows', async () => {
  const w = world({
    members: { [SOLO]: [USER], [SHARED]: [USER, OTHER] },
    files: [...receipts(SOLO, 1), ...receipts(SHARED, 1)],
  });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.body, { deleted: true, family_erased: true });
  assertEquals([...w.files], receipts(SHARED, 1));
  assertEquals(w.members.has(SOLO), false);
  assertEquals(w.members.get(SHARED), [OTHER]);
});

Deno.test('more files than one listing page are all removed', async () => {
  const w = world({ files: receipts(SOLO, 7), pageSize: 3 });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.status, 200);
  assertEquals(w.files.size, 0);
  assertEquals(w.calls.filter((c) => c.startsWith('remove')), ['remove 3', 'remove 3', 'remove 1']);
});

Deno.test('files in sub-folders are removed too', async () => {
  const w = world({ files: [`${SOLO}/a.jpg`, `${SOLO}/old/b.jpg`, `${SOLO}/old/deep/c.jpg`] });
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.status, 200);
  assertEquals(w.files.size, 0);
});

Deno.test('a file that is already gone when removed is not a failure', async () => {
  const w = world({ files: receipts(SOLO, 2) });
  const remove = w.deps.removeReceipts;
  // Somebody else removed one of the listed files first.
  w.deps.removeReceipts = (paths) => {
    w.files.delete(paths[0]);
    return remove(paths);
  };
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.body, { deleted: true, family_erased: true });
  assertEquals(w.files.size, 0);
});

Deno.test('a storage failure stops before the erase and before deleting the user', async () => {
  for (const failing of ['listReceipts', 'removeReceipts'] as const) {
    const w = world({ files: receipts(SOLO, 2), over: { [failing]: () => Promise.reject(new Error('storage down')) } });
    await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'storage down');
    assertEquals(w.calls.includes('erase'), false);
    assertEquals(w.calls.includes('deleteUser'), false);
    assertEquals(w.members.get(SOLO), [USER]);
    assertEquals(w.users.has(USER), true);
  }
});

Deno.test('files that will not go away stop the run instead of looping or erasing', async () => {
  const w = world({ files: receipts(SOLO, 2), over: { removeReceipts: () => Promise.resolve() } });
  await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'not going away');
  assertEquals(w.calls.includes('erase'), false);
  assertEquals(w.users.has(USER), true);
});

Deno.test('a failure while listing families or erasing leaves the user in place', async () => {
  for (const failing of ['prepare', 'erase'] as const) {
    const w = world({ over: { [failing]: () => Promise.reject(new Error('db down')) } });
    await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'db down');
    assertEquals(w.calls.includes('deleteUser'), false);
    assertEquals(w.users.has(USER), true);
  }
});

Deno.test('a second call after storage failed half way finishes the job', async () => {
  const w = world({ files: receipts(SOLO, 5), pageSize: 2 });
  const remove = w.deps.removeReceipts;
  let rounds = 0;
  w.deps.removeReceipts = (paths) => (++rounds === 2 ? Promise.reject(new Error('storage down')) : remove(paths));
  await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'storage down');
  assertEquals(w.files.size, 3);
  assertEquals(w.members.get(SOLO), [USER]);

  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.body, { deleted: true, family_erased: true });
  assertEquals(w.files.size, 0);
  assertEquals(w.members.has(SOLO), false);
  assertEquals(w.users.has(USER), false);
});

Deno.test('a second call after the erase succeeded but the user delete failed completes', async () => {
  const w = world({ files: receipts(SOLO, 2) });
  const deleteUser = w.deps.deleteUser;
  w.deps.deleteUser = () => Promise.reject(new Error('auth down'));
  await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'auth down');
  assertEquals(w.members.has(SOLO), false);
  assertEquals(w.files.size, 0);
  assertEquals(w.users.has(USER), true);

  w.deps.deleteUser = deleteUser;
  w.calls.length = 0;
  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.status, 200);
  // The family went in the first call; this one only removes the sign-in.
  assertEquals(r.body, { deleted: true, family_erased: false });
  assertEquals(w.calls, ['prepare', 'erase', 'deleteUser']);
  assertEquals(w.users.has(USER), false);

  // Once the user is gone their token no longer works.
  assertEquals((await deleteAccount(w.deps, GOOD, CONFIRM)).status, 401);
});

Deno.test('the other parent left between listing and erasing: this call fails, the next one finishes', async () => {
  const w = world({ members: { [SHARED]: [USER, OTHER] }, files: receipts(SHARED, 2) });
  const prepare = w.deps.prepare;
  w.deps.prepare = async (u) => {
    const listed = await prepare(u);
    w.members.set(SHARED, [USER]);
    w.deps.prepare = prepare;
    return listed;
  };
  await assertRejects(() => deleteAccount(w.deps, GOOD, CONFIRM), Error, 'family_not_prepared');
  assertEquals(w.files.size, 2);
  assertEquals(w.users.has(USER), true);

  const r = await deleteAccount(w.deps, GOOD, CONFIRM);
  assertEquals(r.body, { deleted: true, family_erased: true });
  assertEquals(w.files.size, 0);
  assertEquals(w.members.has(SHARED), false);
});
