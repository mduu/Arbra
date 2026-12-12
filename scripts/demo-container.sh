#!/usr/bin/env bash
# Write a demo container (lists, groups, tasks) for screenshots and manual checks.
#   scripts/demo-container.sh [folder]   (default: .build/demo-container, replaced on every run)
# Launch Mina on it: open the app with --data-root=<folder>, or use scripts/screenshot.sh <name> --data-root=<folder>.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="${1:-$PWD/.build/demo-container}"
rm -rf "$ROOT"
mkdir -p "$ROOT"/{inbox,groups,lists/team,lists/meetings,lists/mina,lists/household}

today=$(date +%F)
tomorrow=$(date -v+1d +%F)
friday=$(date -v+fri +%F)
lastweek=$(date -v-5d +%F)
now=$(date +%Y-%m-%dT%H:%M:%S%z | sed -E 's/([0-9]{2})([0-9]{2})$/\1:\2/')

file() { mkdir -p "$(dirname "$ROOT/$1")"; cat > "$ROOT/$1"; }

file mina.md <<MD
---
format: 1
theme: terracotta
done-retention-months: 4
---
MD
file groups/work-w3b6n8qd.md <<MD
---
id: w3b6n8qd
title: Work
order: a
---
MD
file groups/private-p4t9k2mz.md <<MD
---
id: p4t9k2mz
title: Private
order: b
---
MD
file lists/team/_list.md <<MD
---
id: q4n2c7xe
title: Team
group: w3b6n8qd
order: a
---
MD
file lists/meetings/_list.md <<MD
---
id: m8r3d5vk
title: Meetings
group: w3b6n8qd
order: b
---
MD
file lists/mina/_list.md <<MD
---
id: n2w6h9ka
title: Mina
group: p4t9k2mz
order: a
---
MD
file lists/household/_list.md <<MD
---
id: h5j7c3qe
title: Household
group: p4t9k2mz
order: b
---
MD
file lists/team/clean-up-old-tracking-7k3m9pqa.md <<MD
---
id: 7k3m9pqa
title: Clean up old tracking events
created: $now
due: $friday
flagged: true
order: a
---
Remove the old events. Check first who still reads them.

- [x] Review the tickets
- [ ] Open the pull request
- [ ] Ask the checkout team
MD
file lists/team/answer-the-review-r2d4f6ga.md <<MD
---
id: r2d4f6ga
title: Answer the architecture review
created: $now
due: $today
estimate: 1h30m
order: b
---
MD
file lists/team/update-domain-notes-t8v2b4nc.md <<MD
---
id: t8v2b4nc
title: Update the domain notes
created: $now
due: $lastweek
estimate: 2h
remind: [-1d]
order: c
---
MD
file lists/team/rotate-on-call-k9m3x5wd.md <<MD
---
id: k9m3x5wd
title: Hand over on-call
created: $now
done: $now
order: d
---
MD
file lists/meetings/weekly-sync-w4p8s2ye.md <<MD
---
id: w4p8s2ye
title: Weekly sync – talking points
created: $now
due: $tomorrow
order: a
---
- [ ] Release plan
- [ ] Hiring update
MD
file lists/mina/build-m1-b6c8e2fa.md <<MD
---
id: b6c8e2fa
title: Walking skeleton (M1)
created: $now
order: a
---
MD
file lists/mina/pick-the-theme-c3e5g7hb.md <<MD
---
id: c3e5g7hb
title: Pick the theme
created: $now
done: $now
order: b
---
MD
file lists/household/book-the-car-service-d4f6h8jc.md <<MD
---
id: d4f6h8jc
title: Book the car service
created: $now
due: $friday
order: a
---
MD
file inbox/idea-quick-capture-e5g7j9kd.md <<MD
---
id: e5g7j9kd
title: "Idea: quick capture from the menu bar"
created: $now
order: a
---
MD
file inbox/buy-coffee-f6h8k2me.md <<MD
---
id: f6h8k2me
title: Buy coffee beans
created: $now
order: b
---
MD
echo "$ROOT"
