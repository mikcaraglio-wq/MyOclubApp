# MyOclub

An app for orienteering clubs: activities, registrations, family accounts and
the club balance. It's built with Flutter (installable web app) and Supabase.

**Status: step 1 of 5.** Login, clubs, invite codes, families (parents,
children with their own login) and athlete profiles with their balance.
Activities and registrations come in step 2.

---

## One-time setup

### 1. Supabase project

1. Go to [supabase.com](https://supabase.com), sign in and create a new
   project. Choose an **EU region** (e.g. Frankfurt). Save the database
   password in a password manager. It is never needed in this repository.
2. Open **SQL Editor → New query**, paste the whole content of
   `supabase/migrations/0001_init.sql` and click **Run**. It should say
   "Success. No rows returned".
3. Open **Authentication → URL Configuration** and set **Site URL** to
   `http://localhost:3000` for now. Change it to the real web address when
   the app is published.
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

## Create your club (first time only)

1. In the app, click **New here? Create an account** and sign up.
2. In Supabase **SQL Editor**, make yourself the platform owner, using your
   own email:

   ```sql
   insert into public.platform_admins (account_id)
   select id from auth.users where email = 'YOUR-EMAIL@example.com';
   ```

3. Reload the app. **Create a new club** appears. Create your club, and you
   become its admin.
4. Open the club → **Manage** → **Member code**. Share the code with members.
   They create an account and choose **Join a club with an invite code**.

## Families

- A parent adds **Myself** (if they take part) and **My child** for each child.
- The **⋮ menu** on a child creates a one-time code:
  - **Give <name> a login**: the child creates their own account and enters
    the code under **I have a family link code**.
  - **Add another parent**: the same flow for the second parent.
- Parents see each child's balance and the family total.

## Project layout

```
supabase/migrations/   database tables, security rules, server functions
lib/main.dart          app start
lib/config.dart        reads SUPABASE_URL / SUPABASE_ANON_KEY
lib/data/              models and all database calls
lib/screens/           one file per screen
lib/ui/helpers.dart    dialogs, error messages, formatting
```

## Security notes

- All permissions are enforced by the database (row-level security), not by
  the app. Each club sees only its own data, and members see only the
  athletes they manage.
- Members can add only **pending** payments or travel expenses. Only admins
  approve them or create fees, waivers and adjustments.
- Every change to registrations and the club balance is recorded in
  `audit_log`.

## Commit checklist

Before every commit in GitHub Desktop, check the list of changed files:
`env.json`, exports, and anything with real member data must **not** appear.
