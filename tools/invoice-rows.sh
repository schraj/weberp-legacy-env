#!/usr/bin/env bash
# Print every row one sales invoice wrote, read with the read-only user:  tools/invoice-rows.sh <invoice number>
# 13 rows in 10 tables for a one-line invoice (gltrans 5 with their 5 gltotals, debtortrans, debtortranstaxes,
# stockmoves, stockmovestaxes, locstock, salesorders, salesorderdetails, salesanalysis, systypes).
set -euo pipefail
cd "$(dirname "$0")"
n="${1:?usage: tools/invoice-rows.sh <invoice number>}"
q() { echo "== $1"; ./q.sh "$2"; echo; }
q debtortrans        "SELECT * FROM debtortrans WHERE type=10 AND transno=$n"
q debtortranstaxes   "SELECT t.* FROM debtortranstaxes t JOIN debtortrans d ON d.id=t.debtortransid WHERE d.type=10 AND d.transno=$n ORDER BY t.taxauthid"
q gltrans            "SELECT * FROM gltrans WHERE type=10 AND typeno=$n ORDER BY counterindex"
q gltotals           "SELECT * FROM gltotals WHERE (account, period) IN (SELECT account, periodno FROM gltrans WHERE type=10 AND typeno=$n) ORDER BY account, period"
q stockmoves         "SELECT * FROM stockmoves WHERE type=10 AND transno=$n ORDER BY stkmoveno"
q stockmovestaxes    "SELECT t.* FROM stockmovestaxes t JOIN stockmoves m ON m.stkmoveno=t.stkmoveno WHERE m.type=10 AND m.transno=$n ORDER BY t.stkmoveno, t.taxauthid"
q locstock           "SELECT l.* FROM locstock l JOIN stockmoves m ON m.stockid=l.stockid AND m.loccode=l.loccode WHERE m.type=10 AND m.transno=$n ORDER BY l.stockid"
q salesorders        "SELECT o.* FROM salesorders o JOIN debtortrans d ON d.order_=o.orderno WHERE d.type=10 AND d.transno=$n"
q salesorderdetails  "SELECT l.* FROM salesorderdetails l JOIN debtortrans d ON d.order_=l.orderno WHERE d.type=10 AND d.transno=$n ORDER BY l.orderlineno"
q salesanalysis      "SELECT a.* FROM salesanalysis a JOIN debtortrans d ON d.debtorno=a.cust AND d.branchcode=a.custbranch JOIN stockmoves m ON m.type=d.type AND m.transno=d.transno AND m.stockid=a.stockid AND m.prd=a.periodno WHERE d.type=10 AND d.transno=$n ORDER BY a.id"
q systypes           "SELECT * FROM systypes WHERE typeid IN (10, 30)"
