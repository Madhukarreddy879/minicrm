# LeadFlow Architecture

LeadFlow is a single Phoenix application that serves the LiveView dashboard and
the JSON API used by the future Android caller app.

## Boundaries

- `LeadFlow.Accounts` owns organizations, users, teams, roles, availability,
  session tokens, API tokens, and audit events for account changes.
- `LeadFlow.Pipelines` owns tenant-defined pipelines and stage ordering.
- `LeadFlow.Leads` owns lead CRUD, source/campaign metadata, stage movement,
  notes, duplicate checks, and custom fields.
- `LeadFlowWeb` is a delivery layer only. LiveViews and controllers call context
  functions and do not own business rules.

## Tenancy

The app uses one PostgreSQL database with row-level application scoping. Tenant
records carry `organization_id`, and context functions take the organization
scope before querying or writing data. API and LiveView boundaries derive that
scope from the authenticated user.

## Runtime

Phoenix, Ecto, PostgreSQL, Oban, PubSub, and LiveView run in the same OTP
release for the MVP. Oban queues are configured for default jobs,
notifications, integrations, and analytics so later phases can add workers
without changing the supervision shape.
