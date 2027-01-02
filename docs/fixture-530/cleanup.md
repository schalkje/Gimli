# Cleaning up log files

Every run of the build server writes one log file.

A log file is deleted only when the build server shows that its run succeeded and ended more than 30 days ago. Every other log file is kept.
