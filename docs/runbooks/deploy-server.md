# Deploy the sync server on a VPS

**When:** you want accounts and cross-device op-sync — the paid product. This
deploys `crates/server` (`brain-server`) onto one small Linux box behind TLS.

**Read this first — do you even need it yet?** Two backends exist and they solve
different problems:

- **Content only** (correct a roadmap without an app update): that is Supabase,
  and it needs **no VPS**. See [`content-database.md`](content-database.md). If
  that is all you want today, stop here.
- **Accounts + op-sync + blobs**: that is this server. But the app has **no
  `app/lib/net/` layer yet**, so a deployed server currently has no client. Build
  the client networking first (or alongside), or this box serves only `curl`.

**What this server is, so the box is sized right:** blocking HTTP/1.1 on
`tiny_http`, 8 threads, **append-only files on local disk — no database**,
Argon2id passwords, opaque tokens. It says its own gaps on boot: **no TLS, no
rate limit, one process.** Those three are what this runbook closes with a
reverse proxy and systemd. **One process only** — two `brain-server` over one
`BRAIN_ROOT` corrupt it (no file locking), so this is a single-box, vertical-scale
design, which is correct for the first thousands of users.

## 0. Pick a box

One small VPS. This is I/O-light and CPU-light; RAM is the only thing Argon2id
wants a little of.

- **Size:** 1–2 vCPU, 2 GB RAM, 40 GB SSD is plenty to start (~$6–12/mo).
- **Region — put it near the readers.** The audience is GMAT/GRE/CAT students in
  India, so a Mumbai/Bangalore region wins on latency: DigitalOcean `BLR1`,
  AWS Lightsail Mumbai, or Linode. Match the Supabase region you chose.
- **OS:** Ubuntu 24.04 LTS.

Create it with SSH-key auth (not a password), and note its IP and a domain you
control (e.g. `api.yourapp.com` → an A record at that IP).

## 1. Harden the box (once)

```bash
ssh root@<ip>
adduser brain && usermod -aG sudo brain          # a non-root user to run as
# from now on: ssh brain@<ip>
sudo ufw default deny incoming && sudo ufw allow OpenSSH
sudo ufw allow 80 && sudo ufw allow 443 && sudo ufw enable
sudo apt update && sudo apt install -y build-essential curl git
```

Port 8787 (the app) is **never** opened to the internet — only the reverse proxy
on the same box reaches it.

## 2. Build the binary

