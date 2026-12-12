# weberp-target/env

Runs **webERP v5.0.1** (PHP 8.3 on Apache, MariaDB 11.4) locally in containers, seeded and on a **fixed
clock**, so a browser test can enter an order, invoice it, and find the same rows in the database every day.
Local only. All data is demo data; every password below is a throwaway.

| | |
|---|---|
| webERP | http://127.0.0.1:18490/ — company `weberp`, user `admin`, password `weberp-admin1` |
| Database | `tools/q.sh "SELECT ..."`, or `127.0.0.1:18491`, read-only user `weberp_ro` / `weberp-ro`, database `weberp` |
| Mail catcher | http://127.0.0.1:18492/ (Mailpit UI and `/api/v1/messages`) |
| Fixed date and time | **Wednesday 9 December 2026, 10:00:00** (UTC; webERP's zone is Europe/London, the same in December) |

## Commands

```sh
./start.sh            # from nothing to a usable login; loads the seed if the database is empty; runs the smoke check
scripts/reset.sh      # back to the seeded state, about 2 seconds; use between test runs
./stop.sh             # stop, keep the data (docker compose down -v wipes it; the next start seeds again)
tools/q.sh "SELECT typeno FROM systypes WHERE typeid = 10"     # read-only query, tab-separated
tools/invoice-rows.sh 1                                       # every row invoice 1 wrote
tools/proof.sh        # cold start, walk, reset, walk again, compare (output in evidence/proof.txt)
```

Measured on this machine (Apple silicon, images already built): cold start 12 to 22 s, reset 2.2 to 3.2 s.

## What runs

| Container | Image | Notes |
|---|---|---|
| `weberp-target-web` | `webdevops/php-apache:8.3` + libfaketime + Mailpit's `sendmail` (`web/Dockerfile`) | `../legacy` is mounted read-only at `/legacy` and copied to `/app` inside the container at start; `seed/config.php` and `seed/companies/weberp/` are laid on top. Nothing is ever written to `legacy/`. |
| `weberp-target-db` | `mariadb:11.4`, unchanged | Data in the volume `weberp-target_dbdata`. Users: `weberp` / `weberp-pw` (the application), `weberp_ro` / `weberp-ro` (SELECT only), `root` / `weberp-root`. |
| `weberp-target-mail` | `axllent/mailpit:v1.29` | PHP `mail()` (webERP's default route) is delivered here. |

There is no web installer step at run time. `scripts/reset.sh` loads `seed/weberp.sql` (which begins with
DROP DATABASE and CREATE DATABASE), restores `config.php` and the company folder, deletes PHP's session files,
restarts php-fpm and empties Mailpit. How the seed was made, and the fixes in it: `seed/README.md`.

## The fixed clock

Set in one place: `WEBERP_FAKETIME` (default `2026-12-09 10:00:00`), read by `compose.yml`.
9 December 2026 is a Wednesday inside accounting period 1 (December 2026; the seed also holds period 2, January
2027). 10:00 is before webERP's dispatch cut-off (14:00), so an invoice is dated the same day. The seed was
installed under this clock; choosing another date needs a new seed (`seed/build-seed.sh`).

- **PHP: libfaketime**, preloaded into php-fpm only (`web/20-faketime.sh`), with
  `FAKETIME="@2026-12-09 10:00:00 i0.0000001"`. The clock starts at the fixed instant whenever php-fpm starts
  (container start and every reset) and then moves by a tenth of a microsecond per clock read, never with real
  time. One whole order-and-invoice walk moves it by about 0.1 ms, so it takes thousands of walks without a
  reset to reach 10:00:01. A fully frozen clock cannot be used: PHP's `uniqid()`, which webERP calls for every
  form, loops until the microsecond changes, and the login page hangs.
- **MariaDB: `--init-connect=SET timestamp=…`** (`compose.yml`). Every session of a user without SUPER (the
  application and the read-only user) starts with its clock frozen at the fixed instant: `NOW()`,
  `CURRENT_DATE`, `SYSDATE()` and column defaults all return it. `root` is exempt and sees the real clock;
  only reset and the seed scripts use root. libfaketime was tried in the database container first and
  dropped: under a frozen clock `mariadbd` spins and the container never becomes healthy.

Check: `docker exec weberp-target-web phpdate` and `tools/q.sh "SELECT NOW()"`; `scripts/smoke.sh` checks both.

## What to ignore when comparing two runs

Two walks from the seeded state leave **identical** databases except one row: `sessions.sessionid` (the
random PHP session id). Everything else matched, including `audittrail`, dates, counters and amounts
(`evidence/proof.txt`, `evidence/whole-database-run1-vs-run2.diff`).

- Skip `sessions` (and `session_data`). `audittrail` and `www_users` change on every page; they were identical
  here because the clock is fixed and the walk was the same, but a comparison of business data should skip them.
- Amounts are floating-point with mixed precision inside one invoice (2242.76 beside 151.608375;
  `salesorderdetails` stores 2091.1499999999996). Compare to the cent.
- Order and invoice numbers come from counters in `systypes`; after a reset the first order is 1 and the first
  invoice is 1.

## Mail

The order-to-invoice walk sends **no mail** (0 messages caught in both walks). The slice can still send one:
`DeliveryDetails.php` mails the factory manager when an order line is for a manufactured item with too little
stock (`AutoCreateWOs` is 1 in the demo data, and 541 of the 2,000 items are manufactured). The mail catcher
is there for that case, and so that nothing can leave the machine. webERP's mail settings are untouched
(`SmtpSetting = 0`, PHP `mail()`); the container's `/usr/sbin/sendmail` is Mailpit's.

## Browser scripts

`tools/walk.mjs` (the walk) and `tools/seed-fixes.mjs` need Node and Playwright: either `npm install` in
`tools/` (not done here: no network calls), or point at a `node_modules` folder that already has it:

```sh
export WEBERP_PLAYWRIGHT_DIR=/path/to/a/node_modules/with/playwright
scripts/reset.sh && node tools/walk.mjs evidence/mywalk
```

The walk: sign in as admin; new order for Victory Products Retail, Branch 2 (CUST007 / BR2); quick entry of
3 × FOOD-0002; the price 697.05 comes from the seeded price list, nothing is typed; place the order; confirm
dispatch and process the invoice. It saves each page's text and a screenshot, and the row changes of each step.

## GitHub Action

`action.yml` is a composite action in the same style as the earlier target's: it clones webERP's public
repository at the v5.0.1 commit, starts the containers, seeds and runs the smoke check. Outputs: `base-url`,
`mail-url`, `db-port`. **It has not been run on GitHub** (nothing was pushed). To use it, this folder must be
the root of a repository; `.github/workflows/selftest.yml` then exercises it.

A runner needs: Docker with compose (present on `ubuntu-latest`); to pull `webdevops/php-apache:8.3` (about
420 MB compressed, 1.7 GB unpacked), `mariadb:11.4` (about 100 MB, 480 MB unpacked) and `axllent/mailpit`
(14 MB); to install one apt package in the web image (the build took 15 s here); and to clone webERP (its
history is about 50 MB). Expect one to two minutes before the first test can run, nearly all of it pulling the
web image; the start itself is about 15 s. The web image was built and run here on arm64 only; the Dockerfile
finds the library by architecture, but amd64 is untested.

## Evidence

- `evidence/proof.txt`: the whole proof run (cold start, clocks, two walks, reset time, comparison, mail).
- `evidence/run1/`, `evidence/run2/`: page texts and screenshots, `order.diff`, `invoice.diff` (rows added and
  removed by each step), `invoice-rows.txt` (the 13 rows in 10 tables, read with the read-only user).
- `evidence/seed-build/`: the installer pages, the fixes as applied, and the audit trail of the page fixes.
