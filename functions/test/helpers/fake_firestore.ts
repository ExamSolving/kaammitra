import type { Firestore } from "firebase-admin/firestore";

type Data = Record<string, unknown>;
interface FakeRef {
  path: string;
}

/**
 * A small in-memory stand-in for the parts of Firestore the core uses. It keeps
 * two important rules: reads come before writes, and a failed transaction saves
 * nothing. The emulator tests cover real behaviour such as parallel requests.
 */
export class FakeFirestore {
  readonly docs = new Map<string, Data>();
  /** How often each transaction runs, to imitate Firestore retries. */
  attempts = 1;
  private nextId = 0;

  doc(path: string) {
    return {
      path,
      get: async () => ({ data: () => this.docs.get(path) }),
      collection: (name: string) => ({
        doc: (id: string): FakeRef => ({ path: `${path}/${name}/${id}` }),
      }),
    };
  }

  collection(name: string) {
    return { doc: () => this.doc(`${name}/auto${++this.nextId}`) };
  }

  async runTransaction<T>(run: (tx: unknown) => Promise<T>): Promise<T> {
    for (let attempt = 1; ; attempt += 1) {
      const writes = new Map<string, Data>();
      const tx = {
        get: async (ref: FakeRef) => {
          if (writes.size > 0) {
            throw new Error("Firestore needs all reads before writes.");
          }
          const data = this.docs.get(ref.path);
          return { data: () => (data ? structuredClone(data) : undefined) };
        },
        set: (ref: FakeRef, data: Data, options?: { merge?: boolean }) =>
          void writes.set(ref.path, options?.merge ? { ...this.docs.get(ref.path), ...data } : data),
        update: (ref: FakeRef, data: Data) => {
          const saved = this.docs.get(ref.path);
          if (!saved) {
            throw new Error(`Not found: ${ref.path}`);
          }
          writes.set(ref.path, { ...saved, ...data });
        },
        create: (ref: FakeRef, data: Data) => {
          if (this.docs.has(ref.path) || writes.has(ref.path)) {
            throw new Error(`Already exists: ${ref.path}`);
          }
          writes.set(ref.path, data);
        },
      };
      const result = await run(tx);
      if (attempt >= this.attempts) {
        writes.forEach((data, path) => this.docs.set(path, data));
        return result;
      }
    }
  }

  in(collection: string): Data[] {
    return [...this.docs].filter(([path]) => path.startsWith(`${collection}/`)).map(([, d]) => d);
  }

  asFirestore(): Firestore {
    return this as unknown as Firestore;
  }
}
