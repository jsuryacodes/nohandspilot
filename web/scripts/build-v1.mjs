// Builds the winning version of the site from its tag into public/v1, so it stays online at /v1: npm run v1
// The build is committed, because Vercel's checkout has no tags. Only the addresses change (/try → /v1/try); a check at
// the end fails if one was missed.
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const TAG = 'v1-hackathon-winner';
const web = fileURLToPath(new URL('..', import.meta.url));
const out = join(web, 'public/v1');
const checkout = join(mkdtempSync(join(tmpdir(), 'pilot-v1-')), 'repo');
const run = (cmd, args, cwd = web, env = {}) =>
  execFileSync(cmd, args, { cwd, stdio: 'inherit', env: { ...process.env, ...env } });

run('git', ['worktree', 'add', '--detach', checkout, TAG]);
try {
  const src = join(checkout, 'web');
  // every address in the winning version's code that starts at the site's root
  const moves = [
    [/(['"])\/(favicon\.svg|stats\.json|stats\.example\.json|wispr-usage\.png)\1/g, '$1/v1/$2$1'],
    [/href="\/try"/g, 'href="/v1/try"'],
    [/href="\/"/g, 'href="/v1/"'],
    [/=== '\/try'/g, "=== '/v1/try'"],
  ];
  const counts = moves.map(() => 0);
  for (const f of readdirSync(join(src, 'src'), { recursive: true })) {
    if (!/\.tsx?$/.test(f)) continue;
    const path = join(src, 'src', f);
    const before = readFileSync(path, 'utf8');
    const after = moves.reduce(
      (s, [from, to], i) =>
        s.replace(from, (...m) => (counts[i]++, to.replace(/\$(\d)/g, (_, n) => m[n]))),
      before,
    );
    if (after !== before) writeFileSync(path, after);
  }
  if (counts.includes(0)) throw new Error(`An address pattern matched nothing: ${counts}`);
  const html = join(src, 'index.html');
  writeFileSync(
    html,
    readFileSync(html, 'utf8').replace(
      '<head>',
      '<head>\n    <meta name="robots" content="noindex" />',
    ),
  );
  run('npm', ['ci', '--no-audit', '--no-fund', '--loglevel=error'], src);
  rmSync(out, { recursive: true, force: true });
  run('npx', ['vite', 'build', '--base=/v1/', `--outDir=${out}`, '--emptyOutDir'], src, {
    SITE_URL: 'https://nohandspilot.vercel.app/v1',
  });
  rmSync(join(out, 'robots.txt'), { force: true }); // only means something at the root
  const js = readdirSync(join(out, 'assets')).filter((f) => f.endsWith('.js'));
  for (const f of js) {
    const left = /["']\/(?!v1\/)(favicon|stats|wispr-usage|try\b|assets)/.exec(
      readFileSync(join(out, 'assets', f), 'utf8'),
    );
    if (left) throw new Error(`${f} still points at ${left[0]}`);
  }
  console.log(`${out} (${TAG})`);
} finally {
  run('git', ['worktree', 'remove', '--force', checkout]);
}
