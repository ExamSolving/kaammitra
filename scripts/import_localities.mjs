// Checks data/localities.csv and writes the list used by the app.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const COLUMNS = ['id', 'name_en', 'name_hi', 'zone', 'villages', 'pincode', 'latitude', 'longitude', 'active'];
const DISTRICT = 'up_kushinagar';

export function parseCsv(text) {
  const rows = [[]];
  let field = '';
  let quoted = false;
  const input = text.replace(/^\uFEFF/, '');
  for (let i = 0; i < input.length; i += 1) {
    const char = input[i];
    if (quoted) {
      if (char === '"' && input[i + 1] === '"') { field += '"'; i += 1; }
      else if (char === '"') quoted = false;
      else field += char;
    } else if (char === '"') quoted = true;
    else if (char === ',') { rows.at(-1).push(field.trim()); field = ''; }
    else if (char === '\n') { rows.at(-1).push(field.trim()); field = ''; rows.push([]); }
    else if (char !== '\r') field += char;
  }
  rows.at(-1).push(field.trim());
  return rows.filter((row) => row.some((cell) => cell !== ''));
}

const slug = (text) => text.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');

/** Returns the app list and the rows with their permanent IDs, or problems. */
export function convert(text) {
  const [header, ...rows] = parseCsv(text);
  const problems = [];
  if (!header || header.join() !== COLUMNS.join()) {
    return { problems: [`The first row must be: ${COLUMNS.join(',')}`], areas: [], rows: [] };
  }
  const zones = new Map();
  const localities = [];
  const ids = new Set();

  rows.forEach((cells, index) => {
    const line = index + 2;
    const row = Object.fromEntries(COLUMNS.map((name, i) => [name, cells[i] ?? '']));
    const report = (message) => problems.push(`Row ${line} (${row.name_en || 'no name'}): ${message}`);

    if (cells.length > COLUMNS.length) report('has too many columns. Put text that contains a comma in quotes.');
    if (!row.name_en || !slug(row.name_en)) report('name_en is missing or has no English letters.');
    if (!/\p{Script=Devanagari}/u.test(row.name_hi)) report('name_hi must be in Hindi.');
    if (!slug(row.zone)) report('zone is missing.');
    if (!/^[1-9][0-9]{5}$/.test(row.pincode)) report('pincode must have 6 digits.');
    const latitude = Number(row.latitude);
    const longitude = Number(row.longitude);
    // The district with some space around it.
    if (!(row.latitude && latitude > 26.3 && latitude < 27.6 && longitude > 83.2 && longitude < 84.7)) {
      report('latitude and longitude are missing, swapped or outside the Kushinagar area.');
    }
    if (!['yes', 'no'].includes(row.active.toLowerCase())) report('active must be yes or no.');

    const zoneId = `${DISTRICT}_${slug(row.zone)}`;
    const id = row.id || `${zoneId}_${slug(row.name_en)}`;
    if (!/^[a-z]{2}(_[a-z0-9]+){1,8}$/.test(id)) report('id may contain only small English letters, digits and _.');
    if (ids.has(id)) report(`is in the list twice (${id}).`);
    ids.add(id);
    row.id = id;
    cells.splice(0, cells.length, ...COLUMNS.map((name) => row[name]));

    zones.set(zoneId, { id: zoneId, type: 'zone', name: { en: row.zone, hi: '' }, parentId: DISTRICT, isActive: true });
    localities.push({
      id,
      type: 'locality',
      name: { en: row.name_en, hi: row.name_hi },
      zoneId,
      aliases: [...new Set(row.villages.split(';').map((name) => name.trim()).filter(Boolean))],
      pincodes: [row.pincode],
      centroid: { latitude, longitude },
      isActive: row.active.toLowerCase() === 'yes',
    });
  });

  // The Hindi name of a zone is that of its place with the same name.
  for (const zone of zones.values()) {
    const inZone = localities.filter((area) => area.zoneId === zone.id);
    const main = inZone.find((area) => slug(area.name.en) === slug(zone.name.en)) ?? inZone[0];
    zone.name.hi = main?.name.hi ?? zone.name.en;
  }
  return { problems, areas: [...zones.values(), ...localities], rows };
}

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

if (import.meta.url === pathToFileURL(process.argv[1]).href) main();
