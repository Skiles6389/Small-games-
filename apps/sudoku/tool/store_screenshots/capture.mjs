// Takes the raw pictures for the App Store screenshots from the web build
// of Sudoku, in a headless Chrome the size of each iPhone Apple asks for.
// compose.py then puts a caption over each one.
//
// How to run it is in README.md, next to this file.
//
//     node capture.mjs <url of the web build> <folder for the raw pictures>
//
// Every screen is reached the way a player reaches it (taps on real
// buttons), from saved data put in the browser's storage first: a streak
// of six days, a few finished games, and ads removed, so that no
// placeholder ad from the web build can appear in a store picture.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const here = path.dirname(fileURLToPath(import.meta.url));
const [url, outDir] = process.argv.slice(2);
if (!url || !outDir) {
  console.error('usage: node capture.mjs <url> <out folder>');
  process.exit(1);
}
const chrome = process.env.CHROME || '/usr/local/bin/google-chrome';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The two iPhone sizes App Store Connect asks for, in points at 3x.
const sizes = [
  { name: '6.9', width: 440, height: 956 }, // 1320 x 2868
  { name: '6.5', width: 428, height: 926 }, // 1284 x 2778
];
// A size for the report only: the opening screen as an ordinary phone shows it.
const extra = { name: 'phone', width: 390, height: 844 };

// "Today" in every picture: Tuesday, December 8, 2026, 9:41.
const NOW = '2026-12-08T09:41:00';
const day = (offset) => {
  const d = new Date(NOW);
  d.setDate(d.getDate() + offset);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};

function seed({ theme } = {}) {
  const days = [-6, -5, -4, -3, -2, -1].map(day);
  return {
    settings: JSON.stringify({ tutorialSeen: true, ...(theme ? { theme } : {}) }),
    'purchases.removeAds': 'true',
    'sudoku.streak': JSON.stringify({ days, frozen: [], freezes: 0, best: 6, last: days[5], streak: 6 }),
    'sudoku.stats': JSON.stringify({
      easy: { played: 14, won: 13, best: 187, total: 3120 },
      medium: { played: 9, won: 7, best: 341, total: 3010 },
      hard: { played: 3, won: 2, best: 612, total: 1390 },
      daily: { played: 6, won: 6, best: 298, total: 2240 },
    }),
  };
}

async function open(browser, size, storage) {
  const context = await browser.createBrowserContext();
  const page = await context.newPage();
  await page.setViewport({ width: size.width, height: size.height, deviceScaleFactor: 3, isMobile: true, hasTouch: true });
  page.on('pageerror', (e) => console.log('  [pageerror]', String(e).slice(0, 200)));
  await page.evaluateOnNewDocument((storage, now) => {
    for (const [k, v] of Object.entries(storage)) {
      if (localStorage.getItem('flutter.' + k) === null) localStorage.setItem('flutter.' + k, JSON.stringify(v));
    }
    const RealDate = Date;
    const offset = new RealDate(now).getTime() - RealDate.now();
    class FakeDate extends RealDate {
      constructor(...args) { if (args.length === 0) super(RealDate.now() + offset); else super(...args); }
      static now() { return RealDate.now() + offset; }
    }
    window.Date = FakeDate;
  }, storage, NOW);
  await page.goto(url, { waitUntil: 'load' });
  await page.waitForSelector('flt-glass-pane, flutter-view', { timeout: 60000 });
  return page;
}

// Waits for the studio's opening screen to pass, then switches on the
// labels screen readers use, so that buttons can be found by name.
async function settle(page) {
  await sleep(4200);
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await sleep(700);
}

