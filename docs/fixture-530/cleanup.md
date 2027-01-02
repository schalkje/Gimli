# Cleaning up log files

Every run of the build server writes one log file.

Delete a log file only when all of this is true:

- the build server shows that its run ended successfully;
- that run ended more than 30 days ago;
- the log is not listed under "Logs to keep".

Keep every other log file.

## Logs to keep

List a log here while somebody still needs it.

- None.
