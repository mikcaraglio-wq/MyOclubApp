# MyOclub

An app for orienteering clubs: activities, registrations, family accounts and
the club balance. It's built with Flutter (installable web app) and Supabase.

| Club calendar | Activity and registration | Trip with several races |
|:---:|:---:|:---:|
| <img src="docs/images/1.png" width="250" alt="List of the club's activities, with dates, places and number of registrations"> | <img src="docs/images/activity.png" width="250" alt="A race with its deadlines, the registration and who's coming"> | <img src="docs/images/5.png" width="250" alt="Editing a trip: registration dates, travel and accommodation questions, races"> |

*Screenshots of the admin view; the athletes' names are placeholders.*

**Status: step 4 of 5 (reports done), first test with a few club members.**
- Step 1: login, clubs, families and profiles created by the admin, personal
  login links, athlete profiles (address, phone, email, membership) with their balance.
- Step 2: activities with a custom registration form (defaults, conditional
  questions, summary counts), registration and cancellation with deadlines
  and capacity, "who's coming", admin list of registrations with a summary.
  Competitions have FISO categories that depend on sex and age, default
  registration dates, and an import from the FISO calendar. **Trips** group
  several races of one journey. Admins can register anyone in the club.
- Step 3: payments and the club balance, worked out from the real totals
  after the activity: budgets with entry fees, shared travel and accommodation
  costs, cars, late-cancellation charges and waivers; closing a budget writes
  the amounts to the balance; "I've paid" and travel expenses with admin
  approval; printable budget. The app asks for no expected costs in advance.
- Step 4, done so far: reports as CSV (Excel) and PDF – registrations of an
  activity or trip (for the FISO entries), balances, balance entries.
- Step 4, being tested: inbox, push notifications and reminders. Standalone
  polls come later.
- Step 5: pilot with the club (started), then open to other clubs.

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
   `0004_categories.sql`, `0005_elite_age.sql`, `0006_registration_notes.sql`, `0007_senior_open.sql`, `0008_training_categories.sql`, `0009_trips.sql`, `0010_deletions.sql`, `0011_budgets.sql`, `0012_budget_close_payments.sql`, `0013_athlete_address.sql`, `0014_athlete_contacts.sql`, `0015_athlete_membership.sql`, `0016_race_category_members.sql`, `0017_member_view.sql`, `0018_travel_questions.sql`, `0019_coming_along.sql`, `0020_family_partners.sql`, `0021_events.sql`, `0022_notifications.sql`, `0023_no_club_deletion.sql`, `0024_budget_race_fees.sql`, `0025_departure.sql`, `0026_club_waiver.sql`, `0027_car_fuel.sql`, `0028_budget_blocks.sql`, `0029_waiver_editable.sql`, `0030_club_language.sql`, …).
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

## Publish the app (GitHub Pages)

Members need the app online: login links use the address the app runs at.
The workflow `.github/workflows/publish-web.yml` runs the tests, builds the app
and publishes it at `https://<github-user>.github.io/MyOclubApp/` on every push
to `main`. If a test fails, nothing is published.

One-time setup:

1. On GitHub: **Settings → Secrets and variables → Actions → Variables → New
   repository variable**: add `SUPABASE_URL` and `SUPABASE_ANON_KEY` with the
   same values as in `env.json` (the public anon key only, never service_role).
2. **Settings → Pages → Build and deployment → Source: GitHub Actions**.
3. Push to `main` (or **Actions → Publish web app → Run workflow**). The
   address appears in the run and under Settings → Pages.
4. In Supabase, **Authentication → URL Configuration**: set **Site URL** to the
   published address and add it to **Redirect URLs** followed by `/**`. Keep
   the `http://localhost:3000/**` entry for working on your computer.
