# SearXNG playbook

New service playbook on branch `searxng`. It deploys SearXNG via Docker Compose
into `/home/pi/ssd/searxng` on the homelab Pi, on port **8081** (mapped to
8080 in the container), on the external `homelab` docker network.

Files:

- `playbooks/services/searxng.yml` — the playbook (tag: `services`)
- `playbooks/services/templates/searxng/compose.yml.j2` — compose file
- `playbooks/services/templates/searxng/settings.yml.j2` — SearXNG settings
  (only created on first run; the secret key is generated once and kept)
- Registered in `playbooks/services/index.yml`

## How to test

Run only this playbook (no vault needed, it doesn't use secrets):

    ansible-playbook -i inventory.ini playbooks/services/searxng.yml

Or via the full index with tags (still runs other services' playbooks unless
you limit further):

    ansible-playbook -i inventory.ini index.yml --tags services

Verify:

- `http://192.168.0.138:8081/` should show the SearXNG search page.
- `docker ps` on the Pi should show `searxng` running.
- Re-running the playbook should be idempotent (no changes, no restart) —
  settings.yml is only generated when missing.

Notes:

- If you want it behind Nginx Proxy Manager later, add a proxy host for
  `searxng.home` -> `searxng:8080` on the homelab network.
- To change settings (engines, safe search), edit
  `/home/pi/ssd/searxng/config/settings.yml` on the Pi, then
  `docker restart searxng`. Re-running the playbook won't overwrite it.
