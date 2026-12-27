import { FieldValue, type Firestore } from "firebase-admin/firestore";

type Data = Record<string, unknown>;
interface FakeRef {
  path: string;
}
interface Found {
  id: string;
  data: () => Data;
  ref: FakeRef;
}

/** Filters, order and limit, enough for the queries in this project. */
class FakeQuery {
  constructor(
    private readonly docs: Map<string, Data>,
    private readonly path: string,
    /** Every collection with this name, wherever it is. */
    private readonly isGroup = false,
    private readonly steps: ((found: [string, Data][]) => [string, Data][])[] = [],
  ) {}

  private then(step: (found: [string, Data][]) => [string, Data][]) {
    return new FakeQuery(this.docs, this.path, this.isGroup, [...this.steps, step]);
  }
  where(field: string, is: "==" | "<=" | "<" | ">=", value: unknown) {
    const fits = {
      "==": (saved: unknown) => saved === value,
      "<=": (saved: unknown) => isUpTo(saved, value),
      ">=": (saved: unknown) => isUpTo(value, saved),
      // Never true for a missing value, like in Firestore.
      "<": (saved: unknown) => isUpTo(saved, value) && !isUpTo(value, saved),
    }[is];
    return this.then((found) => found.filter(([, data]) => fits(data[field])));
  }
  orderBy(field: string, direction: "asc" | "desc" = "asc") {
    const sign = direction === "desc" ? -1 : 1;
    return this.then((found) =>
      [...found].sort(([, a], [, b]) => sign * order(a[field], b[field])),
    );
  }
  startAfter(last: { ref: FakeRef }) {
    return this.then((found) => found.slice(found.findIndex(([path]) => path === last.ref.path) + 1));
  }
  limit(max: number) {
    return this.then((found) => found.slice(0, max));
  }
  select() {
    return this;
  }
  async get(): Promise<{ docs: Found[] }> {
    const depth = this.path.split("/").length + 1;
    const all = [...this.docs].filter(([path]) =>
      this.isGroup
        ? path.split("/").at(-2) === this.path
        : path.startsWith(`${this.path}/`) && path.split("/").length === depth,
    );
    return {
      docs: this.steps
        .reduce((found, step) => step(found), all)
        .map(([path, data]) => ({
          id: path.split("/").at(-1)!,
          data: () => structuredClone(data),
          ref: { path },
        })),
    };
  }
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
      set: async (data: Data, options?: { merge?: boolean }) =>
        void this.docs.set(path, options?.merge ? merge(this.docs.get(path) ?? {}, data) : data),
      update: async (data: Data) => {
        const saved = this.docs.get(path);
        if (!saved) {
          throw new Error(`Not found: ${path}`);
        }
        this.docs.set(path, { ...saved, ...data });
      },
      delete: async () => void this.docs.delete(path),
      collection: (name: string) => ({
        doc: (id: string): FakeRef => ({ path: `${path}/${name}/${id}` }),
      }),
    };
  }

  collection(name: string) {
    const query = new FakeQuery(this.docs, name);
    return Object.assign(query, { doc: () => this.doc(`${name}/auto${++this.nextId}`) });
  }

  collectionGroup(name: string) {
    return new FakeQuery(this.docs, name, true);
  }

  async recursiveDelete(ref: FakeRef): Promise<void> {
    for (const path of [...this.docs.keys()]) {
      if (path === ref.path || path.startsWith(`${ref.path}/`)) this.docs.delete(path);
    }
  }

  async runTransaction<T>(run: (tx: unknown) => Promise<T>): Promise<T> {
    for (let attempt = 1; ; attempt += 1) {
      const writes = new Map<string, Data | null>();
      const tx = {
        get: async (ref: FakeRef | FakeQuery) => {
          if (writes.size > 0) {
            throw new Error("Firestore needs all reads before writes.");
          }
          if (ref instanceof FakeQuery) {
            return ref.get();
          }
          const data = this.docs.get(ref.path);
          return { data: () => (data ? structuredClone(data) : undefined) };
        },
        set: (ref: FakeRef, data: Data, options?: { merge?: boolean }) =>
          void writes.set(ref.path, options?.merge ? merge(this.docs.get(ref.path) ?? {}, data) : data),
        update: (ref: FakeRef, data: Data) => {
          const saved = writes.get(ref.path) ?? this.docs.get(ref.path);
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

const order = (a: unknown, b: unknown): number =>
  typeof a === "string" && typeof b === "string" ? (a < b ? -1 : a > b ? 1 : 0) : Number(a) - Number(b);

/** Texts in the order of the alphabet, and times. Missing values never match. */
const isUpTo = (saved: unknown, limit: unknown): boolean =>
  typeof saved === "string" && typeof limit === "string"
    ? saved <= limit
    : saved instanceof Date && limit instanceof Date && saved <= limit;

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
