# Tools

`check-size.sh <file> <limit>` checks the size of a file, in bytes. It exits 1 for a
file larger than the limit, and 0 otherwise. For such a file it also prints
`<file> is larger than <limit> bytes`.

It reads the whole file once.
