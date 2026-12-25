// The website in a real browser: what a visitor does, on the built site (npm run e2e).
import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';

const chrome = (page: Page) => page.getByRole('region', { name: 'Google Chrome window' });
const field = (page: Page) => page.getByLabel('Command for Pilot');
const say = async (page: Page, command: string) => {
  await field(page).fill(command);
  await field(page).press('Enter');
};

test.describe('/try', () => {
  test('a first visit plays a sentence by itself, within 5 s', async ({ page }) => {
    await page.goto('/try');
    await expect(
      chrome(page).getByText(
        'Stand-in results. On your Mac, Pilot opens the real Google search in Chrome.',
      ),
    ).toBeVisible({ timeout: 5000 });
    // two tabs: the one Chrome opened with, and the search in the new one
    await expect(chrome(page).getByRole('button', { name: 'New Tab', exact: true })).toBeVisible();
    await expect(
      chrome(page).getByRole('button', { name: 'Docker networking - Google Search', exact: true }),
    ).toHaveAttribute('aria-current', 'page');
    // three parts, all done
    await expect(page.locator('.part[data-state="done"]')).toHaveCount(3);
    await expect(page.getByText(/^Done\. What next/)).toBeVisible();
  });

  test('you take over: a suggestion runs, and the demo never comes back', async ({ page }) => {
    await page.goto('/try');
    await page.getByRole('button', { name: 'open Chrome', exact: true }).click({ timeout: 8000 });
    await expect(chrome(page)).toBeVisible();
    await expect(page.getByRole('button', { name: 'Stop the demo' })).toHaveCount(0);
  });

  test('typing shows what it would do, and nothing happens until Return', async ({ page }) => {
    await page.goto('/try?say=scroll+down'); // no demo
    await field(page).pressSequentially('please open Chrome, new tab');
    const parts = page.locator('.part[data-state="draft"]');
    await expect(parts).toHaveCount(2);
    await expect(parts.nth(0)).toContainText('Google Chrome');
    await expect(parts.nth(1).locator('kbd')).toHaveText(['⌘', 'T']);
    // a word it skips is quiet, one it uses is loud
    await expect(parts.nth(0).getByText('please')).toHaveClass(/quiet/);
    await expect(parts.nth(0).getByText('open', { exact: true })).toHaveClass(/loud/);
    await expect(chrome(page)).toHaveCount(0);
    await field(page).press('Enter');
    await expect(chrome(page).getByRole('button', { name: 'New Tab', exact: true })).toHaveCount(2);
  });

  test('one part it doesn’t know, and nothing runs', async ({ page }) => {
    await page.goto('/try?say=scroll+down');
    await say(page, 'open Chrome, blorp the thing, new tab');
    await expect(page.locator('.part[data-state="missed"]')).toHaveText(
      /blorp the thing.*Didn’t catch this/,
    );
    await expect(page.locator('.part[data-state="missed"]')).toHaveCount(1);
    await expect(chrome(page)).toHaveCount(0);
  });

  test('two links with one name get numbers, and a number picks one', async ({ page }) => {
    await page.goto('/try?say=play+lofi+beats+on+YouTube');
    await expect(
      chrome(page).getByRole('button', { name: /Lofi beats for deep work/ }),
    ).toBeVisible();
    await say(page, 'show numbers');
    await expect(page.getByText(/8 numbers\. Say “click” and a number/).first()).toBeVisible();
    await say(page, 'click 3');
    await expect(chrome(page).getByRole('button', { name: 'Pause (k)' })).toBeVisible();
    await say(page, 'pause the video');
    await expect(chrome(page).getByRole('button', { name: 'Play (k)' })).toBeVisible();
  });

  test('a link brings its command with it', async ({ page }) => {
    await page.goto('/try?say=open+Finder,+open+downloads');
    await expect(page.getByRole('region', { name: 'Finder window' })).toContainText(
      'NoHandsPilot.zip',
    );
  });

  test('keyboard only: slash to start, Escape to clear', async ({ page }) => {
    await page.goto('/try?say=scroll+down');
    await expect(page.getByText(/^Done/)).toBeVisible();
    await page.keyboard.press('/');
    await expect(field(page)).toBeFocused();
    await page.keyboard.type('new tab');
    await page.keyboard.press('Escape');
    await expect(field(page)).toHaveValue('');
  });

  test('what only a real Mac can do is never called done', async ({ page }) => {
    await page.goto('/try?say=turn+up+the+volume');
    await expect(page.getByText('That needs a real Mac, so nothing happened here')).toBeVisible();
    await expect(page.locator('.part[data-state="mac"]')).toContainText('turns the volume up');
  });

  test('with reduced motion it still tells the whole story', async ({ page }) => {
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await page.goto('/try');
    await expect(page.locator('.part[data-state="done"]')).toHaveCount(3, { timeout: 5000 });
  });
});

