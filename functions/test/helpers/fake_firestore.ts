import { FieldValue, type Firestore } from "firebase-admin/firestore";

type Data = Record<string, unknown>;
interface FakeRef {
  path: string;
}
interface FakeQuery {
  name: string;
  field: string;
  value: unknown;
  max: number;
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
    return {
      doc: () => this.doc(`${name}/auto${++this.nextId}`),
      where: (field: string, _is: "==", value: unknown) => ({
        limit: (max: number): FakeQuery => ({ name, field, value, max }),
        select: () => ({
          get: async () => ({
            docs: [...this.docs]
              .filter(([path, data]) => /^[^/]+\/[^/]+$/.test(path) && path.startsWith(`${name}/`) && data[field] === value)
              .map(([path]) => ({ id: path.split("/")[1] })),
          }),
        }),
        where: (second: string, _same: "==", other: unknown) => ({
          get: async () => ({
            docs: [...this.docs]
              .filter(([path, data]) => path.startsWith(`${name}/`) && data[field] === value && data[second] === other)
              .map(([path, data]) => ({ id: path.split("/")[1], data: () => data })),
          }),
        }),
      }),
    };
  }

  async runTransaction<T>(run: (tx: unknown) => Promise<T>): Promise<T> {
    for (let attempt = 1; ; attempt += 1) {
      const writes = new Map<string, Data | null>();
      const tx = {
        get: async (ref: FakeRef | FakeQuery) => {
          if (writes.size > 0) {
            throw new Error("Firestore needs all reads before writes.");
          }
          if ("field" in ref) {
            const docs = [...this.docs]
              .filter(([path, data]) => path.split("/")[0] === ref.name && path.split("/").length === 2 && data[ref.field] === ref.value)
              .slice(0, ref.max)
              .map(([path, data]) => ({ id: path.split("/")[1], data: () => structuredClone(data) }));
            return { docs };
          }
          const data = this.docs.get(ref.path);
          return { data: () => (data ? structuredClone(data) : undefined) };
        },
        set: (ref: FakeRef, data: Data, options?: { merge?: boolean }) =>
          void writes.set(ref.path, options?.merge ? merge(this.docs.get(ref.path) ?? {}, data) : data),
        update: (ref: FakeRef, data: Data) => {
          const saved = this.docs.get(ref.path);
          if (!saved) {
            throw new Error(`Not found: ${ref.path}`);
          }
          writes.set(ref.path, { ...saved, ...data });
        },
        delete: (ref: FakeRef) => void writes.set(ref.path, null),
        create: (ref: FakeRef, data: Data) => {
          if (this.docs.has(ref.path) || writes.has(ref.path)) {
            throw new Error(`Already exists: ${ref.path}`);
          }
          writes.set(ref.path, data);
        },
      };
      const result = await run(tx);
      if (attempt >= this.attempts) {
        writes.forEach((data, path) =>
          data ? this.docs.set(path, data) : this.docs.delete(path),
        );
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

/** Like Firestore: groups are merged field by field, lists are replaced. */
function merge(saved: Data, changes: Data): Data {
  const result = { ...saved };
  for (const [key, value] of Object.entries(changes)) {
    if (value instanceof FieldValue) {
      delete result[key];
    } else {
      result[key] = isGroup(value) ? merge(isGroup(result[key]) ? result[key] : {}, value) : value;
    }
  }
  return result;
}

const isGroup = (value: unknown): value is Data =>
  typeof value === "object" && value !== null && Object.getPrototypeOf(value) === Object.prototype;
