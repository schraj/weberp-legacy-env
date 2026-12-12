// The two seed fixes made through webERP's own setup pages, as an administrator would (see seed/README.md).
// Run once by seed/build-seed.sh. Usage: node tools/seed-fixes.mjs
import path from 'node:path';
import { ENV_DIR, BASE, open } from './lib.mjs';

const { browser, page, shot, login } = await open(path.join(ENV_DIR, 'evidence', 'seed-build', 'pages'));
try {
  await login();

  // Posting rules. The demo data has none. Opening each page makes webERP insert a catch-all rule
  // (any area, any stock category, any sales type) pointing at a new GL account '1'; edit that rule.
  await page.goto(BASE + '/SalesGLPostings.php');
  await shot('salesgl-page');
  await page.goto(BASE + '/SalesGLPostings.php?SelectedSalesPostingID=1');
  await page.selectOption('select[name="Area"]', 'AN');
  await page.selectOption('select[name="StkCat"]', 'ANY');
  await page.selectOption('select[name="SalesType"]', 'AN');
  await page.selectOption('select[name="SalesGLCode"]', '4000');
  await page.selectOption('select[name="DiscountGLCode"]', '4110');
  await page.click('[name="submit"]');
  await page.waitForLoadState('load');
  await shot('salesgl-saved');

  await page.goto(BASE + '/COGSGLPostings.php');
  await shot('cogsgl-page');
  await page.goto(BASE + '/COGSGLPostings.php?SelectedCOGSPostingID=1');
  await page.selectOption('select[name="Area"]', 'AN');
  await page.selectOption('select[name="StkCat"]', 'ANY');
  await page.selectOption('select[name="SalesType"]', 'AN');
  await page.selectOption('select[name="GLCode"]', '5000');
  await page.click('[name="submit"]');
  await page.waitForLoadState('load');
  await shot('cogsgl-saved');

  // Tax category. includes/DefineCartClass.php looks up a tax category named exactly 'Freight' and stops
  // with a blank page when there is none. The demo data calls it 'Freight & Shipping' (id 5). Rename it.
  await page.goto(BASE + '/TaxCategories.php?SelectedTaxCategory=5');
  await page.fill('input[name="TaxCategoryName"]', 'Freight');
  await page.click('[name="submit"]');
  await page.waitForLoadState('load');
  await shot('taxcat-saved');
  console.log('seed fixes made through pages: sales posting rule, cost-of-sales posting rule, tax category 5');
} catch (e) {
  await shot('error').catch(() => {});
  console.error('FAILED:', e.message);
  process.exitCode = 1;
} finally {
  await browser.close();
}
