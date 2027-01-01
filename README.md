# server-workflows

Build one Docker component from a repository on GitHub Actions. Run a private worker, a queue consumer or a service with an optional HTTPS probe. The server pulls a prebuilt GHCR image. No inbound application port is required.

## First worker

1. Put a Dockerfile and the worker in `workers/notifications/` in the calling repository. Copy [the caller](examples/notifications.yml) into its `.github/workflows/notifications.yml`. The example pins a full commit SHA. Review that version before passing secrets. The caller decides when to run. Use a separate test job and `needs` for language-specific tests.
2. Run manually on main with NOTIFICATIONS_DEPLOY unset. The example publishes `ghcr.io/<owner>/<repo>-notifications:main` plus a full commit tag. Check package visibility and grant the server read access.
3. In Dokploy create a Docker application tracking that exact :main image. Set one replica, no domain and no published ports. Configure runtime credentials and the internal database connection in Dokploy. Keep PostgreSQL and persistent volumes separate from worker releases.
4. Set caller variable NOTIFICATIONS_APP_ID and the secrets listed in the example. DOKPLOY_HOST is a bare HTTPS hostname. DOKPLOY_IP optionally overrides DNS while preserving TLS. Use an application-scoped key. For private networking set TS_TAGS and both OAuth secrets. Allow the runner to reach only the required control endpoint. Omit Discord to disable messages.
5. Set NOTIFICATIONS_DEPLOY to true and rerun on main. Check the first heartbeat or processed test event before enabling real delivery. Use idempotent jobs and a durable queue so restarts and overlapping rollouts do not duplicate sends.

## Interface

| Input | Default | Purpose |
| --- | --- | --- |
| service | required | Unique lowercase name per workload |
| mode | check | check builds only, publish adds GHCR, deploy adds a Dokploy application request |
| context / dockerfile | . / Dockerfile | Both paths are relative to the caller checkout |
| target | empty | Optional Dockerfile stage |
| smoke | empty | Offline command inside the built image using /bin/sh, no production secrets |
| package / channel | repo-service / main | GHCR package under the caller owner and moving tag |
| release_branch | main | Only push and manual runs on this branch may publish |
| app_id / ts_tags | empty | Dokploy application ID and optional Tailscale tags |
| health_url | empty | Optional HTTPS JSON probe returning status ok and revision equal to the full Git SHA |

Use contents read for checks. Add packages write only for trusted publication jobs. Never pass deployment secrets to untrusted pull requests. The private network job does not check out caller code. Do not copy secrets into Docker build contexts.

For a shared workspace, set context to the repository root and include shared code and lockfiles in the caller path filter. Limit COPY instructions and use .dockerignore. Give every workload its own image and channel combination. Serialize changes to each application through one caller. A moving tag can advance before an asynchronous deployment finishes.

Outputs are image (SHA-tagged reference) and rollout (requested or verified). Requested means HTTP acceptance only. For HTTP verification, consume ARG REVISION in the Dockerfile and return it at runtime. For private workers use a queue heartbeat or an outbound push monitor. A successful build alone says nothing about database access or delivery.

To roll back, select the previous full SHA image in Dokploy and redeploy. Restore the channel tag before resuming automation. No migrations, volume pruning, database creation or automatic rollback occur here.

## Checks

The test workflow builds a subdirectory worker and a shared-context stage without publishing. It exercises release guards and simulated Dokploy responses. No real credentials are used.
