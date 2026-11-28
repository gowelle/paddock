---
version: 1
slug: "sources-paddockapp"
primary_target: "Sources/PaddockApp"
related_targets: []
---

# Surface brief: the Paddock app (main window, menu, tool areas)

Scope: the whole Mac app. Visitor mode: Operate. Platform: native macOS (SwiftUI).

Audience and job: a PHP developer on an Intel Mac, mid-work, checking what is running and acting on it.
Task: see every site, service and task with its state; reach any area in one click; act in place.
Constraints: native controls only; PRODUCT.md's three principles; light and dark appearance; no feature removed.
Confirmed with the owner (2026-11-28): replace the old look; the app felt scattered across windows, plain, and new
features (sharing, device setup, services) had no home. Chosen card: Graphite.

## Direction contract

THESIS: One Paddock window where everything it runs has a home, drawn like the Mac utilities of the Intel era.
It refuses both the scattered menu-plus-six-windows arrangement and the stock white sidebar-and-cards settings window.

OWN-WORLD: Graphite chrome: a cool grey unified toolbar, the system's own source list (amended after the finish
review: a custom ground made its labels unreadable in some window states), white tables ruled in
grey hairlines, one aqua-blue for selection and links. Status is a lozenge: a pill with bold white text, green
running, red broken, grey stopped. Compact system text; no display face.

STORY: The developer opens Paddock, reads the state of everything at once, goes to any area from the source
list, and fixes what is broken where it is shown.

FIRST VIEWPORT: An 1100 by 720 window. Toolbar: title, "Running", Check a site, Stop. Source list (212 wide):
Overview, Sites, Services, Tasks; Mail, Logs, Dumps, Databases; Devices, Doctor; Settings as the last row
(a real list row, so the keyboard reaches it; amended after the finish review).
Content: "Overview" with counts, a row of status lozenges, a running bar, the Sites table left, Services right.
Primary action: the toolbar's Stop/Start.

FORM: Mac OS X 10.6-era utility; position 1 on the ordered list (the pick card, chosen by the owner);
seed:cdb9d164f97abe65. Signature move: status lozenges plus the running bar.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance

Unresolved: whether the separate tool windows stay available beside the main window; the website and the
device setup page follow in a later slice.
