# LeadFlow

LeadFlow is a Phoenix LiveView SaaS CRM for lead intake, configurable pipelines, round-robin assignment, Android calling workflows, push notifications, and analytics.

## Local Setup

Start PostgreSQL:

```sh
docker compose up -d db
```

Install dependencies, create the database, and build assets:

```sh
mix setup
```

Run migrations if dependencies are already installed:

```sh
mix ecto.migrate
```

Start Phoenix:

```sh
mix phx.server
```

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

## Verification

```sh
mix test
mix assets.build
```

## Planning

See `SAAS_CRM_IMPLEMENTATION_PLAN.md` for the full phase-wise implementation plan.
