// SPDX-License-Identifier: MIT
// Checks build/site without a browser: node tests/site/site.mjs
// The preprocessor in the page must write what the native one writes, and
// each example must print on the page's SQLite what its .out file says.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = fileURLToPath(new URL('../../', import.meta.url));
const site = `${root}build/site/`;
globalThis.fetch = async (url) => new Response(readFileSync(fileURLToPath(url)),
  { headers: { 'content-type': 'application/wasm' } });
const { run, translate } = await import(pathToFileURL(`${site}runner.js`).href);

let failed = 0;
function check(what, got, want) {
  const ok = got === want;
  if (!ok) failed += 1;
  console.log(`  ${ok ? 'PASS' : 'FAIL'}  site ${what}`);
  if (!ok) console.log(`--- wanted\n${want}\n--- got\n${got}`);
}

const { examples } = JSON.parse(readFileSync(`${site}examples/index.json`));
for (const name of examples) {
  const source = readFileSync(`${root}examples/${name}.sqb`, 'utf8');
  const expected = readFileSync(`${root}examples/${name}.out`, 'utf8');
  const cob = `${root}build/${name}.cob`;
  execFileSync(`${root}build/cobsqlpp`, ['-o', cob, `${root}examples/${name}.sqb`]);
  const native = readFileSync(cob, 'utf8');
  const t = await translate(source);
  check(`${name}: translated like the native build`, `${t.cobol.join('\n')}\n`, native);
  check(`${name}: every line has a source line`, t.from.length, t.cobol.length);
  const r = await run([name.toUpperCase()], {}, { COBSQL_DB: 'sqlite:x.db' });
  check(`${name}: SQLite in the page`, `${r.out}\n`, expected);
  check(`${name}: PostgreSQL, recorded`, readFileSync(`${site}examples/${name}.postgres.txt`, 'utf8'), expected);
}

const payroll = await run(['PAYROLL'], {}, { COBSQL_DB: 'sqlite:x.db' });
const rows = await run(['query', 'x.db', 'SELECT id, dept FROM employee ORDER BY id'], { 'x.db': payroll.read('x.db') });
check('a query on what the program left', rows.out, 'id\tdept\n1\tNAVY\n2\tCODASYL\n3\tNULL\n4\tNULL');
const wrong = await translate('       PROCEDURE DIVISION.\n           EXEC SQL SELECT 1 END-EXEC.\n');
check('a mistake has its line', JSON.stringify(wrong.errors),
  JSON.stringify([{ line: 2, message: 'SELECT needs INTO :variable, or a cursor' }]));

console.log(failed ? `site: ${failed} failed` : 'site: ok');
process.exit(failed ? 1 : 0);
