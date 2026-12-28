# Changelog

All notable changes to this project are documented here. The format is
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-28

### Added

- `cobsqlpp`, a preprocessor for EXEC SQL written in COBOL: SELECT INTO,
  cursors, WHENEVER, dynamic SQL, groups and VARCHARs as host variables, NULL
  indicators, fixed and free format, INCLUDE.
- `COBSQL`, the runtime, with drivers for SQLite and PostgreSQL in COBOL.
- `cobsql`, which translates, compiles and links in one command and puts
  `cobc`'s errors back on the lines of the source.
- The web page: the preprocessor and SQLite in the browser.
- Created from cobolverse/cob_template.
