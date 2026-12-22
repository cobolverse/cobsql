#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Build the page into build/site: the preprocessor, the runtime, SQLite and
# the examples as WebAssembly, and what the examples print on PostgreSQL.
#
# Needs Ubuntu 26.04 with deb-src enabled and what `make build` needs, plus:
#   emscripten m4 tcl, and postgresql for the recorded output
# GMP, libcob and SQLite come from Ubuntu's source archive: the versions
# that the native build uses. Their objects stay in build/wasm.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
W=$root/build/wasm
OUT=$root/build/site
mkdir -p "$W/src" "$W/gen" "$OUT/examples"
export EM_CACHE=$W/emcache EM_FROZEN_CACHE=0
[ -d "$EM_CACHE" ] || cp -r /usr/share/emscripten/cache "$EM_CACHE"

log() { echo "site: $*" >&2; }
run() { "$@" > "$W/last.log" 2>&1 || { tail -40 "$W/last.log" >&2; exit 1; }; }
fetch() { # PACKAGE DIR: unpack its source once
  [ ! -d "$W/$2" ] || return 0
  (cd "$W/src" && run apt-get source --download-only "$1")
  mkdir -p "$W/$2.new"
  tar xf "$(find "$W/src" -name "$1_*.orig.tar.*" | head -1)" -C "$W/$2.new" --strip 1
  mv "$W/$2.new" "$W/$2"
}

if [ ! -f "$W/out/lib/libgmp.a" ]; then
  log "GMP"
  fetch gmp gmp
  cd "$W/gmp"
  # Ubuntu's tarball leaves out the manual; configure still wants it.
  mkdir -p doc; printf 'all install clean check:\n\t@true\n' > doc/Makefile.in
  run env CC_FOR_BUILD=gcc emconfigure ./configure --host=none \
    --disable-assembly --disable-shared --enable-static --prefix="$W/out" CFLAGS=-O2
  run emmake make -j"$(nproc)"
  run emmake make install
fi
if [ ! -f "$W/gnucobol/libcob/.libs/libcob.a" ]; then
  log "GnuCOBOL's runtime"
  fetch gnucobol3 gnucobol
  cd "$W/gnucobol"
  run emconfigure ./configure --host=wasm32-unknown-emscripten --without-db \
    --without-curses --without-xml2 --without-json --disable-nls \
    --disable-shared --enable-static --with-gnu-ld \
    CFLAGS="-O2 -I$W/out/include" CPPFLAGS="-I$W/out/include" \
    LDFLAGS="-L$W/out/lib" LIBS=-lgmp
  run emmake make -C lib
  run emmake make -C libcob -j"$(nproc)"
fi
if [ ! -f "$W/sqlite/sqlite3.o" ]; then
  log "SQLite"
  fetch sqlite3 sqlite
  cd "$W/sqlite"
  run ./configure
  run make sqlite3.c
  run emcc -c -O2 -DSQLITE_THREADSAFE=0 -DSQLITE_OMIT_LOAD_EXTENSION sqlite3.c -o sqlite3.o
fi

log "the COBOL programs"
cd "$W/gen"
programs=()
to_c() { # SOURCE: cobc makes C of it
  run cobc -C -I "$root/src/copy" -o "$(basename "${1%.*}").c" "$1"
  programs+=("$(basename "${1%.*}")")
}
for source in "$root"/src/app/*.cbl "$root"/src/lib/*.cbl \
              "$root"/src/runtime/COBSQL.cbl "$root"/src/runtime/CSQLLITE.cbl; do
  to_c "$source"
done
for source in "$root"/examples/*.sqb; do
  name=$(basename "$source" .sqb)
  "$root/build/cobsqlpp" -o "${name^^}.cob" "$source"
  to_c "${name^^}.cob"
done
printf 'X(%s)\n' "${programs[@]}" > programs.h

# cobc passes BY VALUE numbers as 64 bits and leaves the rest to the linker.
# WebAssembly checks every call, so the driver gets SQLite's prototypes; the
# "#define name name" keeps cobc's own declarations out.
{
  echo '#include <sqlite3.h>'
  sed -n 's/^#ifndef \(sqlite3_[a-z0-9_]*\)$/#define \1 \1/p' CSQLLITE.c.l.h
} > sqlite_calls.h

log "cobsql.wasm"
flags=(-O2 -w -fsigned-char -std=gnu17 -I. "-I$W/sqlite" "-I$W/gnucobol" "-I$W/out/include")
run emcc -c "${flags[@]}" -Wno-int-conversion -include sqlite_calls.h CSQLLITE.c -o CSQLLITE.o
objects=(CSQLLITE.o)
for p in "${programs[@]}"; do [ "$p" = CSQLLITE ] || objects+=("$p.c"); done
run emcc "${flags[@]}" "$root/site/page.c" "${objects[@]}" "$W/sqlite/sqlite3.o" \
  "$W/gnucobol/libcob/.libs/libcob.a" "$W/gnucobol/lib/.libs/libsupport.a" \
  "$W/out/lib/libgmp.a" \
  -Wl,--wrap=cob_resolve_cobol -Wl,--wrap=cob_call_field \
  -sEMULATE_FUNCTION_POINTER_CASTS=1 -sSTACK_SIZE=4MB -sALLOW_MEMORY_GROWTH=1 \
  -sMODULARIZE=1 -sEXPORT_ES6=1 -sENVIRONMENT=web,node -sEXIT_RUNTIME=1 \
  -sINVOKE_RUN=0 -sFORCE_FILESYSTEM=1 \
  -sEXPORTED_RUNTIME_METHODS='["FS","ENV","callMain"]' -o "$OUT/cobsql.mjs"

log "the examples on PostgreSQL"
cd "$root"
server=${COBSQL_TEST_PG:-$(scripts/postgres.sh)}
[ -n "$server" ] || { echo "site: PostgreSQL is needed to record its output" >&2; exit 1; }
for source in examples/*.sqb; do
  name=$(basename "$source" .sqb)
  bin/cobsql --db postgres -o "$W/gen/$name.pg" "$source"
  COBSQL_DB=$server "$W/gen/$name.pg" > "$OUT/examples/$name.postgres.txt"
  cp "$source" "$OUT/examples/"
done
version=$(find /usr/lib/postgresql -maxdepth 1 -mindepth 1 -printf '%f\n' | sort -V | tail -1)
sqlite=$(sed -n 's/^#define SQLITE_VERSION  *"\(.*\)"/\1/p' "$W/sqlite/sqlite3.h")
printf '{"examples": [%s], "postgres": "%s", "sqlite": "%s"}\n' \
  "$(for s in examples/*.sqb; do printf '"%s",' "$(basename "$s" .sqb)"; done | sed 's/,$//')" \
  "$version" "$sqlite" > "$OUT/examples/index.json"
cp site/index.html site/style.css site/app.js site/runner.js "$OUT/"
log "ok: $(du -sh "$OUT" | cut -f1) in build/site"
