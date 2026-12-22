## Update

This is an update from 0.6.0 to 0.8.0. It adds critical path, schedule risk and
earned schedule analysis, completes the print, summary and plot methods, and
fixes several input validation bugs. See NEWS.md for details.

## Test environments

* local macOS (aarch64-apple-darwin20), R 4.4.2, `R CMD check --as-cran`

## R CMD check results

0 errors | 0 warnings | 2 notes

* checking for future file timestamps ... NOTE
  unable to verify current time

* checking HTML version of manual ... NOTE
  Error: <main> is not recognized!

Both notes are specific to the local machine: it could not reach the time
server, and the HTML Tidy that ships with macOS predates HTML5.

## Reverse dependencies

There are currently no reverse dependencies.
