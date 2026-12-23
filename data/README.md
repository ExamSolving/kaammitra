# Localities

`localities.csv` is the list of places customers can choose. Open it in Excel, Numbers or Google Sheets, and save it as CSV (UTF-8).

| Column | What to write |
|---|---|
| `id` | Leave empty for a new place. It is filled in for you and must never change |
| `name_en`, `name_hi` | Name as local people say it |
| `zone` | Town the place belongs to, in English |
| `villages` | Villages, mohallas and other spellings it covers, separated by `;` |
| `pincode` | 6 digits |
| `latitude`, `longitude` | In Google Maps, press and hold the centre of the place and copy the two numbers |
| `active` | `yes` or `no` |

Then run `node scripts/import_localities.mjs`. It checks every row and explains mistakes.

**A locality is not a single village.** Group villages that a worker would treat as one trip. About 25 localities are enough for the launch.

**The rows here are a starter list for testing**, taken from published post office, court and Wikipedia pages. Some PIN codes and the villages next to each place are not confirmed. Check every row locally before the launch.
