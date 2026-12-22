# mcp-integrations

Public monorepo with UltimateLemon's MCP servers. Each server is served under
its own path on `https://mcp.ultimatelemon.eu`: `/perron`, `/moneybird`,
`/postbus`.

## Layout

```
mcps/<name>/   one MCP server: own package.json, Dockerfile, tests, README
```

- Every server is an npm workspace and its own deployable image. Servers do
  not import from each other.
- One `package-lock.json` at the root. Root scripts (`lint`, `typecheck`,
  `build`, `test`, `format`, `format:check`) run in every workspace.
- Docker builds from the repository root:
  `docker build -f mcps/<name>/Dockerfile .`
- Code shared between servers goes to `ultimatelemon/packages`
  (`@ultimatelemon-eu/*`, local `../packages`), not into this repo. Change it
  there, push, and the Publish workflow releases it to npm.
- Shared TypeScript settings: `tsconfig.base.json`. Relative imports use `.ts`
  specifiers, so `node src/server.ts` runs without a build.
- `mcps/perron`, `mcps/moneybird` and `mcps/postbus` were imported with
  `git subtree` from `ultimatelemon/perron`, `HalloSouf/moneybird-mcp` and
  `HalloSouf/postbus-mcp`, history included.
  The old repos stay as they are; changes happen here.

## Servers

| Server      | Path         | Upstream                           | Extra state                          |
| ----------- | ------------ | ---------------------------------- | ------------------------------------ |
| `perron`    | `/perron`    | NS API, OVapi GTFS, deelmobiliteit | Redis (optional), `/app/data` volume |
| `moneybird` | `/moneybird` | Moneybird API                      | none                                 |
| `postbus`   | `/postbus`   | IMAP/SMTP, Gmail API               | SQLite on volume `postbus-data`      |

Env vars per server are in `mcps/<name>/.env.example` and the server's
README.

## Auth: bring your own key

Every server runs on `@ultimatelemon-eu/mcp-http` with `apiKey` set. The
caller sends their own upstream key in `X-Api-Key` (or
`Authorization: Bearer`); the server answers 401 without one and never logs or
stores it. Other per-caller settings are headers too (moneybird:
`X-Moneybird-Access`, `X-Moneybird-Toolsets`, `X-Moneybird-Administration`).
No sessions, no database. claude.ai connectors use "No sign-in" plus request
headers.

A server whose upstream has OAuth can also offer a sign-in (moneybird does):
mcp-http's `oauth` option is a stateless authorization server that seals
clients, codes and tokens with `ENCRYPTION_KEY`, with the upstream token inside
the access token. Settings picked after sign-in arrive as `oauth.settings`; the
moneybird server maps them onto its `X-Moneybird-*` headers, and real headers
win. The cluster must also route `/.well-known/oauth-authorization-server/<name>`
and `/.well-known/oauth-protected-resource/<name>` to the app. Clients come in
through CIMD only (`registration: false`; moneybird trusts `claude.ai` and
`assistent.studiosouf.com` documents): open DCR would let any redirect URI
ride an existing upstream session. Clients without CIMD send a key instead.

A Moneybird approval covers one administration. The moneybird sign-in therefore
puts its own upstream (`src/server/link.ts`) between mcp-http and Moneybird:
Moneybird redirects to `/<name>/oauth/link` (served through mcp-http's
`pages`), where the user approves as many administrations as they like; the
tokens then go to mcp-http as one `mbl1.` bundle, still stateless. The server
picks the token per `administration_id`.

Exception: postbus. A user links several mailboxes, which does not fit in four
headers, so it keeps users and mailboxes in SQLite, with app passwords sealed
by `@ultimatelemon-eu/crypto` under `ENCRYPTION_KEY`, bound to their row. The
operator hands out a token per user with `node dist/cli/add-user.js` in the
container; mcp-http's `apiKey.verify` answers 401 for an unknown one. Rate
limiting (per user) sits in the tool guard.

Decided 10-11-2026: postbus stays self-hosted only. It holds other people's
mail credentials, so it gets no public sign-up and no self-service sign-in.
Our instance on `/postbus` is invite-only (tokens from the operator); anyone
else runs their own. App passwords go in through a one-time link that
`add_mail_account` hands out, never through the chat: Claude refuses to type
passwords into a tool. Keep new postbus features within that model.

Interactive Brokers trading moved out of this repository: `mcps/broker` was
removed on 23-11-2026.

Upstream rate limits: keep one limiter per key when the upstream counts per
key (perron), and one shared limiter when it counts per IP (moneybird).

## Deployment

- Everything runs on the `k8s-hel` cluster in console Project `mcp`
  (namespace `mcp`, Infisical project mcp-integrations, environment `prod`,
  one folder per server). The root of `mcp.ultimatelemon.eu` returns 404.
- App `decisions` (from the `decisions` repository) owns the domain; the other
  servers are `spec.paths` on it: `/perron`, `/moneybird` and its two
  `/.well-known/.../moneybird` paths, and `/garmin`.
- The proxy forwards the path unchanged; the server gets `BASE_PATH=/<name>`
  and mcp-http serves MCP on `/<name>` and `/<name>/mcp`.
- Images: `ghcr.io/ultimatelemon/mcp-<name>`, built per server by GitHub
  Actions only when that server changed. Apps follow `:latest` themselves.
- CI: `code-quality.yml` on pull requests; `<name>-deployment.yml` per server
  calls it as `quality`, then publishes. All on `ultimatelemon/shared-actions`
  `@v2`, on GitHub-hosted runners (`runs-on: ubuntu-latest`,
  `container-image: ''`, `buildkit-endpoint: ''`): the cluster runners admit
  private repositories only.
- postbus keeps SQLite on a volume, which Apps do not have yet, so it is a
  hand-made Deployment `postbus` with PVC `postbus-data` on `/data`, Service
  `postbus` and its own HTTPRoute for `/postbus`. It does not follow
  `:latest`: after a push run
  `kubectl -n mcp rollout restart deploy/postbus`. It has no backup yet.
- perron runs without Redis and keeps its timetable cache in the pod.
- garmin (`upstream/garmin`) is the third-party Taxuspt/garmin_mcp on a pinned
  commit, App `garmin-mcp` on port 8000, behind App `garmin`: a Caddy gate
  that checks `GARMIN_BASIC_AUTH` (`user:bcrypt`) and maps `/garmin` to
  `/mcp` (ADR-0021). Its Garmin tokens come from `GARMIN_TOKEN_B64` (a base64
  tar.gz of the token directory) at every start; refreshed tokens are not
  written back, so expired ones need `garmin-mcp-auth --force-reauth` in the
  pod and a new `GARMIN_TOKEN_B64`.

## Node 26 and install scripts

npm on Node 26 skips dependency install scripts unless they are listed under
`allowScripts` in the root `package.json`. Approve new ones with
`npm install-scripts approve --no-allow-scripts-pin <pkg>`.

## Adding a server

1. `mcps/<name>/` with `lint`, `typecheck`, `build`, `test`, `format`
   scripts, `.prettierrc` → `"@ultimatelemon-eu/prettier-config"`.
2. Dockerfile on `node:26-alpine` and a
   `/healthz` check under the base path.
3. Start it with `startMcpHttpServer` from `@ultimatelemon-eu/mcp-http`, with
   `basePath` from `BASE_PATH` and `apiKey` set.
4. Add it to the root README, copy a `<name>-deployment.yml`, and add an
   App in Project `mcp` plus a path on App `decisions`.
