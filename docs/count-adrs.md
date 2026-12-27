# Counting ADRs

`sh scripts/count-adrs.sh` prints how many decision records `docs/adr/` holds, for
example `14 ADRs`. It counts the files named `<nnnn>-*.md` and exits 1 when the
folder is missing.
