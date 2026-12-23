declare module "*/import_localities.mjs" {
  export function convert(text: string): {
    problems: string[];
    areas: Record<string, unknown>[];
    rows: string[][];
  };
}
