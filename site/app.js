// SPDX-License-Identifier: MIT
// The page: the editor, the translation next to it, the runs, the SQL box.
import { run, translate } from './runner.js';

const $ = (id) => document.getElementById(id);
const src = $('src');
const original = {};
let name = '';
let from = [];         // the source line of each line of the translation
let database = null;   // what the last run left in its database
let turn = 0;          // only the newest translation is shown

const escape = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

// Comments, strings and what is between EXEC SQL and END-EXEC.
function paint(lines) {
  let sql = false;
  return lines.map((line) => {
    if (/^.{6}[*/]/.test(line) || /^\s*\*>/.test(line)) return `<span class="c">${escape(line)}</span>`;
    return line.split(/("(?:[^"]|"")*"|'(?:[^']|'')*'|\bEXEC\s+SQL\b|\bEND-EXEC\b)/i).map((part) => {
      if (/^["']/.test(part)) return `<span class="s">${escape(part)}</span>`;
      const starts = /^EXEC\s+SQL$/i.test(part);
      if (starts) sql = true;
      const html = sql && part.trim() ? `<span class="q">${escape(part)}</span>` : escape(part);
      if (/^END-EXEC$/i.test(part)) sql = false;
      return html;
    }).join('');
  });
}

function show(view, numbers, lines) {
  view.innerHTML = paint(lines).map((h, i) => `<span class="line" data-n="${i + 1}">${h}</span>`).join('');
  numbers.textContent = lines.map((_, i) => i + 1).join('\n');
}

function showSource() {
  show($('src-view'), $('src-numbers'), src.value.split('\n'));
  const edited = src.value !== original[name];
  $('reset').hidden = $('edited').hidden = !edited;
}

// Light up a source line and everything it became.
function light(n, scroll) {
  for (const e of document.querySelectorAll('.lit')) e.classList.remove('lit');
  if (!n) return;
  $('src-view').children[n - 1]?.classList.add('lit');
  const became = from.flatMap((s, i) => (s === n ? [$('out-view').children[i]] : [])).filter(Boolean);
  for (const e of became) e.classList.add('lit');
  if (scroll && became.length) {
    $('out-paper').scrollTop = became[0].offsetTop - $('out-paper').clientHeight / 3;
  }
}

// A statement's lines all belong to the one its EXEC SQL is on.
function statementAt(n) {
  const lines = src.value.split('\n');
  for (let i = n; i >= 1; i--) {
    if (/\bEXEC\s+SQL\b/i.test(lines[i - 1])) return i;
    if (i < n && /\bEND-EXEC\b/i.test(lines[i - 1])) return n;
  }
  return n;
}

async function retranslate() {
  const mine = ++turn;
  showSource();
  const free = /^\s*(>>\s*SOURCE\s+(FORMAT\s+)?(IS\s+)?FREE|IDENTIFICATION|ID)\b/im.test(src.value)
    && /^ {0,6}(IDENTIFICATION|ID)\s+DIVISION/im.test(src.value);
  const began = performance.now();
  const r = await translate(src.value, free);
  if (mine !== turn) return;
  const errors = $('errors');
  errors.hidden = r.ok;
  errors.replaceChildren(...(r.errors.length ? r.errors : r.ok ? [] : [{ message: r.err }]).map((e) => {
    const li = document.createElement('li');
    li.textContent = e.line ? `Line ${e.line}: ${e.message}` : e.message;
    if (e.line) $('src-view').children[e.line - 1]?.classList.add('wrong');
    return li;
  }));
  if (r.ok) {
    from = r.from;
    show($('out-view'), $('out-numbers'), r.cobol);
    $('state').textContent = `${src.value.split('\n').length} lines became ${r.cobol.length} in ${Math.round(performance.now() - began)} ms`;
  } else {
    $('state').textContent = 'Not translated; the listing on the right is from before the mistake.';
  }
}

async function open(which) {
  name = which;
  original[name] ??= await (await fetch(`examples/${name}.sqb`)).text();
  src.value = original[name].replace(/\n$/, '');
  original[name] = src.value;
  $('out-pg').textContent = (await (await fetch(`examples/${name}.postgres.txt`)).text()).replace(/\n$/, '');
  $('out-sqlite').textContent = 'Not run yet.';
  $('verdict').textContent = '';
  $('ask').hidden = true;
  $('src-paper').scrollTop = $('out-paper').scrollTop = 0;
  await retranslate();
}

async function runExample() {
  const file = `${name}.db`;
  $('run').disabled = true;
  const r = await run([name.toUpperCase()], {}, { COBSQL_DB: `sqlite:${file}` });
  $('run').disabled = false;
  $('out-sqlite').textContent = [r.out, r.err].filter(Boolean).join('\n');
  const same = r.code === 0 && r.out === $('out-pg').textContent;
  $('verdict').textContent = same ? 'The same output, line for line.' : 'The two outputs differ.';
  $('verdict').className = same ? '' : 'bad';
  database = r.read(file);
  $('ask').hidden = !database;
  if (database) {
    const tables = await run(['query', file, "SELECT name FROM sqlite_schema WHERE type = 'table'"], { [file]: database });
    $('sql').value = `SELECT * FROM ${tables.out.split('\n')[1] ?? 'sqlite_schema'}`;
    await ask();
  }
}

async function ask() {
  const r = await run(['query', 'it.db', $('sql').value], { 'it.db': database });
  database = r.read('it.db') ?? database;
  const rows = $('rows');
  if (r.code !== 0) {
    rows.innerHTML = '<p class="problem"></p>';
    rows.firstChild.textContent = r.err;
  } else if (!r.out) {
    rows.textContent = 'No rows.';
  } else {
    const table = document.createElement('table');
    r.out.split('\n').forEach((line, i) => {
      const tr = table.insertRow();
      for (const cell of line.split('\t')) {
        const e = document.createElement(i ? 'td' : 'th');
        e.textContent = cell;
        tr.append(e);
      }
    });
    rows.replaceChildren(table);
  }
}

let typing;
src.addEventListener('input', () => { showSource(); clearTimeout(typing); typing = setTimeout(retranslate, 250); });
const lineOf = (event, paper) => {
  const view = paper.querySelector('.sheet pre');
  return Math.floor((event.clientY - view.getBoundingClientRect().top) / parseFloat(getComputedStyle(view).lineHeight)) + 1;
};
$('src-paper').addEventListener('mousemove', (e) => light(statementAt(lineOf(e, $('src-paper'))), false));
$('src-paper').addEventListener('click', (e) => light(statementAt(lineOf(e, $('src-paper'))), true));
src.addEventListener('keyup', (e) => {
  if (e.key.startsWith('Arrow')) light(statementAt(src.value.slice(0, src.selectionStart).split('\n').length), true);
});
$('out-paper').addEventListener('mousemove', (e) => light(from[lineOf(e, $('out-paper')) - 1], false));
$('reset').addEventListener('click', () => { src.value = original[name]; retranslate(); });
$('example').addEventListener('change', () => open($('example').value));
$('run').addEventListener('click', runExample);
$('query').addEventListener('submit', (e) => { e.preventDefault(); ask(); });

const index = await (await fetch('examples/index.json')).json();
$('example').replaceChildren(...index.examples.map((e) => new Option(`${e}.sqb`, e)));
$('sqlite-v').textContent = index.sqlite;
$('pg-v').textContent = index.postgres;
$('example').value = index.examples.includes('payroll') ? 'payroll' : index.examples[0];
await open($('example').value);
$('run').disabled = false;
