// Walk the slice in a browser, as a clerk would: log in, enter a sales order, dispatch and invoice it.
// Usage: node tools/walk.mjs <output folder>       (run scripts/reset.sh first for a known start)
// Saves the text and a screenshot of every page, a database snapshot before the order, after the order and
// after the invoice, and the row changes of each step (order.diff, invoice.diff).
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { ENV_DIR, BASE, open } from './lib.mjs';

const CUSTOMER_BUTTON = 'Victory Products Retail - Branch 2';  // CUST007 / BR2: California tax, location MAIN, price list GV
const ITEM = 'FOOD-0002';   // Commercial Pasta: bought-in, 900 on hand at MAIN, standard cost 447.3252, GV price 697.0538
const QTY = 3;

const OUT = path.resolve(process.argv[2] || path.join(ENV_DIR, 'evidence', 'walk'));
const { browser, page, shot, login } = await open(OUT);
const tool = (name, ...args) => execFileSync(path.join(ENV_DIR, 'tools', name), args, { encoding: 'utf8' });
const snap = (name) => process.stdout.write(tool('snap.sh', path.join(OUT, `snap-${name}.sql`)));
const diff = (a, b, name) =>
  fs.writeFileSync(path.join(OUT, `${name}.diff`), tool('diffsnap.sh', path.join(OUT, `snap-${a}.sql`), path.join(OUT, `snap-${b}.sql`)));

try {
  await login();
  snap('0-start');

  // ---- sales order: SelectOrderItems.php, then DeliveryDetails.php
  await page.goto(BASE + '/SelectOrderItems.php?NewOrder=Yes');
  await page.fill('input[name="CustKeywords"]', 'Victory Products');
  await page.click('[name="SearchCust"]');
  await page.waitForLoadState('load');
  await shot('customer-search');
  await page.locator(`input[type="submit"][value="${CUSTOMER_BUTTON}"]`).first().click();
  await page.waitForLoadState('load');
  await shot('customer-selected');
  await page.click('[name="QuickEntry"]');
  await page.waitForLoadState('load');
  await page.fill('input[name="part_1"]', ITEM);
  await page.fill('input[name="qty_1"]', String(QTY));
  await page.locator('input[name="QuickEntry"]').last().click();
  await page.waitForLoadState('load');
  await shot('line-entered');
  // the price is the seeded list price; nothing is typed into the price field
  const price = await page.inputValue('input[name="Price_0"]');
  console.log('price offered by webERP:', price);
  if (!(Number(price.replace(/,/g, '')) > 0)) throw new Error(`no seeded price was offered (Price_0 = "${price}")`);
  await page.click('[name="DeliveryDetails"]');
  await page.waitForLoadState('load');
  await page.waitForTimeout(500);
  await shot('delivery-details');
  await page.click('[name="ProcessOrder"]');
  await page.waitForLoadState('load');
  const placed = await shot('order-placed');
  const om = placed.match(/Order Number\s*(\d+)/i);
  if (!om) throw new Error('no order number on the page after placing the order');
  const order = Number(om[1]);
  console.log('order', order);
  snap('1-order');
  diff('0-start', '1-order', 'order');

  // ---- dispatch and invoice: ConfirmDispatch_Invoice.php (reached from SelectSalesOrder.php in the menus)
  await page.goto(BASE + `/ConfirmDispatch_Invoice.php?OrderNumber=${order}`);
  await shot('confirm-dispatch');
  await page.locator('[name="Update"]').last().click();
  await page.waitForLoadState('load');
  await shot('recalculated');
  await page.click('[name="ProcessInvoice"]');
  await page.waitForLoadState('load');
  const done = await shot('invoice-processed');
  const im = done.match(/Invoice number\s*(\d+)/i);
  if (!im) throw new Error('no invoice number on the page after processing the invoice');
  const invoice = Number(im[1]);
  console.log('invoice', invoice);
  snap('2-invoice');
  diff('1-order', '2-invoice', 'invoice');
  fs.writeFileSync(path.join(OUT, 'invoice-rows.txt'), tool('invoice-rows.sh', String(invoice)));
  fs.writeFileSync(path.join(OUT, 'result.json'), JSON.stringify({ order, invoice, price }, null, 2) + '\n');
} catch (e) {
  await shot('error').catch(() => {});
  console.error('FAILED:', e.message);
  process.exitCode = 1;
} finally {
  await browser.close();
}
