# Shoeshop — CI/CD & Containerization

An automated **build → push → deploy → verify** pipeline for a Spring Boot + MariaDB web shop, built with GitLab CI, Docker and Docker Compose.

> **Scope & attribution.** The application code is an open-source Spring Boot shopping cart by TODO-ORIGINAL-AUTHOR (TODO-ORIGINAL-REPO-URL, license: TODO-LICENSE).
> The DevOps layer in this repository is my work: `Dockerfile`, `docker-compose.yml`, `.gitlab-ci.yml`, database initialization, healthchecks, and this documentation.
> The pipeline itself runs on a self-hosted GitLab; `.gitlab-ci.yml` is included here as a reference (see the screenshot below).

## What this project demonstrates

- A tag-triggered **GitLab CI/CD pipeline** with a self-hosted GitLab Runner
- A **multi-stage Docker build** with a small runtime image, a non-root user and a container `HEALTHCHECK`
- A **Docker Compose** stack (app + MariaDB) with healthchecks, startup ordering, persistent storage and automatic schema initialization
- **Automated post-deploy verification** written in Bash
- **Secret handling** through masked CI/CD variables instead of values stored in the repository

## Architecture

```mermaid
flowchart LR
    A[git tag v0.0.x] --> B[GitLab CI]
    B --> C[Runner on dev-server]
    C -->|1. build and push| D[(Docker registry)]
    C -->|2. pull and compose up| S
    subgraph S[Dev server]
        F[shoeshop-1 - Spring Boot :8081] --> G[(mariadb-1 - MariaDB 10.6)]
    end
    C -->|3. wait for healthy| F
```

## Pipeline

The pipeline runs only when a **git tag** is pushed.

| Stage | What it does |
|---|---|
| `buildandpush` | Builds the image (multi-stage) and pushes it to the private registry, tagged `<git-tag>_<short-commit-sha>` |
| `deploy` | Re-checks out the tagged commit, pulls the image and runs `docker compose up -d` |
| `verify` | Polls the container's health status; if the app does not become healthy, prints the logs and **fails the pipeline** |

Release a new version:

```bash
git tag v0.0.1
git push origin v0.0.1
```

## Repository layout

| File | Purpose |
|---|---|
| `Dockerfile` | Multi-stage build (Maven build stage, Alpine + JRE runtime), non-root user, `HEALTHCHECK` |
| `docker-compose.yml` | App + MariaDB, healthchecks, `depends_on: service_healthy`, named volume |
| `.gitlab-ci.yml` | The three-stage pipeline |
| `shoe_shopdb.sql` | Demo schema and data, loaded automatically on first database start |
| `.env.example` | Template for local runs (copy to `.env`, which is git-ignored) |
| `.dockerignore` | Keeps the build context small |

## Run locally

```bash
cp .env.example .env              # then edit the passwords in .env
docker build -t shoeshop:local .
docker compose up -d
docker compose ps                 # db1 and app-backend should be healthy / running
```

Open <http://localhost:8081>. Admin login: `/admin/login` with the demo account `manager1` / `123` (demo data shipped with the original app).

To start again from an empty database (deletes local data): `docker compose down -v && docker compose up -d`.

## CI/CD setup

Define these in **Settings → CI/CD → Variables**:

| Variable | Notes |
|---|---|
| `REGISTRY_URL`, `REGISTRY_PROJECT` | Registry address and project path |
| `REGISTRY_USER`, `REGISTRY_PASSWORD` | Registry credentials (**masked**) |
| `DB_ROOT_PASSWORD`, `DB_PASSWORD` | MariaDB root password and the application user's password (**masked**) |

The runner needs the tag `dev-server` and access to Docker. If the variables are marked *Protected*, protect the tag pattern `v*` as well, otherwise tag pipelines cannot read them.

## Design decisions

- **Multi-stage build, dependencies cached first:** the runtime image contains only a JRE and the jar; the dependency layer is rebuilt only when `pom.xml` changes.
- **Non-root container user and exec-form `ENTRYPOINT`:** the JVM receives `SIGTERM` on `docker stop` and shuts down cleanly.
- **Images tagged `<tag>_<sha>`, never `latest`:** every deployment is traceable, and a rollback is a redeploy of an older tag.
- **Healthchecks plus `depends_on: service_healthy`:** the app starts only after the database has finished loading its schema.
- **Dedicated database user and no secrets in Git:** credentials come from masked CI/CD variables, `docker login` uses `--password-stdin`, and the database port is published on `127.0.0.1` only.
- **The `deploy` job checks out the tagged commit:** the compose file and SQL used for a deployment always match the image being deployed.

## Lessons learned

- **The database schema must be initialized explicitly.** The app runs with `ddl-auto=none`, so an empty database starts fine but every page fails. Mounting the dump into `/docker-entrypoint-initdb.d` fixes it (it runs only when the data directory is empty).
- **Table names are case-sensitive on Linux.** The entity maps to `Order_Details` while the original dump created `Order_details`. This works on Windows and fails in a Linux container, so the dump was corrected.
- **`restart: always` can hide startup-order problems.** A crash loop looks like "it eventually works"; an explicit healthcheck makes the dependency visible.

## Limitations and next steps

- The application uses Spring Boot 2.2.5 and Java 8, which are end-of-life; CI has no real test stage yet (only the context-load test).
- A single environment, no HTTPS, no monitoring, and rollback is manual.
- The runner has access to the Docker socket, which is a high-privilege setup that is acceptable for a lab but not for production.
- Planned: image vulnerability scanning (Trivy), deployment to a cloud VM behind a reverse proxy with HTTPS, and Prometheus + Grafana monitoring.

## Screenshots
![GitLab pipeline: buildandpush, deploy and verify all passed](docs/pipeline.png)
![GitLab pipeline: stage buildandpush](docs/buildandpush.png)
![GitLab pipeline: stage deploy](docs/deploy.png)
![GitLab pipeline: stage verify](docs/verify.png)

## Credits

Application source: https://devopsedu.vn/. The DevOps configuration and documentation in this repository were written by me.

