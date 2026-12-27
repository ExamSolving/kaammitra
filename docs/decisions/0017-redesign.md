# 0017: Redesign of the app

**Date:** 26 December 2026

The look and the way through the app changed. Backend, data, rules and permissions did not.

| Choice | Reason |
|---|---|
| Tabs only on the four main pages | A page with one task shows one task. Its main button takes the place of the tabs |
| The main button of forms is fixed at the lower edge | Nobody has to scroll to find out how to continue |
| Dropdowns open a bottom sheet instead of a small menu | Large rows are easy to tap and to read, also with large text |
| The job page shows four steps: Request, Agreed, Work, Done | Both people see at once where the job stands and what comes next |
| Every service has its own sign and colour (`service_look.dart`) | It is recognised without reading. Unknown services get a neutral sign, so staff can add services without an update |
| Short pages keep all their parts alive (`PageScroll`); long lists still build only what is visible | A form checks every field, also those that are scrolled away |
| The worker's area form takes the area chosen on the phone also when the list of areas arrives late | Found by the tests: the field could stay empty |
| No new packages, no custom animations | Size and speed on phones with 3 GB of memory stay as they were |

**Tests:** the steps in the tests follow the new way (back arrow before a tab, topic in a dropdown). What the tests expect from the app is unchanged.
