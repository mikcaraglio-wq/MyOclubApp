# MyOclub

An app for orienteering clubs: activities, registrations, family accounts and
the club balance. It's built with Flutter (installable web app) and Supabase.

**Status: step 2 of 5.**
- Step 1: login, clubs, families and profiles created by the admin, personal
  login links, athlete profiles with their balance.
- Step 2: activities with a custom registration form (defaults, conditional
  questions, summary counts), registration and cancellation with deadlines
  and capacity, "who's coming", admin list of registrations with a summary.
  Competitions have FISO categories that depend on sex and age, default
  registration dates, and an import from the FISO calendar.
- Next, step 3: payments and the club balance (fees, late-cancellation charges,
  waivers, "I've paid", travel expenses, admin approval).

See [Open points](#open-points) for what is still undecided.

---

## One-time setup

### 1. Supabase project

1. Go to [supabase.com](https://supabase.com), sign in and create a new
   project. Choose an **EU region** (e.g. Frankfurt). Save the database
   password in a password manager. It is never needed in this repository.
2. Open **SQL Editor → New query**, paste the whole content of
   `supabase/migrations/0001_init.sql` and click **Run**. It should say
   "Success. No rows returned". Then do the same, in order, for every other
   file in `supabase/migrations/` (`0002_activities.sql`, `0003_families.sql`,
   `0004_categories.sql`, `0005_elite_age.sql`, …).
   Each file is run **once**. When a new step arrives, run only its new file
   (see [Updating](#updating-an-existing-installation)).
3. Open **Authentication → URL Configuration** and set **Site URL** to
   `http://localhost:3000` for now. Change it to the real web address when
   the app is published. Under **Redirect URLs** add the same address followed
   by `/**` (`http://localhost:3000/**`), so that the confirmation email brings
   invited people back to their invitation.
4. Optional while testing: **Authentication → Sign In / Providers → Email**,
   turn off **Confirm email** so test accounts work without real mailboxes.
   Turn it back on before real members join.

### 2. Connection settings (stay on your computer)

1. In Supabase open **Project Settings → API** (or **Data API**).
2. Copy `env.example.json` to a new file called **`env.json`** in the same
   folder and fill in:
   - `SUPABASE_URL`: the Project URL
   - `SUPABASE_ANON_KEY`: the **anon / public** key
3. `env.json` is listed in `.gitignore`, so it will not be uploaded.
   **Never** put the `service_role` key anywhere in this project.

### 3. Flutter

In a terminal inside this folder, run these once:

```bash
flutter create --platforms=web --project-name myoclub_app .
flutter pub get
```

The first command adds the `web/` folder (icons, manifest) and doesn't
touch the existing code.

## Run the app

```bash
flutter run -d chrome --web-port 3000 --dart-define-from-file=env.json
```

Run the automated tests with `flutter test`.

## Create your club (first time only)

1. In Supabase open **Authentication → Users → Add user → Create new user**,
   enter your email and a password and keep **Auto Confirm User** on. (The app
   itself only offers sign-up to people who open a personal link.)
2. In Supabase **SQL Editor**, make yourself the platform owner, using your
   own email:

   ```sql
   insert into public.platform_admins (account_id)
   select id from auth.users where email = 'YOUR-EMAIL@example.com';
   ```

3. Sign in to the app. **Create a new club** appears. Create your club, and you
   become its admin.
4. Open the club → **Manage** and add the families (see below). To have your
   own profile, add yourself too, create your link and open it while signed in.

## Activities

- Admins tap **New activity** on the Activities tab. Set the dates,
  deadlines, maximum participants, costs and the registration form.
- Save it as **Draft** while you prepare it (members can't see it), then
  set the status to **Open for registration**.
- For a competition, choose **Kind of race** and **Format**: this fills in the
  FISO categories, and you can add or remove single ones (e.g. the colour
  courses). Athletes can then register only in a category allowed for their sex
  and age, with their age category proposed first. Without a category list any
  text is accepted.
- Form questions can have a **default answer**, can be **required**, can be
  **counted in the summary**, and can be shown **only if** an earlier
  yes/no or single-choice question has a given answer.
- Members open the activity and tap **Register** next to each athlete in
  their family. Before *Free cancellation until* a cancellation is free.
  After it, the registration is marked *cancelled late* and will be charged
  (from step 3).
- Admins see everyone's answers and the summary with the **list** icon at
  the top of the activity.

### Import races from FISO

1. On [fiso.it/gare](https://www.fiso.it/gare) filter by C-O, 3° and 4° livello
   and the year, tap **Applica**, then **Scarica in formato csv**.
2. In the app, admins open **Activities → Import FISO calendar** and choose the
   file. Only C-O races of level 3 and above are listed.
3. Check the list and create the drafts. Races already imported are skipped,
   and the app says so if FISO has changed their date. Cancelled races and rows
   without a FISO number can't be imported.
4. In each draft set the start time (9:00 is a placeholder) and the costs, then
   set the status to **Open for registration**.

Keep downloaded files in `exports/`, which is not uploaded to GitHub.

### Default dates

New competitions, created or imported, get these dates. Admins can change them.

| | Race 10 or more days away | Race less than 10 days away |
|---|---|---|
| Registration opens | One month before, or right away if that has passed | Right away |
| Registration closes | 9 days before, 23:59 | The day before, 23:59 |
| Free cancellation until | Same as closing | Same as closing |

The 9 days leave the club time to send its entries: in the 2026 rules, FISO
closes level 3 races on the Sunday before the race weekend at 23:59. While the
competition is a draft, dates you haven't changed follow the start date. Other
types of activity have no default dates yet.

### Category rules

The rules are in the `category_rules` table (`0004_categories.sql`) and the
`category_options` function (latest version in `0005_elite_age.sql`). The lists
per race are in `standardCategories` in `lib/data/activity_models.dart`.
Sources: FISO Regolamento Gare CO 2026 and Regolamento Tecnico Federale,
art. 6.2.1.

- A profile needs **sex** and **birth year**. Without them only open courses can
  be chosen.
- The age is the one reached in the year of the race.
- Juniors may go up at most 2 degrees of difficulty (M12 → M14, M16). M/W 10
  stay in their own category when the race offers it.
- Masters may choose any younger master category (M70 → M65 … M35). This is
  wider than the letter of art. 6.2.1, which asks for a harder course.
- Ages 21-34 choose Elite, A, B or C.
- Women may also choose men's categories by the same rules.
- Elite is open from 17 years (M/W 18) up. The requirement of more than 40
  Lista Base points from 2027 is **not** checked.

## Families

Admins create everyone; members don't create profiles.

1. **Manage → New family**, then **Add parent** and **Add child**. A single
   adult is a family of one. For a parent who doesn't compete, turn off
   **Takes part in activities**.
2. Tap the **link** icon next to a person, copy the link and send it to them
   (WhatsApp, email…). It works once, for 14 days. Creating a new link cancels
   the previous one.
3. The person opens the link, creates an account (or signs in) and confirms.

Good to know:

- Links use the address the app is running at. A link made on
  `http://localhost:3000` works only on your own computer, so publish the app
  before inviting real members.
- Parents automatically see and register every child in their family, and see
  each balance and the family total. Each person belongs to one family.
- Members can change only the **SI card** number, for themselves and their
  children (Family tab → **⋮**). Everything else is changed by an admin.
- Parents can also create a child's login link: **⋮ → Give <name> a login**.
- If the wrong person used a link, open the family and tap **Disconnect
  login**, then send a new link.
- To make someone an admin, they connect first. Then use **Manage → Make
  admin**.

## Updating an existing installation

Run the files you haven't run yet, in order, then restart the app.

| File | What it adds | Afterwards |
|---|---|---|
| `0002_activities.sql` | Registration and cancellation | – |
| `0003_families.sql` | Families and personal login links | Use it together with the new app version. Existing people are grouped into families by their current parents: check them under **Manage**. Old codes stop working. |
| `0004_categories.sql` | Race categories and FISO import | Add the **sex** of every existing athlete under **Manage**. |
| `0005_elite_age.sql` | Elite only from 17 years | Registrations already made are not changed. |

## Open points

- **2027 rules:** check the categories when FISO publishes them.
- **Elite:** decide how to handle the 40 Lista Base points.
- **Regional races:** the import leaves out level 1 and 2. Piemonte, Liguria and
  Lombardia are the regions of interest.
- **Trainings and other activities:** rules for their default dates.
- **Families:** a person belongs to one family, and every parent in it sees every
  child in it. Separated parents with children from new partners don't fit yet.
- **Publishing:** the app must be online before login links work for members.

## Project layout

```
supabase/migrations/   database tables, security rules, server functions
lib/main.dart          app start
lib/config.dart        reads SUPABASE_URL / SUPABASE_ANON_KEY
lib/data/              models and all database calls
                       (activity_* = activities, forms, registrations;
                       fiso_calendar = reads the FISO csv)
lib/screens/           one file per screen
lib/ui/                dialogs, error messages, dates, formatting
test/                  automated tests
```

## Security notes

- All permissions are enforced by the database (row-level security), not by
  the app. Each club sees only its own data, and members see only the
  athletes they manage.
- Members can add only **pending** payments or travel expenses. Only admins
  approve them or create fees, waivers and adjustments.
- Members can change only the SI card in a profile. Categories are checked by the
  database on every registration.
- A login link gives access to a profile: send it only to that person.
- Every change to registrations and the club balance is recorded in
  `audit_log`.

## Commit checklist

Before every commit in GitHub Desktop, check the list of changed files:
`env.json`, exports, and anything with real member data must **not** appear.
