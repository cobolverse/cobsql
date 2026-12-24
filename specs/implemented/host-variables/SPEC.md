---
id: host-variables
title: SQLPIC, what a PICTURE holds
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [SQLPIC]
---

# host-variables

## Problem

To pass an item to a database, the preprocessor has to know what its PICTURE
holds: characters or a number, how many, and where the point is.

## Behaviour

`CALL "SQLPIC" USING SPIC-REC` (`src/copy/SPICREC.cpy`) with a PICTURE string
in `SPIC-PICTURE`, in capitals.

- `X` and `A`, alone or together, repeated or with `(n)`: category `C`, size the
  number of characters, from 1 to 32,000.
- `9`, with an `S` in front and a `V`, both optional: category `N`, size all
  the digits, from 1 to 38, `SPIC-SCALE` those after the `V`, `SPIC-SIGNED`
  whether there is an `S`.
- Anything else is status `10` with the outputs empty: edited pictures,
  national items, a repeat that is not a number, nothing at all.

## Compatibility

New interface, `experimental`. Only `cobsqlpp` calls it.

## Non-goals

USAGE, which the preprocessor reads itself; `P` in a PICTURE.
