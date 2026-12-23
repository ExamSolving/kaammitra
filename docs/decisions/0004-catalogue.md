# 0004: Services and localities

**Date:** 23 December 2026

| Choice | Reason |
|---|---|
| The lists ship inside the app; staff changes from Firestore replace items | Quick first start, works offline, no reads until something changes |
| `catalogueVersion` rises with every change | Phones read the catalogue again only then |
| Search runs on the phone and forgives one wrong letter | Free, instant, and suits mixed Hindi and English |
| Only approximate location, read once | Enough to find the locality; easier to trust |
| Localities come from `data/localities.csv` | Field staff can edit a spreadsheet; the importer checks it |
| A place further than 12 km from every locality is "not served yet" | Nobody is sent to a wrong town |

**Moved:** the map pin goes to M06 and M07, where exact addresses need it. It requires a Google Maps key.
**Next:** the admin screens for this catalogue are part of M05.
