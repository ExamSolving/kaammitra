export interface Change {
  field: string;
  before: string;
  after: string;
}

/** Only the values that differ, for example { field: "name.hi", … }. */
export function changesOf(before: Record<string, unknown>, after: Record<string, unknown>): Change[] {
  const old = flatten(before);
  const now = flatten(after);
  return [...new Set([...old.keys(), ...now.keys()])]
    .map((field) => ({ field, before: old.get(field) ?? "", after: now.get(field) ?? "" }))
    .filter((change) => change.before !== change.after);
}

function flatten(value: Record<string, unknown>, path = ""): Map<string, string> {
  const fields = new Map<string, string>();
  for (const [key, item] of Object.entries(value)) {
    const field = path + key;
    if (Array.isArray(item)) fields.set(field, item.join(", "));
    else if (typeof item === "object" && item !== null) {
      flatten(item as Record<string, unknown>, `${field}.`).forEach((text, name) => fields.set(name, text));
    } else fields.set(field, item === null || item === undefined ? "" : String(item));
  }
  return fields;
}
