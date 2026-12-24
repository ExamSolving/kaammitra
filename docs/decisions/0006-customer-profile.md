# 0006: Customer profile and addresses

**Date:** 24 December 2026

| Choice | Reason |
|---|---|
| The app writes name, place and addresses directly, limited by rules | No function call for every small change; also works offline |
| Addresses have the fixed IDs `1` to `5` | Database rules cannot count documents, so the IDs are the limit |
| The main address is one field in the user document | Two addresses can never both be the main one |
| Exact position from the phone's GPS, without a map | Free, needs no Google Maps key or billing, and is more exact than moving a pin |
| Exact position is refused if it is vaguer than 100 m or 15 km from the chosen place | Nobody saves the wrong house by mistake |
| Without internet a change counts as kept on the phone, and the message says so | Honest, and nobody types an address twice |
| The place on the phone and in the account are matched at login | A guest's choice is not lost, and a new phone knows the place |
| Staff cannot open customers' addresses | They do not need them; a worker gets a copy after accepting (M11) |

**Left for later:** the photo (M07, together with image processing), choosing an address for an enquiry (M11).
