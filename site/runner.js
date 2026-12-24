// SPDX-License-Identifier: MIT
// Runs a program of cobsql.wasm: the preprocessor, an example or a query.
// Every run is a new instance, so nothing is left over from the one before
// but the files that are handed on.
import factory from './cobsql.mjs';

let compiled;

async function wasm() {
  compiled ??= WebAssembly.compileStreaming(fetch(new URL('cobsql.wasm', import.meta.url)));
  return compiled;
}

// args: the program's PROGRAM-ID and arguments. files: {name: text or bytes}.
// Returns {code, out, err, read(name)}; read gives the bytes of a file, or null.
export async function run(args, files = {}, env = {}) {
  const module = await wasm();
  const out = [];
  const err = [];
  let code = 0;
  const M = await factory({
    noInitialRun: true,
    instantiateWasm(imports, ready) {
      WebAssembly.instantiate(module, imports).then((instance) => ready(instance, module));
      return {};
    },
    print: (line) => out.push(line),
    printErr: (line) => err.push(line),
    preRun: [(m) => Object.assign(m.ENV, env)],
    quit(status, reason) { code = status; throw reason; },
  });
  for (const [name, data] of Object.entries(files)) M.FS.writeFile(name, data);
  try {
    code = M.callMain(args) || code;
  } catch (e) {
    if (e?.name !== 'ExitStatus') { err.push(String(e)); code = 1; }
  }
  return {
    code,
    out: out.join('\n'),
    err: err.join('\n'),
    read(name) { try { return M.FS.readFile(name); } catch { return null; } },
  };
}

export async function translate(source, free = false) {
  const args = ['COBSQLPP', '-o', 'out.cob', '-m', 'out.map'];
  if (free) args.push('--free');
  const r = await run([...args, 'program.sqb'], { 'program.sqb': source });
  const text = (name) => new TextDecoder().decode(r.read(name) ?? new Uint8Array());
  const lines = (s) => s.replace(/\n$/, '').split('\n');
  return {
    ok: r.code === 0,
    cobol: r.code === 0 ? lines(text('out.cob')) : [],
    // the source line each line of the COBOL is from
    from: r.code === 0 ? lines(text('out.map')).map((s) => Number(s.split(':').pop())) : [],
    errors: [...r.err.matchAll(/^program\.sqb:(\d+): error: (.*)$/gm)]
      .map((m) => ({ line: Number(m[1]), message: m[2] })),
    err: r.err,
  };
}
