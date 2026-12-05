# yeetserver-watchdog

Checks the public yeetserver.org sites from outside every ~5 minutes (GitHub Actions) and pushes to ntfy when a site goes down or comes back, or when none answer at all (server, internet or router down).

- Hosts: `sites.txt`. A site is up on any HTTP status below 500, after 3 attempts.
- Alerts only on change; current state is committed to `state.txt`.
- ntfy topic: repo secret `NTFY_TOPIC`.
- Test push: Actions → watchdog → Run workflow → tick "Send a test push".