5. Set up the [emails](#emails). Until then turn off **Confirm email** for a
   small test.

Make login links from the published app, not from localhost.

## Emails

Supabase sends the emails (password reset, sign-up confirmation), but its
built-in sender only reaches members of your Supabase team, 2 per hour. To
reach the club members, connect a mailbox:

1. Use a Gmail account of the club. Turn on **2-Step Verification**, then create
   an app password at <https://myaccount.google.com/apppasswords>. Any other
   SMTP service (e.g. Brevo, Resend) works too.
2. In Supabase open **Authentication → Emails → SMTP Settings**, turn on custom
   SMTP and fill in: sender email = the Gmail address, sender name = `MyOclub`,
   host `smtp.gmail.com`, port `465`, username = the Gmail address, password =
   the app password. It is stored only in Supabase, never in this repository.
3. Under **Authentication → Emails → Templates → Reset password** set the
   subject to `MyOclub: your password code` and the body to:

   ```html
   <h2>New password</h2>
   <p>Enter this code in the app to choose a new password:</p>
   <p style="font-size:28px"><strong>{{ .Token }}</strong></p>
   <p>If you did not ask for it, ignore this email.</p>
   ```

   The app asks for this code. The default template has only a link, which does
   not work with the app.
4. Test it: **Forgot password?** on the sign-in page, with an email that has a
   login and is not in your Supabase team.
5. Turn **Confirm email** back on (**Authentication → Sign In / Providers →
   Email**).

With its own SMTP the project may send 30 emails per hour at first; raise it
under **Authentication → Rate Limits** if needed.

## Push notifications

Without this setup the messages only appear in the app, behind the bell. With
it they also reach phones and computers while the app is closed. No Firebase
account is needed. Do it after running `0022_notifications.sql`.

1. In a terminal make the key pair and a password. Keep the output in a
   password manager; the private key and the password never go in this repository.

   ```bash
   npx web-push generate-vapid-keys
   openssl rand -hex 32
   ```

2. In Supabase open **Edge Functions → Deploy a new function → Via Editor**.
   Name it `send-push`, replace the code with the whole content of
   `supabase/functions/send-push/index.ts` and deploy it.
3. In the settings of the function turn off the **JWT verification**: the
   function checks its own password instead.
4. Under **Edge Functions → Secrets** add:
   - `PUSH_SECRET`: the password of step 1
   - `VAPID_PUBLIC_KEY` and `VAPID_PRIVATE_KEY`: the two keys
   - `VAPID_SUBJECT`: the address of the published app (`https://…`)
5. In the **SQL Editor** tell the database where the function is, with your
   project's address and the same password. Run it once and don't save the query:

   ```sql
   select vault.create_secret('https://YOUR-PROJECT-REF.supabase.co/functions/v1/send-push', 'push_function_url');
   select vault.create_secret('THE-PASSWORD-OF-STEP-1', 'push_secret');
   ```

6. Give the app the **public** key: `VAPID_PUBLIC_KEY` in `env.json`, and on
   GitHub as an Actions variable next to `SUPABASE_URL`. Then publish again.
7. Turn them on on your own phone and try: see
   [Turn on notifications on a phone](#turn-on-notifications-on-a-phone).

To test, publish an activity: the notification arrives within seconds. If not,
look at the function's **Logs**, and at the answers it gave to the database:
`select status_code, content, error_msg from net._http_response order by created desc limit 5;`

Openings and reminders are checked every hour from 8:00 to 20:00, Italian time.

Making a new key pair later means that everyone has to switch notifications on
again.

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

3. Sign in to the app. **Create a new club** appears. Enter the name and the
   [language](#languages) of your club, and you become its admin.
4. Open the club → **Manage** and add the families (see below). To have your
   own profile, add yourself too, create your link and open it while signed in.

## Languages

The app is in English, Italian and German. Each club has one language, chosen
when it is created; an admin changes it under **Manage → Club → Language of the
club**. Everyone in the club sees the app, reports, PDFs and new notifications
in it. Other members see the change the next time they open the club.

- Before a club is open (sign-in, invitation), the app uses the last language
  used on that device, or else the language of the browser.
- What people type (titles, notes, questions) and the names of the FISO
  categories are not translated. Messages already sent keep their language.
- The emails sent by Supabase have one template for all clubs.

For who changes the code: every text is written in English as `tr('Save')`, with
values as `tr('Cancel {0}?', [name])`. The translations are in
`lib/l10n/it.dart` and `lib/l10n/de.dart`, with the English text as key. To
correct a wording, change only the text on the right. `flutter test` fails when
a text, or an error message of the database, has no translation. The texts of
the notifications are in `0030_club_language.sql`; change them with a new
migration.

## Activities

- Admins tap **New activity** on the Activities tab. Set the dates,
  deadlines, maximum participants and the registration form. There are no
  costs to enter: the budget is worked out afterwards (see Budget).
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
- Two switches add the **travel** and **accommodation** questions to the
  registration (see [below](#travel-and-accommodation-questions)).
- Members open the activity and tap **Register** next to each athlete in
  their family. **Just coming along** registers someone who doesn't take part
  (e.g. a parent who drives): no category, SI card or entry fee, and they don't
  count towards the maximum participants. The travel and accommodation questions
  and the form questions are asked as usual. It is preselected for people who
  don't take part in activities. Before *Free cancellation until* a cancellation is free.
  After it, the registration is marked *cancelled late* and will be charged
  (see Budget).
- **Events** are social occasions: people only answer **Taking part?** yes or
  no, for each person of the family, plus the notes, your own questions and, if
  switched on, travel and accommodation. There is no category, SI card or "just
  coming along". A "no" is saved too: admins find it under **Registrations →
  Show not taking part**. From "yes" to "no" counts as a cancellation.
- Admins see everyone's answers and the summary with the **list** icon at
  the top of the activity. With **Register someone else** they register anyone
  in the club, e.g. a member without the app. People from outside the club are
  first added under **Manage** (for example in a family called "Ospiti").

### Notifications and reminders

The bell at the top opens the messages, kept for six months.

| Message | Who gets it | When |
|---|---|---|
| Registration open, with its last day | Everyone in the club (*) | When registration opens: at once if you publish an activity that is already open, otherwise on its opening date (from 8:00) |
| Registration closes tomorrow | Families with no answer yet (*) | The day before, at 8:00; not on the day registration opened. Can be switched off per activity or trip |
| Amount to pay, or credit | The parents, one total per family | When the budget is closed |

(*) Each person can switch these off with **Activities**. Drafts, like imported
FISO races, are not announced until you open them. A trip is announced when it
has a race. A child with a login gets no messages about money when a parent has
a login.

### Turn on notifications on a phone

Each person does this once on every phone or computer they use. The names of the
menus can differ a little by brand and version.

**Android (Chrome or Samsung Internet)**

1. Open the address of the app in the browser, not in a private tab and not
   inside WhatsApp or Gmail, and sign in.
2. Recommended: install the app. In Chrome: **⋮ → Add to Home screen → Install**.
   In Samsung Internet: **menu → Add page to → Home screen**. Then open it from
   the new icon.
3. Tap the **bell** at the top and switch on **Notifications on this device**.
4. When the phone asks, tap **Allow**. Wait without leaving the page: the first
   time it can take up to a minute.

**iPhone and iPad (iOS 16.4 or later)**

Notifications work only from the icon on the Home Screen, not in a Safari tab.

1. Open the address of the app in **Safari**.
2. Tap **Share** (the square with the arrow) **→ Add to Home Screen → Add**.
3. Open **MyOclub** from the new icon and sign in again if asked.
4. Tap the **bell** and switch on **Notifications on this device**.
5. Tap **Allow**.

**If it doesn't work**

| What you see | What to do |
|---|---|
| The switch goes back to off, or "Notifications are blocked" (Android) | Allow notifications in two places. For the browser, and for MyOclub if it is listed: phone **Settings → Apps → (Chrome, Samsung Internet or MyOclub) → Notifications**. For the site: in Chrome tap the icon left of the address **→ Permissions → Notifications**; in Samsung Internet look for the app's address in the list of sites under the browser's notification settings. Then close the app, open it and try again. |
| "Notifications are blocked" (iPhone) | **Settings → Notifications → MyOclub → Allow Notifications**. |
| "Get notifications on this iPhone or iPad" | The app is open in the browser: open it from the Home Screen icon. |
| The switch stays grey | Wait a minute, check the connection, then close and reopen the app. |
| It still fails in Samsung Internet | Open the app in Chrome and install it from there. Remove the icon made by the other browser. |
| Every notification arrives twice | They are on in two browsers of the same phone: switch them off in one. |

Signing out stops the notifications on that device; they start again at the next
sign-in. To stop them for good, switch off **Notifications on this device**. The
messages always stay behind the bell.

### Trips

A trip groups the races of one journey, e.g. the first and second Coppa Italia
of a weekend: one object for the budget, while each race keeps its own date and
categories.

- Admins tap **New activity → Trip**, then **Add existing** (e.g. imported FISO
  races) or **New race**. A race belongs to at most one trip.
- The trip's **status** is also the status of its races. **Registration opens**
  as soon as the trip is published, unless you set a date. **Registration
  closes** automatically by the competition rule applied to the **first race**
  (see Default dates), unless you set a date. The races' own registration dates
  are ignored.
- People register **once for the trip**: the travel and accommodation questions
  (below), the races they run (club athletes choose a category for each), the notes. Someone
  who doesn't run (a parent, a driver) registers with no races. Changes are
  possible until registration closes; a race dropped or a trip cancelled after
  that counts as a late cancellation.
- **Who's coming** shows each person's races, categories and public note. Only
  admins see who travels and stays with the club, the cars (and the Direttivo note), with
  totals per race and category.
- Deleting a trip deletes its registrations; the races stay as single
  competitions.

### Travel and accommodation questions

The admin decides for each trip and each single activity, with two switches
under *Registration* (trips) or *Registration form* (activities):

| | Default: yes | Default: no |
|---|---|---|
| **Add questions about travel?** | Trips, competitions, camps | Trainings, events, other |
| **Add questions about accommodation?** | Trips, camps | Competitions, trainings, events, other |

Members are then asked:

- **Travelling with the club?** (yes unless changed)
  - if yes, in trips and activities other than trainings and events:
    **Where do you leave from?** Cuneo/Borgo, Torino or Other. The app proposes it
    from the postcode in the person's address: 12010–12100 Cuneo/Borgo,
    10010–10156 Torino, anything else (or no address) Other
  - if yes, adults of the family only: **Can you put your car?** (no unless changed)
    - if yes: **How many places on your car (including you)?**
- **Accommodation with the club?** (yes unless changed)

The answers fill in the default values of the [budget](#budget-admins), where
admins can still change them. Admins also see them, with totals, under
**Who's coming** (trips) or **Registrations** (activities) and in the reports.
The races of a trip don't ask: the trip does. If you switch a question on after
people have registered, they count as "no" until they edit their registration.

### Import races from FISO

1. On [fiso.it/gare](https://www.fiso.it/gare) filter by C-O, the year and the
   levels you want (e.g. 3° and 4° livello; or 1° and 2° livello with your
   region), tap **Applica**, then **Scarica in formato csv**.
2. In the app, admins open **Activities → Import FISO calendar** and choose the
   file. Every C-O race in it is listed, with its level. To add races with
   other filters, download another file and import it as well.
3. Check the list and create the drafts. Races already imported are skipped,
   and the app says so if FISO has changed their date. Cancelled races and rows
   without a FISO number can't be imported.
4. In each draft set the start time (9:00 is a placeholder), then set the
   status to **Open for registration**, or group the races in a trip.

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
activity is a draft, dates you haven't changed follow the start date.

**Trainings** are kept simple: a new training starts at 18:00 and ends 90
minutes later (the end follows the start until you change it). Registration is
open as soon as the training is published (no opening date) and closes by
default at 23:59 the day before. There
is no cancellation deadline, so cancelling is always free until registration
closes. A training offers one set of categories, which every
club athlete may choose whatever their sex and age: **level** (Esperto, Intermedio, Principianti),
**course** (Lungo difficile, Lungo facile, Corto difficile, Corto facile) or the
**colours** of the national races (Nero to Bianco). New trainings start with the
level set; single categories can be left out. A more elaborate training
(deadlines, programme) is created as a **camp**. Camps, events and other activities have no default dates yet.

### Category rules

Only club athletes (competitive and non-competitive, see **Membership** in the
profile) have a category. People with membership **Other** register without one,
in every activity, and their default entry fee is 0: enter the real one in the
budget.

The rules are in the `category_rules` table (`0004_categories.sql`) and the
`category_options` function (latest version in `0007_senior_open.sql`). The lists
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
- From 17 years (M/W 18) up, everyone may also choose Elite, A, B or C:
  juniors and masters as well as ages 21-34. Their own age category is still
  the one proposed.
- Women may also choose men's categories by the same rules.
- For Elite, the requirement of more than 40
  Lista Base points from 2027 is **not** checked.

## Budget (admins)

Every trip, and every activity that is not in a trip, has a **budget** page:
the **€** icon at the top. It works out what each person owes the club, from
the real costs entered afterwards.

**People** – everyone registered, also late cancellations (the club still pays
their entry fees). An empty field uses the default shown in grey.

The columns are in blocks, separated by a line: entry, travel, accommodation,
your own blocks, total.

| Column | Default | |
|---|---|---|
| Class | from the registrations. Trips have one column per race; "–" = no class, or not taking part | |
| Due: entry fee | the FISO fee (below). Trips have one column per race; "–" = not entered in that race | you can type a fee there too, e.g. for an entry on the spot |
| Owed: waiver | the **waiver from the club** (below) if they have the right, else 0 | can be changed for one person |
| Leaves from | from the registration, otherwise from the postcode of their address | people are grouped and coloured by it; those not travelling with the club (travel 0 and no car) are at the end, without colour. Not in trainings and events |
| Travel 0–1, Accom. 0–1 | 1 if they said yes at registration, else 0 | e.g. 0.5 for half the trip, or a baby |
| Car | their answer to "Can you put your car?" | |
| Due: travel | cost of the cars leaving from the same place × their travel share ÷ sum of the travel shares of that place | in trainings and events: all cars, everyone |
| Owed: car | the cost of their car, if it drove athletes | |
| Due: accom. | total of all accommodations × their share ÷ sum of shares | |
| Owed: accom. | the accommodations they paid (see below) | |
| Total | due − owed: **red** = owes the club, **green** = the club owes them | |

**Add block** adds another cost, e.g. a dinner (at most 10), with three columns:
**Owed** = what the person paid for it, **Weight 0–1** (1 unless changed, 0 for
late cancellations) and **Due** = everything paid for it, by the people and the
club, × their weight ÷ sum of weights. The **⋮** in its heading renames or removes
it. The blocks replace the old columns "Due: other" and "Owed: other", which
still appear in budgets that used them.

**Club** – the brown row: what the club paid (entry fees, accommodations not paid
by a person, and its part of each block, typed there), what comes back from the
people, and the cost left to the club. That cost is the waivers; a warning
appears if it also includes costs nobody shares. All expenses = what the people
pay in the end + the cost for the club.

**Waiver from the club** – one amount, given once per budget to each person with the
**Right for club waiver at competitions** in their profile. By default juniors
(M/W20 or younger in the year of the trip or activity) have it; an admin can
switch it on or off for anyone under **Manage** → person. Only admins see it.
A new amount starts the whole waiver column again: waivers typed there are lost.

**Cars** – km × € per km (default 0.04, without fuel) + fuel + highway + other, for each person whose
car drove athletes. **Accommodation** – one line per place, with its total
cost and who paid it: the club, or anyone with a profile. Someone who is not
registered then gets a row in the people table.

Default entry fee per race, from the FISO *Regolamento Gare 2026 CO*: **level 3**
€ 7 for M/W10–16 and the white and yellow courses, € 15 for every other
category. Levels 1–2 (at most € 10, set by the region), level 4 (agreed with
FISO race by race) and races without a level: **0**, enter the real fee. Imported
races get their level from the FISO file; others can set it under Edit activity.
Travel, accommodation and car start at 0 / no when the registration didn't ask
about them.

### Draft, closing and PDF

A budget is a **draft** while you fill it in: changes are kept only
after **Save changes**, in the bar at the bottom, and nobody else sees it. The **PDF** icon downloads the budget
tables as a PDF file, at any stage.

**Close budget** writes each person's total to their club balance (amounts of
0 are skipped) and makes the budget read-only. **Reopen** takes those amounts
off the balances again, so you can correct the budget and close it once more.
Payments already made are kept.

### What members see and how they pay

Once the budget is closed, the trip or activity page shows the family
**To pay** or **Credit** for each person, with how it was made up. In the
**Family** tab each person's balance adds up every closed budget. A member can:

- pay (bank transfer, cash…) and press **I've paid**: the payment is *pending*
  until an admin approves it;
- or do nothing: the amount stays on the balance as a debit (or credit) and is
  settled with the next trips.

Admins find the pending payments at the top of **Manage** (✓ approve, ✕
reject). **Record a payment** adds a payment received directly, approved at
once.

## Reports (admins)

Every report can be downloaded as **CSV** (opens directly in Excel: `;`
between columns, `,` for decimals) and most also as a
**PDF** file. On a phone the file goes to the Downloads folder.

| Report | Where | What it contains |
|---|---|---|
| Registrations | Activity → **Registrations** (list icon) → download icon | Everyone registered (not the cancelled ones), by category: surname, name, year, sex, FISO card, SI card, category (or "Just coming along"), travel and accommodation, notes and the form's answers. Use it for the club's FISO entries. |
| Trip | Trip → download icon | One line per person, one column per race with their category, travel and accommodation with the club, notes. |
| Balances | **Manage → Reports → Balances** | Everyone's balance family by family, and what is waiting for approval. |
| Balance entries | **Manage → Reports → Balance entries** | Every fee, payment and expense of the club (CSV only), to filter in Excel. |

Reports are made at the moment you tap, from the current data.

## View as a member (admins)

The **eye** icon at the top shows the app as a normal member sees it, with your
own family: no Manage tab, no drafts, no Direttivo notes. The database itself
stops treating you as an admin, so what you see is what members get. **Back to
admin** ends it; so does reloading the page or signing out. It is not a
simulation: registrations and payments made there are real.

## Deleting (admins)

Every delete asks for confirmation and cannot be undone.

| What | Where | What happens |
|---|---|---|
| Activity | Edit activity → bin icon | Deleted with its registrations and answers. |
| Trip | Edit trip → bin icon | Its registrations are deleted; the races stay as single competitions. |
| Person | Manage → family → person → bin icon | Deleted with their registrations; a connected login loses access. Refused if the person has entries in the club balance. |
| Family | Manage → family → bin icon | Only when it is empty. |
| Login | Manage → Connected logins → ⋮ → Remove from the club | Leaves the club and loses access; the profiles stay. You can't remove yourself, so the club always keeps an admin. |
| Club | Not in the app: only the developers, in the Supabase SQL Editor (below) | Everything in the club is deleted. |

**Deleting a club (developers only).** In the Supabase SQL Editor, first look at
the clubs and copy the `id` of the right one, then delete it. Everything in it
goes too: people, families, activities, trips, registrations and balance. The
logins stay (**Authentication → Users**). It cannot be undone: export the
balances first.

```sql
select id, name, created_at from clubs;
delete from clubs where id = 'THE-CLUB-ID';
```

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
- Parents automatically see and register everyone in their family: the children
  and the other parent. They can also report payments for them, and see
  each balance and the family total. Each person belongs to one family.
- Members can change only the **SI card** number, for themselves and their
  family (Family tab → **⋮**). Everything else is changed by an admin.
- Admins can change every field of anyone's profile, before or after their
  login is connected: **Manage → Find a person** (search by name), or
  Manage → the family → tap the person. For their own family also **Family
  tab → ⋮ → Edit profile**.
- Parents can also create a child's login link: **⋮ → Give <name> a login**.
  The other parent's link is made by an admin.
- To move someone to another family, open their family and tap the **move**
  icon next to them: search the family (or someone in it), or create a new
  one. Parents' access to the children follows automatically. If the old
  family is left empty, the app offers to delete it.
- If the wrong person used a link, open the family and tap **Disconnect
  login**, then send a new link.
- To make someone an admin, they connect first. Then use **Manage → Make
  admin**.
- To rename the club, an admin uses **Manage → Club** and taps the name.

## Updating an existing installation

Run the files you haven't run yet, in order, then restart the app.

| File | What it adds | Afterwards |
|---|---|---|
| `0002_activities.sql` | Registration and cancellation | – |
| `0003_families.sql` | Families and personal login links | Use it together with the new app version. Existing people are grouped into families by their current parents: check them under **Manage**. Old codes stop working. |
| `0004_categories.sql` | Race categories and FISO import | Add the **sex** of every existing athlete under **Manage**. |
| `0005_elite_age.sql` | Elite only from 17 years | Registrations already made are not changed. |
| `0006_registration_notes.sql` | A public note and a Direttivo-only note on each registration, shown under "Who's coming" | Use it together with the new app version. Notes already written become visible to everyone. |
| `0007_senior_open.sql` | A, B and C also for juniors from M/W 18 and masters | Registrations already made are not changed. |
| `0008_training_categories.sql` | Category sets for trainings | – |
| `0009_trips.sql` | Trips; expected costs removed | Use it together with the new app version. The expected costs already entered are deleted. |
| `0010_deletions.sql` | Admins delete people, logins and the club | Use it together with the new app version. |
| `0011_budgets.sql` | Budgets; car question in trips; FISO level of races | Use it together with the new app version. Set the **FISO level** of races imported before (Edit activity). |
| `0012_budget_close_payments.sql` | Closing budgets, club balances and payments | Use it together with the new app version. Run `flutter pub get`. |
| `0013_athlete_address.sql` | Home address on a person's profile (admins and family only) | Use it together with the new app version. |
| `0014_athlete_contacts.sql` | Phone and email on a person's profile (admins and family only; not the login email) | Use it together with the new app version. |
| `0015_athlete_membership.sql` | Membership on a person's profile: competitive club athlete, non-competitive club athlete or other. Everyone already in the app becomes competitive | Run it before using the new app version. |
| `0016_race_category_members.sql` | In a race only club athletes have a category; membership *Other* registers without one | Run it before using the new app version. |
| `0017_member_view.sql` | "View as a member" for admins | Without it the member view doesn't start. |
| `0018_travel_questions.sql` | Travel and accommodation questions chosen by the admin, places in the car | Run it before using the new app version. Drafts get the default of their type; activities already published don't ask until you switch it on (Edit activity). |
| `0019_coming_along.sql` | "Just coming along" in single activities; membership *Other* has no category in any activity | Run it before using the new app version. |
| `0020_family_partners.sql` | Parents of a family see each other in the Family tab, register each other and report each other's payments | Existing families are updated at once. |
| `0021_events.sql` | Events ask only "Taking part?" yes or no | Run it before using the new app version. Categories already entered for events are removed. |
| `0022_notifications.sql` | Inbox, push notifications, registration reminders | Run it before using the new app version. Activities already open are not announced again. Then set up [push](#push-notifications). |
| `0023_no_club_deletion.sql` | Admins can no longer delete the club | – |
| `0024_budget_race_fees.sql` | One entry fee per race in the budget of a trip | Run it before using the new app version. Fees already typed for a trip are split evenly among the person's races (the total stays the same): check them in budgets that are still drafts. |
| `0025_departure.sql` | Where people leave from; car costs shared by place in the budget | Run it before using the new app version. Draft budgets are worked out again by place; budgets already closed don't change unless you reopen them. |
| `0026_club_waiver.sql` | Right for the club waiver in the profile (admins only); waiver from the club in the budget | Run it before using the new app version. Closed budgets keep their waivers. |
| `0027_car_fuel.sql` | Fuel of each car in the budget; default € 0.04 per km | Run it before using the new app version. In draft budgets, cars that already have km keep € 0.21: check them. |
| `0028_budget_blocks.sql` | Who paid for an accommodation, blocks of other costs and the club's row in the budget | Run it before using the new app version. |
| `0029_waiver_editable.sql` | The waiver of each person can be changed in the budget | Run it before using the new app version. |
| `0030_club_language.sql` | Language of each club: English, Italian or German | Run it before using the new app version: without it the app cannot open the clubs. Existing clubs start in English: change it under **Manage → Club**. |

## Open points

- **2027 rules:** check the categories when FISO publishes them.
- **Elite:** decide how to handle the 40 Lista Base points.
- **Emails:** set up SMTP and the reset template in Supabase (see
  [Emails](#emails)) and turn **Confirm email** back on before
  the pilot.
- **Make admin in advance:** today a person can be made admin only after their
  login is connected.
- **Icons per club:** the app icon is the Oricuneo logo for every club; when
  other clubs join, a neutral icon plus each club's logo inside the app.
- **Camps, events and other activities:** rules for their default dates.
- **Families:** a person belongs to one family, and every parent in it sees every
  child in it. Separated parents with children from new partners don't fit yet.
- **2027 entry fees:** check them when FISO publishes the 2027 rules.
- **Notifications by email** for people without push: not done; they see the
  messages when they open the app.
- **Trips:** questions of their own (like the activity form) are not possible
  yet; the races' own form questions are not asked in a trip.

## Project layout

```
supabase/migrations/   database tables, security rules, server functions
lib/main.dart          app start
lib/config.dart        reads SUPABASE_URL / SUPABASE_ANON_KEY
lib/data/              models and all database calls
                       (activity_* = activities, forms, registrations;
                       trip_models = trips; travel_models = travel and
                       accommodation questions; fiso_calendar = reads the FISO csv;
                       pdf = writes the PDF files)
lib/l10n/              languages: tr() and the Italian and German texts
lib/screens/           one file per screen
                       (reports = what each CSV/PDF report contains)
lib/ui/                dialogs, error messages, dates, formatting,
                       report_export = CSV and PDF download
test/                  automated tests
web/                   app name, icons (web/icons) and install settings
.github/workflows/     publish-web.yml: tests, builds and publishes on GitHub Pages
supabase/private/      one-off scripts with real member data: git-ignored,
                       never commit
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
