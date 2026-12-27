# FieldOps Maintenance Suite

A cross-platform field operations app for facilities and maintenance teams, built with Flutter. It covers the daily loop of a maintenance desk: seeing what is open, dispatching work orders to technicians, tracking assets and their service history, and keeping work going when a technician loses signal on site.

The app runs on Android, iOS and the web from one codebase. The screenshots below are from the web build.

## Screenshots

Operations dashboard on desktop:

![Operations dashboard](docs/screenshots/dashboard-desktop.png)

Work order dispatch board:

![Work order board](docs/screenshots/work-orders-board.png)

Asset detail and tag inspection on a phone:

![Asset detail on mobile](docs/screenshots/asset-detail-mobile.png)

## What it does

- **Operations dashboard.** KPI cards for active work orders, SLA compliance, equipment uptime and pending offline syncs. A weekly opened vs resolved chart drawn with a custom painter, open orders by priority, technician workload against capacity, and a list of orders close to or past their SLA deadline.
- **Work orders and dispatch board.** Kanban board with the five statuses (Open, Dispatched, In Progress, Awaiting Parts, Closed) and a table view. Cards can be dragged between columns; moves that break the workflow are rejected with a message. Filters for priority, site, technician and status, plus text search. Create and edit dialog, checklist with progress, parts-used log, and SLA countdown badges.
- **Asset registry.** Searchable list of generators, HVAC units, pumps and switchgear with a health score ring, next service date, maintenance schedule progress, linked work orders, service history timeline and a QR-style asset tag with an inspection checklist.
- **Offline sync queue.** A connectivity switch simulates going offline. Changes made offline are applied locally and queued. When back online, "Sync now" replays the queue in order. If the server copy changed the same field in the meantime, the change is flagged as a conflict and a three-way preview (before, this device, server) offers keep mine, keep server, or merge. Going offline simulates a dispatcher reassigning WO-2405 on the server, so editing that order's technician while offline produces a conflict to try out.

## Architecture

The code is organised feature first:

```
lib/
  app/            app widget, router, shell layout, theme, module list
  core/
    models/       work orders, assets, technicians
    domain/       workflow rules and SLA calculator
    sync/         mutation queue and conflict resolver
    data/         demo seed data
    state/        Riverpod store
    plugins/      module registry
  features/
    dashboard/
    work_orders/
    assets/
    sync/
  shared/widgets/ badges, cards, page header, entrance motion
```

Each feature is a module that implements `FieldModule` in `lib/core/plugins/module_registry.dart`. A module declares its id, label, icons, path and routes. `buildDefaultRegistry()` in `lib/app/modules.dart` registers them, and the router and the navigation rail, bottom bar and drawer are all built from the registry. Adding a screen means writing a module and registering it; the shell does not need to change. Registering two modules with the same id or path throws at startup.

State lives in a Riverpod `Notifier` (`fieldOpsProvider`). Navigation uses go_router with a shell route. The layout switches between an extended rail (desktop, 1100px and up), a compact rail (tablet) and a bottom bar with a drawer (phones, under 720px).

Workflow rules and SLA maths are plain Dart with no Flutter dependency, so they are tested directly. The sync engine keeps the last server version the device saw, the local copy and the current server copy, and uses a three-way diff to decide between a clean push, a quiet merge and a conflict.

## Motion

- KPI numbers count up and their progress bars fill on load; dashboard sections fade and slide in with a short stagger.
- Chart bars rise one after another and the trend line draws with them. Hovering a day shows its counts.
- Kanban cards animate in and out of columns with an `AnimatedList`, lift on hover, and columns highlight green or red while a card is dragged over them depending on whether the move is allowed.
- Board and list views cross-fade with `AnimatedSwitcher`. Work order ids and asset icons use `Hero` transitions into detail pages.
- The offline banner slides down under the top bar, the sync queue expands conflict previews with `AnimatedSize`, and drawer items slide in one after another.
- Light and dark themes, toggled from the top bar.

## Running

Developed with Flutter 3.50 (stable).

```bash
flutter pub get
flutter run -d chrome
```

For a release web build:

```bash
flutter build web
```

The output goes to `build/web`. Deep links use hash URLs, so any static file server works.

## Tests

```bash
flutter analyze
flutter test
```

The tests cover:

- work order status transitions, including blocked moves, closing and reopening
- SLA deadlines, due soon and breached states, compliance percentage and countdown formatting
- the conflict resolver: conflict detection, three-way merge, keep local and keep remote
- the offline queue: queueing, ordered replay, rebasing, conflicts, resolutions and orders created offline
- widget flows: dashboard KPIs, phone layout, board and detail navigation, status changes, creating a work order, list search, offline banner and queue, asset detail and dark mode

## Notes

Data is held in memory and resets on reload. The server side of the sync is simulated inside the store, so there is no backend to run. Swapping in a real API means replacing the server copy handling in `FieldOpsNotifier` and keeping the queue and resolver as they are.
