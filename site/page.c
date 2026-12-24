/* SPDX-License-Identifier: MIT
 * page.c -- starts the COBOL programs of the page: main(program, args...).
 *
 * The preprocessor, the runtime and the examples are the same COBOL as
 * everywhere else, compiled by cobc and then by emcc. What is different in
 * a page is that nothing can be loaded while a program runs, so the CALLs
 * that libcob would look up in the executable are looked up here.
 *
 * programs.h (site/build.sh writes it) has X(PROGRAM-ID) for each program.
 */
#include <stdio.h>
#include <string.h>
#include <libcob.h>
#include <sqlite3.h>

typedef int (*program)(void);

#define X(name) extern int name();
#include "programs.h"
#undef X

static const struct { const char *name; program run; } programs[] = {
#define X(name) { #name, (program)name },
#include "programs.h"
#undef X
};

static program find(const char *name, size_t length)
{
    for (size_t i = 0; i < sizeof programs / sizeof *programs; i++)
        if (strlen(programs[i].name) == length
                && strncmp(programs[i].name, name, length) == 0)
            return programs[i].run;
    return NULL;
}

/* CALL "NAME" */
extern void *__real_cob_resolve_cobol(const char *, const int, const int);
void *__wrap_cob_resolve_cobol(const char *name, const int fold, const int err)
{
    program p = find(name, strlen(name));
    return p ? (void *)p : __real_cob_resolve_cobol(name, fold, err);
}

/* CALL identifier */
extern void *__real_cob_call_field(const cob_field *,
        const struct cob_call_struct *, const unsigned int, const int);
void *__wrap_cob_call_field(const cob_field *f, const struct cob_call_struct *c,
                            const unsigned int err, const int fold)
{
    size_t length = f->size;
    while (length > 0 && f->data[length - 1] == ' ') length--;
    program p = find((const char *)f->data, length);
    return p ? (void *)p : __real_cob_call_field(f, c, err, fold);
}

/* The page's SQL box: rows as tab-separated lines, column names first. */
static int show_row(void *first, int n, char **value, char **name)
{
    if (*(int *)first)
        for (int i = 0; i < n; i++) printf("%s%s", i ? "\t" : "", name[i]);
    if (*(int *)first) putchar('\n');
    *(int *)first = 0;
    for (int i = 0; i < n; i++)
        printf("%s%s", i ? "\t" : "", value[i] ? value[i] : "NULL");
    putchar('\n');
    return 0;
}

static int query(const char *file, const char *sql)
{
    sqlite3 *db;
    char *message = NULL;
    int first = 1;
    int rc = sqlite3_open(file, &db);
    if (rc == SQLITE_OK) rc = sqlite3_exec(db, sql, show_row, &first, &message);
    if (rc != SQLITE_OK) fprintf(stderr, "%s\n", message ? message : sqlite3_errmsg(db));
    sqlite3_close(db);
    return rc != SQLITE_OK;
}

int main(int argc, char **argv)
{
    if (argc == 4 && strcmp(argv[1], "query") == 0) return query(argv[2], argv[3]);
    program p = argc > 1 ? find(argv[1], strlen(argv[1])) : NULL;
    if (p == NULL) return 2;
    cob_init(argc - 1, argv + 1);
    cob_stop_run(p());
}
