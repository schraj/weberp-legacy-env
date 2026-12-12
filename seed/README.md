# The seed

`weberp.sql`, `config.php` and `companies/weberp/` are what a fresh environment loads instead of running
webERP's web installer. They were produced once, on 11 December 2026, by the steps in `build-seed.sh`:

1. Empty database; webERP's own web installer run over HTTP with its demo data, chart of accounts
   `en_GB.utf8`, time zone Europe/London, database user `weberp`, admin password `weberp-admin1`.
   The install ran **under the fixed clock** (9 December 2026 10:00), so the accounting periods it created are
   December 2026 (period 1) and January 2027 (period 2).
2. The fixes below.
3. `audittrail`, `sessions` and `session_data` emptied, so the seed holds no trace of the build session
   (the audit rows of the fixes are kept in `../evidence/seed-build/audittrail-of-fixes.txt`).
4. `mariadb-dump` of the database; `config.php` and `companies/weberp/` copied out of the web container.

No webERP source file was changed. The installer's output lives only here, never in `legacy/`.

## Fixes

| # | Fix | Why | How |
|---|---|---|---|
| 1 | All 12,000 prices: end date `2026-11-11` → `9999-12-31` | Every demo price expired on 11 November 2026. `includes/GetPrice.php` only returns prices whose dates cover today, so every order line came in at 0.00. | SQL (`fixes.sql`). `9999-12-31` is what webERP's Prices page stores for a blank end date. There is one price per item and price list, so no ranges overlap. |
| 2 | Tax category 5 renamed `Freight & Shipping` → `Freight` | `includes/DefineCartClass.php` looks up a tax category named exactly "Freight" and stops with a blank page when there is none, so no order could be invoiced. | webERP's Tax Categories page, in a browser (`../tools/seed-fixes.mjs`). |
| 3 | Sales posting rule: any area, any stock category, any sales type → Sales **4000**, Discount **4110** | The demo data has no posting rules. Without one webERP posts sales to a made-up account `1`. | webERP's Sales GL Postings page, in a browser. |
| 4 | Cost-of-sales posting rule: any area, any stock category, any sales type → **5000** | As 3, for cost of sales. | webERP's COGS GL Postings page, in a browser. |
| 5 | `config.UpdateCurrencyRatesDaily` = `0` | Not a data fault: the demo value makes webERP fetch exchange rates from the internet at the first login of the day. `0` means manual. | SQL (`fixes.sql`). |

Side effect of 3 and 4, left in place as webERP made it: merely opening either posting page inserts a
catch-all rule and creates GL account `1` ("Default Sales/Discounts"). The rules were then edited to the real
accounts; account `1` remains in the chart, unused.

## Rebuilding the seed

`./build-seed.sh` wipes the environment and repeats all of the above (about a minute; needs Playwright, see
`../README.md`). Needed only for a different fixed date or a different webERP version. The demo data has no
dates relative to the install, so a rebuild at the same fixed date should give the same data; that was not
tested by building twice.
