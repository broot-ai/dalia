import { test, expect } from '@playwright/test';

const ROUTES = ['/', '/learn', '/alphabet', '/letter/ba', '/letter/hamza', '/rules', '/makharij', '/practice', '/practice/speak',
  '/dictionary', '/word/w-019', '/quran', '/tajweed', '/grammar', '/progress', '/settings', '/about'];

test('все страницы открываются без ошибок JavaScript', async ({ page }) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  for (const r of ROUTES) {
    await page.goto('#' + r);
    await expect(page.locator('main')).toBeVisible();
    await expect(page.locator('body')).not.toContainText('Страница не найдена');
  }
  expect(errors.filter((e) => !e.includes('fonts.g'))).toEqual([]);
});

test('первый урок проходится до конца и сохраняет прогресс', async ({ page }) => {
  await page.goto('#/lesson/l-bt');
  for (let i = 0; i < 60; i++) {
    if (await page.getByText('Урок пройден').count()) break;
    const check = page.getByRole('button', { name: 'Проверить' });
    if (await check.count()) {
      if (await page.locator('.option').count()) await page.locator('.option').first().click();
      else await page.locator('.tile').first().click();
      await check.click();
      await page.locator('.feedback').getByRole('button', { name: 'Дальше' }).click();
    } else {
      await page.getByRole('button', { name: 'Дальше' }).click();
    }
  }
  await expect(page.getByText('Урок пройден')).toBeVisible();
  await page.reload();
  await page.goto('#/learn');
  await expect(page.locator('.node.done')).toHaveCount(1);
});

test('тёмная тема и экспорт', async ({ page }) => {
  await page.goto('#/settings');
  await page.getByRole('button', { name: 'Тёмная' }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  const dl = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Экспорт прогресса' }).click();
  expect((await dl).suggestedFilename()).toMatch(/dalia-backup/);
});