test.describe('the front page', () => {
  for (const [width, height] of [
    [1280, 720],
    [1440, 760],
    [390, 844],
  ])
    test(`the demo plays at ${width} by ${height}, and stops the moment you ask`, async ({
      page,
    }) => {
      await page.setViewportSize({ width, height });
      await page.goto('/');
      const parts = page.locator('.say').first().locator('.part');
      await expect(parts.first()).toHaveAttribute('data-state', 'spoken', { timeout: 3000 });
      await page.getByRole('button', { name: 'Stop the demo' }).click();
      await expect(page.getByText('Your turn. Say something.')).toBeVisible({ timeout: 300 });
      await field(page).fill('new');
      await expect(parts.first()).toHaveAttribute('data-state', 'draft', { timeout: 300 });
    });

  test('takes a sentence apart', async ({ page }) => {
    await page.goto('/');
    const how = page.locator('#how');
    await how
      .getByRole('button', { name: 'could you please open the terminal in VS Code' })
      .click();
    await expect(how.getByRole('listitem').nth(3)).toContainText('open terminal');
    await expect(how.getByRole('listitem').nth(4)).toContainText('Visual Studio Code');
  });

  test('keeps the winning video, and only loads YouTube when it’s played', async ({ page }) => {
    const asked: string[] = [];
    page.on('request', (r) => asked.push(new URL(r.url()).host));
    await page.goto('/');
    const note = page.getByRole('link', {
      name: 'This is the version that won the Wispr challenge. I’ve redesigned the UI since.',
    });
    await expect(note).toHaveAttribute('href', '/v1/');
    await note.scrollIntoViewIfNeeded();
    expect(asked.filter((h) => !h.startsWith('localhost'))).toEqual([]);
    await page.route('**/*youtube-nocookie.com/**', (r) => r.fulfill({ body: 'player' }));
    await page.getByRole('button', { name: /Play the 2-minute demo/ }).click();
    await expect(page.locator('iframe')).toHaveAttribute('src', /embed\/gMNiggA7Vck/);
  });

  test('a link to a section lands on it', async ({ page }) => {
    await page.goto('/#get');
    await expect(page.getByRole('heading', { name: /hands down/ })).toBeInViewport();
    await expect(page.getByRole('link', { name: 'Download for Mac' })).toHaveAttribute(
      'href',
      /releases\/latest$/,
    );
  });

  test('phrases open the Mac with that command', async ({ page }) => {
    await page.goto('/');
    await page.getByRole('tab', { name: 'VS Code' }).click();
    await page.getByRole('link', { name: 'toggle terminal' }).click();
    await expect(page).toHaveURL(/\/try\?say=/);
    await expect(page.getByRole('region', { name: 'Visual Studio Code window' })).toContainText(
      '~/nohandspilot %',
    );
  });
});

test.describe('/v1, the version that won', () => {
  test('is the old site, whole, under its own address', async ({ page }) => {
    const wrong: string[] = [];
    page.on('response', (r) => {
      const { pathname, host } = new URL(r.url());
      if (host.startsWith('localhost') && (r.status() >= 400 || !pathname.startsWith('/v1')))
        wrong.push(`${r.status()} ${pathname}`);
    });
    await page.goto('/v1/');
    await expect(
      page.getByRole('heading', { level: 1, name: 'Use your Mac without touching it.' }),
    ).toBeVisible();
    await expect(page.getByText('802', { exact: true }).first()).toBeVisible(); // its own stats.json
    await page.getByRole('link', { name: 'Try it', exact: false }).first().click();
    await expect(page).toHaveURL(/\/v1\/try$/);
    await expect(
      page.getByRole('region', { name: 'Google Chrome window' }).getByText(/^Stand-in results/),
    ).toBeVisible({ timeout: 8000 });
    expect(wrong).toEqual([]);
  });
});

for (const [width, height] of [
  [390, 844],
  [768, 1024],
  [1440, 900],
]) {
  test(`nothing scrolls sideways or logs an error at ${width} px`, async ({ page }) => {
    const errors: string[] = [];
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
    page.on('pageerror', (e) => errors.push(String(e)));
    await page.setViewportSize({ width, height });
    for (const path of ['/', '/try', '/nowhere']) {
      await page.goto(path);
      await expect(page.getByRole('heading', { level: 1 })).toBeAttached();
      const over = await page.evaluate(
        () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
      );
      expect(over, path).toBeLessThanOrEqual(0);
    }
    expect(errors).toEqual([]);
  });
}

for (const colorScheme of ['light', 'dark'] as const) {
  test(`no accessibility violations, ${colorScheme}`, async ({ page }) => {
    await page.emulateMedia({ colorScheme, reducedMotion: 'reduce' }); // settled, so colours are final
    const check = async (state: string) => {
      const { violations } = await new AxeBuilder({ page })
        .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'])
        .analyze();
      expect(
        violations.map((v) => `${state}: ${v.id} at ${v.nodes.map((n) => n.target).join(', ')}`),
      ).toEqual([]);
    };
    await page.goto('/');
    await page.getByRole('button', { name: 'Stop the demo' }).click();
    await page.waitForTimeout(300);
    await check('front page');
    await page.goto('/try?say=open+chrome,+new+tab');
    await expect(page.getByText(/^Done\./)).toBeVisible();
    await check('done');
    await say(page, 'blorp');
    await expect(page.getByText(/^Nothing ran/)).toBeVisible();
    await check('missed');
    await say(page, 'what can I say');
    await expect(page.getByRole('region', { name: 'What can I say? window' })).toBeVisible();
    await check('phrasebook');
    await page.goto('/nowhere');
    await check('not found');
  });
}
