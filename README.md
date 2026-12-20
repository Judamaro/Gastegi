# Gastegi

A personal expense tracker that keeps everything on your device. There is no account to create and
no server: your data lives in a local SQLite database.

- [Using Gastegi](#using-gastegi): what the app does and how to get started.
- [Technical overview](#technical-overview): architecture, data model and how to build, test and
  extend it.

---

## Using Gastegi

### Why Gastegi

- **Private by design.** No sign-up and no cloud. Your expenses stay on your device, and the app
  works without an internet connection.
- **Quick to use.** Opening a new expense puts the cursor on the amount and brings up the keyboard,
  so recording one takes a few taps.
- **Clear about your month.** You can see how much you have spent, where it went and how close you
  are to each budget.

### Features

#### Home

- Total spent this month, compared with the same days of the previous month.
- Budgets close to their limit or over it, if there are any. Tap one to open its category.
- Donut chart of spending by category. Tap a slice or a legend row to open that category.
- Daily spending trend for the current month, stacked by category.
- Bar chart of the last 6 months, stacked by category, with the total of each month.

All three charts use the same colour for each category, so they can be read together.

#### Category detail

- What the category represents in the current month, as an amount and a share of your total.
- Budget progress for the category, and a button to edit it.
- Spending by week, and the list of expenses of the month.

#### New expense

- Enter the amount, then choose a category and an account.
- Date: today, yesterday or any earlier date since 2020. Future dates are not allowed.
- The account you used last is already selected.
- Optional description. If you leave it empty, the expense takes the name of its category.

#### History

- Expenses grouped by day.
- Go back month by month, as far as your first expense. Each month shows how many expenses it has and
  what they add up to. Tapping a month in the Home bar chart opens it here.
- Filter by category and, in the current month, by the last 15 or 7 days.
- Search by description or category name.
- Tap an expense to edit or delete it, here or in the detail of its category. Deleting takes effect at
  once, and you can undo it until you make another change or leave the screen.

#### Accounts

- Create as many accounts as you need (cash, debit card, bank, wallet…), each with a name, a type,
  an icon and a balance.
- See the balance of each account and your total balance. Balances update as you record expenses.
- Transfer money between two accounts.
- Delete an account at any time: its expenses are kept. If it has expenses, you can archive it
  instead: it leaves your total balance and your lists, and you can restore it at the end of the
  Accounts tab.

#### Budgets

- Give each category a monthly budget, and see how much you have spent and how much is left, by
  category and overall. The overall figure leaves out categories without a budget.
- Budgets that need attention come first. Tap one to edit it or to see its expenses.
- An amber **Warning** label appears at 90% of a budget, and a red **Over** label at 100%.
- Create, rename, recolour and delete categories. A category with expenses cannot be deleted; if you
  no longer use it, set its budget to zero.

#### Language and display

- English and Spanish. The app follows the language of your device, including how dates and amounts
  are written (`€1,234.56` or `1.234,56 €`).
- Dark theme.
- Works on phones and tablets, in portrait and landscape.
- Respects your system text size, up to 1.3×.

### Getting started

1. **Create an account** in the Accounts tab, with its current balance. You need at least one to
   record an expense.
2. **Review your categories** in the Budget tab. The app starts with six, with suggested budgets:
   Comida, Transporte, Hogar, Ocio, Salud and Compras. These starting names are in Spanish whatever
   your language, and you can rename them.
3. **Record your first expense** from the Add tab.

### Current limitations

- Only expenses are tracked. There is no income; to reflect money coming in, edit the account
  balance.
- The currency is always the euro.
- The detail of a category only covers the current month.
- Transfers update balances, but there is no screen that lists them.
- There is no backup, export or sync between devices, so your data stays on that one device.

### Installing

There are no packaged releases yet, so the app has to be built from source. See
[Getting started as a developer](#getting-started-as-a-developer).

---

## Technical overview

Flutter application with a Feature-First architecture, three layers per feature, Riverpod for state
and go_router for navigation. It targets Android, iOS, Linux, Windows and macOS.
**Web does not work**, because `sqflite_common_ffi_web` is not included.

### Tech stack

| Concern         | Package                                                                  |
|-----------------|--------------------------------------------------------------------------|
| Language        | Dart SDK `^3.12.2`, Flutter                                              |
| State           | `flutter_riverpod`                                                       |
| Navigation      | `go_router`                                                              |
| Persistence     | `sqflite`, plus `sqflite_common_ffi` on Linux, Windows and in tests      |
| Identifiers     | `uuid`                                                                   |
| Charts          | `fl_chart`                                                               |
| Responsive size | `flutter_screenutil_plus`                                                |
| Localization    | `flutter_localizations`, `intl`, generated from `.arb` files             |
| Typography      | Inter and Phosphor icon fonts, bundled in `assets/fonts/`                |

### Architecture

Organize by feature first, and by responsibility second:

```text
lib/
├── main.dart              Entry point
├── app/                   What applies to the whole app
│   ├── app.dart             MaterialApp.router
│   ├── bootstrap.dart       Single composition point
│   ├── router/              go_router: routes, shell and tab bar
│   ├── theme/               Colours, spacing, typography, icons
│   ├── state/               AppData: the shared data snapshot
│   └── config/              Environment and global configuration
├── core/                  Shared, with no owner
│   ├── errors/              Exceptions (technical) and failures (domain)
│   ├── storage/             Database, schema, seed, balances
│   ├── utils/               Dates, formatters, screen, providers
│   ├── widgets/             Generic shared components
│   └── network/             Reserved (see its README)
├── features/              One folder per feature
│   ├── accounts/            Accounts and transfers
│   ├── budgets/             The budget warning rule
│   ├── categories/          Categories, their detail and their budgets
│   ├── dashboard/           Home
│   └── expenses/            New expense and history
└── l10n/                  .arb catalogs
```

Each feature follows the same shape:

```text
features/<name>/
├── domain/                What the business needs
│   ├── entities/            Pure Dart, no Flutter
│   ├── repositories/        Contracts (abstract interface class)
│   └── usecases/            Actions with real logic
├── data/                  How it is fetched and stored
│   ├── models/              fromRow: database row -> entity
│   └── repositories/        The concrete implementation
└── presentation/          How people use it
    ├── pages/               Navigable screens
    ├── widgets/             Components of this feature
    └── providers/           State (Riverpod)
```

`dashboard` has no `data/`: it is a read-only aggregator over the data of the other features.

`budgets` is a single domain rule: the fraction of a budget at which the app warns. The budget is a
column of the category, so the screen that edits it lives in `categories`, because it needs that
repository and rule 2 below stops a feature from reaching into the `data/` of another. The tab is
still called Budget and the route is still `/budgets`.

Design patterns: Repository, use cases, immutable snapshot state, failures returned as values,
soft delete, derived balances, composition root (`bootstrap`).

#### Architecture rules

1. **The domain does not depend on Flutter.** `Category` stores `colorValue` (an ARGB integer) and
   `iconKey` (a string), and `app/theme/entity_visuals.dart` translates them to `Color` and
   `IconData`. This lets the domain be tested without the framework, and it could be reused from a
   sync isolate.
2. **A feature only imports the `domain/` of another feature** (entities and repository contracts),
   never its `data/` or `presentation/`. An expense references a category and an account, so full
   independence is impossible; limiting the dependency to abstractions keeps it sustainable.

`test/architecture_test.dart` enforces both, and also checks that `core/` does not depend on any
feature.

### Data model

Every primary key is a UUID. Foreign keys are enforced (`PRAGMA foreign_keys = ON`).

| Table        | Columns                                                                                                                                  |
|--------------|------------------------------------------------------------------------------------------------------------------------------------------|
| `categories` | id, name, color, icon_key, budget, sort_order, created_at, updated_at, deleted_at                                                        |
| `accounts`   | id, name, kind, icon_key, initial_balance, balance, archived, sort_order, created_at, updated_at, deleted_at                             |
| `expenses`   | id, spent_on, description, category_id (FK → categories), account_id (FK → accounts), amount, created_at, updated_at, deleted_at         |
| `transfers`  | id, made_on, from_account_id (FK → accounts), to_account_id (FK → accounts), amount, created_at, updated_at, deleted_at                  |
| `sync_state` | key, value. It only stores `device_id` for now                                                                                           |

- **`accounts.balance` is a cache**, recalculated in the same transaction as each write:
  `initial_balance - expenses - outgoing transfers + incoming transfers`. Editing a balance moves the
  difference to `initial_balance`.
- **Deletes are soft.** The row survives as a tombstone (`deleted_at`) so that a delete can be
  propagated once sync exists.
- **Names are unique among live rows.** The `UNIQUE` indexes on category and account names are
  partial (`WHERE deleted_at IS NULL`), so the name of a deleted row can be reused.
- **The first run seeds** the six starting categories and the `device_id`, with no accounts or
  expenses.

The schema is prepared for cloud sync, which does not exist yet. `lib/core/network/README.md`
explains what is reserved for it.

### Navigation

| Route                 | Screen          | Notes                                                |
|-----------------------|-----------------|------------------------------------------------------|
| `/home`               | Home            | Shell branch, initial route                          |
| `/home/categories/:id`| Category detail | Nested under Home, linked by id and never by name    |
| `/history`            | History         | Shell branch                                         |
| `/accounts`           | Accounts        | Shell branch                                         |
| `/budgets`            | Budgets         | Shell branch                                         |
| `/budgets/categories/:id` | Category detail | The same screen, opened from Budgets             |
| `/add`                | New expense     | Outside the shell: the only screen without a tab bar |

### Design decisions

- **Forms are inline, not dialogs.** Creating an account, making a transfer and confirming a delete
  all render under the list. The app does not interrupt: it shows the consequence where the user was
  already looking.
- **The amount uses the system keyboard.** The large figure on New expense *is* the input field.
  `MoneyInputFormatter` applies the input rules (one decimal separator, integer and decimal limits)
  through `MoneyLabels.canonical`, the same path as the balance and transfer fields. A dot typed in
  Spanish counts as a decimal separator, because mobile numeric keyboards offer the dot in any
  language, and the thousands separator never has to be typed.
- **Amounts are stored in canonical form and displayed in the device language.** Form state holds
  `1234.56`, and the page renders `1.234,56 €` or `€1,234.56`. The currency comes from
  `AppConfig.currencyCode`, and `intl` derives the symbol from the ISO code.
- **Transfers are rows, not balance subtractions.** A mutated counter cannot be merged: two offline
  devices each subtracting would end up with a wrong balance.
- **The UI is measured in design dp, not pixels.** The canvas is a 390×844 phone and
  `flutter_screenutil_plus` scales those measurements to the real device, text included. Use `.r` for
  components and `.sp` for fonts. `.w` would scale by width and multiply by 2.16 in landscape.
- **System text size is capped at 1.3×.** Beyond that, large figures no longer fit even when they
  shrink: the `FittedBox` on Home and the measured amount on New expense would become illegible. The
  only exceptions are the two texts in the centre of the donut, which are sized from its diameter.
- **On tablets, content is limited to 600 dp and centred** rather than stretched, because a 700 dp
  column is hard to read. In landscape, navigation moves to the left side and Home uses two columns.
- **New expense is a single scrolling column**, in landscape too. The system keyboard takes half the
  screen, and a second column would end up behind it.
- **Month abbreviations are written by hand** in the `.arb` files. Spanish CLDR returns `ago.` and
  `sept.`, with a dot and up to four letters, which overflow the narrow chart labels.
- **Day arithmetic uses `DateTime(y, m, d - n)`**, never `Duration(days: n)`. With daylight saving
  time, seven days of `Duration` can land at 23:00 on the previous day.

### Configuration

The environment is set at compile time with `--dart-define`, not read from a file at runtime. A
bundled `.env` would ship as an asset anyone can open, so it is no place for anything sensitive.
`.env.example` documents the available variables.

| Variable  | Value         | Database file        |
|-----------|---------------|----------------------|
| `APP_ENV` | `development` | `gastegi-dev.db`     |
|           | `staging`     | `gastegi-staging.db` |
|           | `production`  | `gastegi.db`         |

`development` is the default, and each environment has its own file so that a development build
never writes over real data.

`AppConfig` (`lib/app/config/app_config.dart`) holds the currency code (`EUR`) and the fallback
locale.

### Getting started as a developer

`lib/l10n/generated/` is ignored by git, so run `pub get` first on a fresh clone. Otherwise the
`AppLocalizations` imports do not resolve.

```bash
flutter pub get
```

```bash
flutter run
```

To use another environment:

```bash
flutter run --dart-define=APP_ENV=staging
```

To build an Android package with the production database:

```bash
flutter build apk --dart-define=APP_ENV=production
```

The Android release build is still signed with the debug key and uses the placeholder application id
`com.example.gastegi`, so both must change before publishing to a store.

### Tests

`test/` mirrors `lib/`. Tests run against real in-memory SQLite, without mocks.

Analyze and test (required before every commit):

```bash
flutter analyze && flutter test
```

Architecture rules only:

```bash
flutter test test/architecture_test.dart
```

Full flow, with a device connected:

```bash
flutter test integration_test/app_test.dart
```

`test/responsive_test.dart` walks the app through five resolutions and two text scales. It detects
overflows but not text that is elided, shrunk or clipped, so layout changes also need an assertion on
the real size.

`flutter analyze` is configured strictly: `strict-casts`, `strict-raw-types`,
`always_use_package_imports`, and `unawaited_futures` as an error.

### Database migrations

While a schema is unreleased, change its DDL directly. Once it is in production, raise
`AppDatabase.schemaVersion` **and** add its step to `_migrations` in
`lib/core/storage/app_database.dart`. Otherwise the app throws `MissingMigrationException` at startup
on devices that already have it installed, while a fresh install still works.

### Contributing

[`CLAUDE.md`](CLAUDE.md) (in Spanish) describes where each thing goes, the step-by-step recipe for
adding a feature, and the invariants that break silently. Read it before changing the code. Code
comments and commit messages are written in Spanish.

To add user-visible text, add it to both `lib/l10n/app_es.arb` (the template) and
`lib/l10n/app_en.arb`, and read it with `context.l10n` in the page. There is no user-facing text
outside `lib/l10n/`.