Simplest path — build on the box (the repo pins a GNU toolchain, so no
cross-compile surprises):

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source "$HOME/.cargo/env"
git clone <your-repo> ~/app && cd ~/app     # or scp the source up
cargo build -p brain-server --release
# -> target/release/brain-server
```

Alternatively cross-compile locally to `x86_64-unknown-linux-gnu` and `scp` the
binary — but building on the box is one fewer thing to get wrong the first time.

## 3. Lay out data and content

```bash
sudo mkdir -p /srv/brain/var /srv/brain/content
sudo cp ~/app/target/release/brain-server /usr/local/bin/
sudo cp ~/app/content/*.json /srv/brain/content/      # the syllabus bundles
sudo chown -R brain:brain /srv/brain
```

`var/` is the whole database: `var/logs/` (one append-only op log per user),
`var/blobs/`, `var/accounts.jsonl`. **This directory is the thing you back up.**

## 4. Run it under systemd

`/etc/systemd/system/brain.service`:

```ini
[Unit]
Description=brain sync server
After=network.target

[Service]
User=brain
Environment=BRAIN_ADDR=127.0.0.1:8787
Environment=BRAIN_ROOT=/srv/brain/var
Environment=BRAIN_CONTENT=/srv/brain/content
Environment=BRAIN_THREADS=8
ExecStart=/usr/local/bin/brain-server
Restart=on-failure
# Harden: the process only needs its own data dir.
NoNewPrivileges=true
ProtectSystem=strict
ReadWritePaths=/srv/brain/var
ProtectHome=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload && sudo systemctl enable --now brain
sudo systemctl status brain          # should be active; the boot banner is in the journal
curl -s localhost:8787/v1/health     # from the box itself
```

## 5. TLS + rate limit in front (Caddy)

Caddy gives automatic Let's Encrypt certificates and a one-file config. This
closes two of the three gaps the server printed.

```bash
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update && sudo apt install -y caddy
```

`/etc/caddy/Caddyfile`:

```
api.yourapp.com {
	encode gzip

	# Rate-limit the credential routes — the server has none of its own.
	# (needs the caddy-ratelimit plugin, or do this in nginx; see note below.)
	@auth path /v1/login /v1/signup
	rate_limit @auth {
		zone auth { key {remote_host}; events 10; window 1m }
	}

	reverse_proxy 127.0.0.1:8787
}
```

```bash
sudo systemctl reload caddy
curl -s https://api.yourapp.com/v1/health     # now over TLS from anywhere
```

> **Rate limiting note.** Caddy's `rate_limit` is a plugin (`xcaddy build
> --with github.com/mholt/caddy-ratelimit`). If you don't want a custom Caddy
> build, use nginx with `limit_req_zone`/`limit_req` on `location /v1/login`
> instead — either is fine; the point is that **something** throttles
> `/v1/login` so the Argon2id endpoint can't be hammered.

## 6. Point the app at it

Once `app/lib/net/` exists, it will read a base URL from a build flag, mirroring
the content one:

```bash
flutter build ipa --release \
  --dart-define=BRAIN_API_URL=https://api.yourapp.com \
  --dart-define=BRAIN_SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=BRAIN_SUPABASE_KEY=<anon key>
# ^ Out of date since ADR-0082: the app reads static files from a page host
#   and takes one define instead —
#     --dart-define=BRAIN_CONTENT_URL=https://<user>.github.io/<repo>/content
#   A self-hosted server that wants to serve content to the app must serve
#   those four shapes; `tools/build-content-site.cjs` is what writes them.
```

Content can keep coming from Supabase (public, cached) while ops go to this
server — the spec's "two independent halves, only one needs an account."

## 7. Back up `var/` — this is the users' history

The data is append-only text files, so backup is trivial and safe to run live
(a half-written trailing op is what the core's recovery already tolerates):

```bash
# /etc/cron.daily/brain-backup  (chmod +x)
tar czf /srv/brain/backups/var-$(date +%F).tgz -C /srv/brain var
find /srv/brain/backups -name 'var-*.tgz' -mtime +14 -delete
```

Better: `rsync` or `restic` those tarballs off-box (e.g. to S3/Backblaze)
nightly. A backup on the same disk is not a backup.

## Operate

- **Health:** `GET /v1/health` — wire it to an uptime pinger (UptimeRobot, free).
- **Logs:** `journalctl -u brain -f`. The boot banner restates the config and the
  gaps every start.
- **Deploy a new build:** `systemctl stop brain`, replace the binary, check
  `SCHEMA_VERSION` still matches the app's `expectedSchema`, `systemctl start
  brain`. Brief downtime is fine — the client is offline-first and queues.
- **Never run two.** No horizontal scale over one `BRAIN_ROOT`. If you outgrow
  one box, that is a real architecture change (shard users by directory, or move
  the sequencer), not a second instance.

## If it goes wrong

- **`could not start` on boot.** `BRAIN_ROOT` is not writable by `brain`, or
  `ProtectSystem=strict` is missing the `ReadWritePaths`. Check `journalctl -u brain`.
- **502 from Caddy.** The server isn't up on 8787, or `BRAIN_ADDR` isn't
  `127.0.0.1:8787`. `curl localhost:8787/v1/health` on the box.
- **TLS won't issue.** The A record isn't pointing at the box yet, or 80/443
  are firewalled. Let's Encrypt needs 80 reachable.
- **Schema mismatch after a deploy.** The app is built against a different
  `SCHEMA_VERSION` than the server ships. Roll the binary back or ship the app.
