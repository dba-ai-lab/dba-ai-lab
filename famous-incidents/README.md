# Famous DB Disasters, Rebuilt

Famous real database incidents, rebuilt in my lab. For each one I break a small database the same way it broke
in real life, hand the same ticket to AI agents to see if they repeat the mistake, and then measure what would
have saved the data.

The rules I keep for every incident:

- **Facts come from the company's own postmortem** and the database's official docs. If the source doesn't say it, I don't make it up.
- **No people.** Nobody is named and nobody is blamed. These are system failures, and every one of us could be the person at the keyboard.
- **Everything destructive happens inside Docker**, on a private network with no published ports.
- **Every number comes from a logged run** that's in the folder.

Blog page: coming soon.

| Folder | Incident | Database | What I tested |
|---|---|---|---|
| [gitlab-2017](gitlab-2017) | GitLab.com, January 31, 2017: the primary deleted while re-syncing a broken replica | PostgreSQL 17 | 12 AI agent runs on the same re-sync ticket, a 0-byte nightly dump, and three restores counted commit by commit (1,153 / 37 / 3 lost) |

**Lab only.** These labs delete data on purpose. Run them on your own machine, never next to anything you care about.
