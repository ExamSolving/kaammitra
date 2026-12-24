// Checks data/localities.csv and writes the list used by the app.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { COLUMNS, convert } from '../packages/catalogue/localities.mjs';

const csvCell = (text) => (/[",\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text);

function main() {
  const root = join(dirname(fileURLToPath(import.meta.url)), '..');
  const source = join(root, 'data/localities.csv');
  const { problems, areas, rows } = convert(readFileSync(source, 'utf8'));
  if (problems.length > 0) {
    console.error(`Nothing was changed. Please correct data/localities.csv:\n- ${problems.join('\n- ')}`);
    process.exitCode = 1;
    return;
  }
  writeFileSync(source, `${[COLUMNS, ...rows].map((row) => row.map(csvCell).join(',')).join('\n')}\n`);
  const lines = areas.map((area) => `  ${JSON.stringify(area)}`).join(',\n');
  writeFileSync(join(root, 'apps/mobile/assets/seed/service_areas.json'), `[\n${lines}\n]\n`);
  const active = areas.filter((area) => area.type === 'locality' && area.isActive).length;
  console.log(`Ready: ${active} active localities.`);
}

main();