async function locate(page, pattern) {
  return page.evaluate((source) => {
    const re = new RegExp(source, 'i');
    const nodes = [...document.querySelectorAll('flt-semantics, [aria-label]')].filter((n) => {
      const label = n.getAttribute('aria-label') || (n.children.length === 0 || n.querySelector(':scope > span') ? n.textContent : '') || '';
      const r = n.getBoundingClientRect();
      return re.test(label.trim()) && r.width > 0 && r.height > 0;
    });
    nodes.sort((a, b) => a.getBoundingClientRect().width * a.getBoundingClientRect().height - b.getBoundingClientRect().width * b.getBoundingClientRect().height);
    if (!nodes[0]) return null;
    const r = nodes[0].getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, pattern);
}

async function tap(page, pattern, wait = 1000) {
  let at = null;
  for (let i = 0; i < 24 && !at; i++) { at = await locate(page, pattern); if (!at) await sleep(250); }
  if (!at) throw new Error(`nothing on screen is labelled /${pattern}/`);
  await page.touchscreen.tap(at.x, at.y);
  await sleep(wait);
}

const save = (page) => page.evaluate(() => {
  const raw = localStorage.getItem('flutter.sudoku.save.current');
  return raw ? JSON.parse(JSON.parse(raw)) : null;
});
const writeSave = (page, game) => page.evaluate((game) => {
  localStorage.setItem('flutter.sudoku.save.current', JSON.stringify(JSON.stringify(game)));
}, game);

async function shot(page, size, name) {
  fs.mkdirSync(path.join(outDir, size.name), { recursive: true });
  const file = path.join(outDir, size.name, `${name}.png`);
  await page.screenshot({ path: file });
  console.log('  saved', file);
  return file;
}

// Where the board is on screen, in points (found from a picture of the
// screen: see find_board.py).
function boardIn(file) {
  const [left, top, side] = execFileSync('python3', [path.join(here, 'find_board.py'), file]).toString().trim().split(' ').map(Number);
  return { left: left / 3, top: top / 3, side: side / 3 };
}
const cellAt = (board, i) => ({
  x: board.left + ((i % 9) + 0.5) * board.side / 9,
  y: board.top + (Math.floor(i / 9) + 0.5) * board.side / 9,
});

// A game a little under half way: some cells filled in correctly, a few
// with pencilled notes.
function midGame(game, { leave }) {
  const givens = game.puzzle.givens, solution = game.puzzle.solution;
  const empty = [...Array(81).keys()].filter((i) => givens[i] === '0');
  // Spread evenly, the same every time.
  const order = empty.map((i) => [((i * 37 + 11) % 81), i]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
  const values = givens.split('');
  const fill = order.slice(0, Math.max(0, order.length - leave));
  for (const i of fill) values[i] = solution[i];
  const notes = Array(81).fill(0);
  const peers = (i) => [...Array(81).keys()].filter((p) => p !== i && (p % 9 === i % 9 || Math.floor(p / 9) === Math.floor(i / 9) || (Math.floor(p / 27) === Math.floor(i / 27) && Math.floor((p % 9) / 3) === Math.floor((i % 9) / 3))));
  for (const i of order.slice(order.length - leave).filter((_, k) => k % 3 !== 1)) {
    let mask = 0;
    for (let d = 1; d <= 9; d++) if (!peers(i).some((p) => values[p] === String(d))) mask |= 1 << d;
    // Only cells with two to four candidates, as a player would pencil in.
    const count = mask.toString(2).split('1').length - 1;
    if (count >= 2 && count <= 4) notes[i] = mask;
  }
  return { ...game, values: values.join(''), notes, fixed: fill, elapsed: 252, mistakes: 1 };
}

async function capture(browser, size, { storeShots }) {
  console.log(`${size.name}: ${size.width} x ${size.height} points`);
  // ---- The opening screen, and the home screen it gives way to.
  let page = await open(browser, size, seed());
  await sleep(900);
  await shot(page, size, '0-opening');
  await settle(page);
  await shot(page, size, '2-home');
  if (!storeShots) { await page.close(); return; }

  // ---- The streak and its rewards.
  await tap(page, 'day streak', 2200);
  await shot(page, size, '4-rewards');
  await page.goBack().catch(() => {});
  await sleep(1200);

  // ---- A real new game (Medium), to make the other pictures from.
  await tap(page, '^New game$', 1300);
  await tap(page, '^Medium', 3000);
  const fresh = await save(page);
  await page.close();
  const playing = midGame(fresh, { leave: 24 });

  // ---- That game a little under half way. (Each picture starts from a
  // browser of its own with the game already saved in it: the app saves
  // on its way out, which would undo a change made under it.)
  page = await open(browser, size, { ...seed(), 'sudoku.save.current': JSON.stringify(playing) });
  await settle(page);
  await tap(page, '^Continue', 2500);
  let board = boardIn(await shot(page, size, 'tmp'));
  // Select a filled cell near the middle: its row, column and box are
  // shaded and the same number lights up everywhere.
  const centre = [40, 31, 49, 39, 41, 30, 32, 48, 50, 22, 58].find((i) => playing.values[i] !== '0');
  let at = cellAt(board, centre);
  await page.touchscreen.tap(at.x, at.y);
  await sleep(700);
  await shot(page, size, '1-game');

  // ---- A hint: the cell it fills in is selected.
  await tap(page, '^Hint', 1600);
  await shot(page, size, '3-hint');
  await page.close();

  // ---- The same game in another color theme (Dusk). (Without a theme
  // in the saved settings the game is in its own, the rainy one.)
  page = await open(browser, size, { ...seed({ theme: 'dusk' }), 'sudoku.save.current': JSON.stringify(playing), 'sudoku.rewards': JSON.stringify({ hints: 2, themes: ['forest', 'dusk'], badges: [], claimed: [], last: null }) });
  await settle(page);
  await tap(page, '^Continue', 2500);
  board = boardIn(await shot(page, size, 'tmp'));
  at = cellAt(board, centre);
  await page.touchscreen.tap(at.x, at.y);
  await sleep(700);
  await shot(page, size, '5-theme');
  await page.close();

  // ---- A solved puzzle: all but one cell filled in, then the last one.
  const nearly = midGame(fresh, { leave: 1 });
  nearly.notes = Array(81).fill(0);
  nearly.elapsed = 318;
  nearly.mistakes = 0;
  page = await open(browser, size, { ...seed(), 'sudoku.save.current': JSON.stringify(nearly) });
  await settle(page);
  await tap(page, '^Continue', 2500);
  board = boardIn(await shot(page, size, 'tmp'));
  const last = [...Array(81).keys()].find((i) => nearly.values[i] === '0');
  at = cellAt(board, last);
  await page.touchscreen.tap(at.x, at.y);
  await sleep(500);
  await tap(page, `^${fresh.puzzle.solution[last]},`, 4500);
  await shot(page, size, '6-solved');
  await page.close();
  fs.rmSync(path.join(outDir, size.name, 'tmp.png'), { force: true });
}

const browser = await puppeteer.launch({ executablePath: chrome, headless: 'new', args: ['--no-sandbox', '--hide-scrollbars'] });
try {
  for (const size of sizes) await capture(browser, size, { storeShots: true });
  await capture(browser, extra, { storeShots: false });
} finally {
  await browser.close();
}
