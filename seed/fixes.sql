-- Seed fixes made as rows (see seed/README.md). Applied once by seed/build-seed.sh; the result is in weberp.sql.

-- 1. Prices. Every demo price ended on 2026-11-11, so GetPrice() finds none and order lines come in at 0.00.
--    9999-12-31 is what webERP's own Prices page stores when the end date is left blank ("no end date").
UPDATE prices SET enddate = '9999-12-31' WHERE enddate = '2026-11-11';
SELECT COUNT(*) AS prices, MIN(enddate) AS min_enddate, MAX(enddate) AS max_enddate FROM prices;

-- 2. No outbound call. The demo value is a date in the past, which makes webERP fetch exchange rates from
--    the internet at the first login of each day. '0' is what System Parameters stores for "Manual".
UPDATE config SET confvalue = '0' WHERE confname = 'UpdateCurrencyRatesDaily';
SELECT confname, confvalue FROM config WHERE confname = 'UpdateCurrencyRatesDaily';
