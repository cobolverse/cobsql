# Design: host-variables

## Components

`copybooks` (SPICREC.cpy) and `lib` (SQLPIC.cbl), called by `app` for each
data item with a PICTURE. An item it refuses is an error only when a statement
uses it, so programs keep their report lines.

## Interfaces

One record in, category and sizes out; every output is set on every call.

## Alternatives considered

- **Asking the compiler (`cobc` listings or `LENGTH OF`):** the scale and the
  sign aren't in there, and the text of the program is enough.
- **Edited pictures as characters:** what the database would store is the
  edited text, with its blanks and commas. An error is kinder.

## Risks

None known.
