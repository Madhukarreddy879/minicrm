# LeadFlow SaaS CRM And Android Calling App Implementation Plan

## 1. Product Goal

Build LeadFlow, a multi-tenant SaaS CRM for lead intake, configurable pipelines, round-robin lead assignment, Android-based calling with call duration and disposition capture, push notifications, analytics, and extensible lead-source integrations such as webforms and Meta Lead Ads.

The first MVP version should focus on:

- Phoenix LiveView dashboard for all backend/admin screens.
- JSON API from the same Phoenix app for the Android app.
- Native Android app for telecallers using their own SIM numbers.
- Push notifications when leads are assigned.
- Flexible tenant-specific pipelines and fields.
- Round-robin assignment with enough structure to support weighted rules later.
- Analytics based on leads, assignments, call attempts, dispositions, and conversions.

## 2. Confirmed Product Decisions

- Product name: LeadFlow.
- Initial deployment target: local development only.
- Backend framework: Elixir Phoenix.
- Dashboard approach: Phoenix LiveView only, no React dashboard.
- Android approach: native Kotlin app.
- Telecaller calling method: user's own SIM number.
- Calling requirement for MVP: call duration after call ends plus disposition.
- SaaS model: multi-tenant CRM, billing deferred until later.
- Tenant customization: each organization can configure its own pipeline stages.
- UI/UX priority: dashboard and app screens must look polished, modern, professional, and product-ready from the start.

Default implementation names unless changed before scaffolding:

- Phoenix OTP app: `leadflow`.
- Main Elixir namespace: `LeadFlow`.
- Phoenix web namespace: `LeadFlowWeb`.
- Local database: `leadflow_dev`, `leadflow_test`.
- Android package placeholder: `com.leadflow.app`.

## 3. UI/UX Product Standard

LeadFlow should feel like a serious modern SaaS product, not a generated admin panel. The interface should be clean, sharp, fast to scan, and visually polished while staying practical for CRM operations.

### 3.1 Dashboard Design Direction

The dashboard should use a quiet, professional operational layout:

- Persistent left sidebar for main modules.
- Top bar with organization, search, quick actions, notifications, and user menu.
- Dense but readable lead tables.
- Strong filtering and saved views.
- Clear status badges and pipeline stage indicators.
- High-quality empty states.
- Fast modal/drawer workflows for create/edit actions.
- Lead detail page with timeline, call history, notes, assignments, and follow-ups.
- Analytics pages with cards, charts, tables, and clear date/source/team filters.

The UI should avoid looking like a basic scaffold. Generated LiveView screens should be treated only as a starting point and then replaced with custom polished layouts.

### 3.2 Visual System

Use a consistent visual system across every LiveView screen:

- Typography scale for page titles, section headings, table text, and metadata.
- Color palette with neutral base, strong primary color, clear semantic colors, and controlled accent use.
- Standard spacing scale.
- Consistent radius, borders, shadows, and focus states.
- Professional icons for navigation and actions.
- Clear button hierarchy: primary, secondary, ghost, destructive.
- Consistent badges for stages, call outcomes, source, priority, and assignment state.
- Responsive layouts for laptop and desktop first, with tablet-safe behavior.

Recommended visual personality:

- Sleek.
- Confident.
- CRM-focused.
- High contrast where it improves scanning.
- No decorative clutter.
- No generic marketing-style dashboard sections.

### 3.3 Key Dashboard Screens To Polish

Highest design priority:

- Login screen.
- Main dashboard overview.
- Lead list.
- Lead detail.
- Pipeline builder.
- Assignment rule builder.
- Caller analytics.
- Source/campaign analytics.
- User/team management.
- Integration setup screens.

Every screen should include loading, empty, error, and permission-denied states where relevant.

### 3.4 Android Design Direction

The Android app should be fast, minimal, and caller-focused:

- Assigned leads as the first screen after login.
- Clear priority and follow-up indicators.
- Large call action on lead detail.
- Smooth after-call disposition flow.
- Minimal typing during calling workflow.
- Push notification deep link directly to lead detail.
- Offline/pending-sync indicators.
- Clean profile/availability control.

Android should not mirror the full dashboard. It should focus on telecaller execution.

### 3.5 UX Quality Bar

A feature is not complete until:

- It has a polished visual layout.
- It has clear empty states.
- It handles loading and errors.
- It has tenant-safe permissions.
- It works with realistic data volume.
- It avoids cramped or confusing forms.
- It is efficient for repeated daily use.

## 4. Recommended Stack

### Backend And Dashboard

- Language/framework: Elixir, Phoenix, Phoenix LiveView.
- Database: PostgreSQL.
- ORM/query layer: Ecto.
- Background jobs: Oban.
- Realtime dashboard updates: Phoenix PubSub and LiveView.
- API format: JSON over HTTPS.
- Auth:
  - Browser dashboard: Phoenix session cookies.
  - Android API: bearer token auth.
- Deployment target: single Phoenix release initially, split workers/web nodes later if needed.

### Android

- Language: Kotlin.
- UI: Jetpack Compose.
- Architecture: ViewModel, Repository, Use Case where needed.
- Networking: Retrofit or Ktor Client.
- Local persistence: Room.
- Token/session storage: Jetpack DataStore.
- Background sync: WorkManager.
- Push notifications: Firebase Cloud Messaging.
- Crash reporting: Firebase Crashlytics.

### Integrations

- Push: Firebase Cloud Messaging HTTP v1 API.
- Meta Lead Ads: Meta OAuth, Page/Form selection, leadgen webhooks, Graph API lead retrieval.
- Webforms: hosted CRM forms and public API/webhook endpoints.

## 5. High-Level Architecture

```txt
Android App
  |
  | HTTPS JSON API
  v
Phoenix App
  |-- LiveView dashboard
  |-- JSON API controllers
  |-- Shared business contexts
  |-- Oban workers
  |-- Phoenix PubSub
  v
PostgreSQL

External Services
  |-- Firebase Cloud Messaging
  |-- Meta Lead Ads
  |-- Webform submissions
```

The dashboard and Android API must reuse the same domain functions. LiveView modules should not contain business rules. API controllers should not contain business rules. Business behavior should live inside contexts such as `Accounts`, `Leads`, `Assignments`, `Calling`, `Notifications`, `Analytics`, and `Integrations`.

## 6. Core Domain Contexts

### 6.1 Accounts

Responsibilities:

- Organization users.
- Login and password management.
- Role assignment.
- User status and availability.
- Android API token/session handling.

Main roles:

- Owner: full control over tenant.
- Admin: manage CRM configuration and users.
- Manager: manage team, leads, reports.
- Telecaller: use Android app and limited dashboard if required.

### 6.2 Tenants

Responsibilities:

- SaaS organizations.
- Organization settings.
- Tenant isolation helpers.
- Default setup when a tenant is created.

Every business table must include `organization_id` unless it is truly global.

### 6.3 Leads

Responsibilities:

- Lead CRUD.
- Lead timeline.
- Lead source tracking.
- Duplicate detection.
- Custom fields.
- Pipeline and stage transitions.
- Import from CSV/API/forms/integrations.

### 6.4 Pipelines

Responsibilities:

- Tenant-specific pipelines.
- Tenant-specific stages.
- Stage ordering.
- Stage category mapping for analytics.
- Default pipeline templates.

Example stage categories:

- new
- active
- follow_up
- won
- lost

The visible stage names should be tenant-controlled. Analytics should depend on stable stage categories, not hardcoded stage labels.

### 6.5 Assignments

Responsibilities:

- Round-robin rules.
- Team-based assignment.
- Source/campaign-specific assignment.
- Caller availability checks.
- Max active lead limit.
- Reassignment rules.
- Assignment audit trail.

### 6.6 Calling

Responsibilities:

- Call attempt lifecycle.
- Call duration.
- Disposition.
- Notes.
- Follow-up scheduling after calls.
- Caller performance metrics.

The MVP should track app-initiated calls and call duration measured by the Android app where Android permits reliable call-state observation. Do not depend on restricted Android call-log permissions for the MVP.

### 6.7 Notifications

Responsibilities:

- Android device token registration.
- Push notification jobs.
- Notification delivery logs.
- Follow-up reminders.
- Assignment alerts.

### 6.8 Analytics

Responsibilities:

- Lead source reports.
- Campaign reports.
- Caller reports.
- Team reports.
- Conversion funnel.
- First response time.
- Follow-up overdue metrics.

Start with PostgreSQL queries and materialized/reporting views only where needed.

### 6.9 Integrations

Responsibilities:

- Webform endpoints.
- Meta OAuth.
- Meta Page/Form configuration.
- Meta leadgen webhook receiver.
- Field mapping.
- Integration event logging.
- Retry and error visibility.

## 7. Initial Database Plan

### Tenant And Account Tables

- `organizations`
- `users`
- `user_tokens`
- `teams`
- `team_members`
- `roles` or enum-backed role field
- `organization_settings`

### CRM Tables

- `pipelines`
- `pipeline_stages`
- `lead_sources`
- `campaigns`
- `leads`
- `lead_custom_field_definitions`
- `lead_custom_field_values`
- `lead_stage_changes`
- `lead_notes`
- `lead_imports`
- `lead_duplicates`

### Assignment Tables

- `assignment_rules`
- `assignment_rule_filters`
- `assignment_pointers`
- `lead_assignments`
- `assignment_events`

### Calling Tables

- `call_attempts`
- `call_dispositions`
- `follow_ups`

### Notification Tables

- `device_tokens`
- `notification_logs`
- `notification_preferences`

### Integration Tables

- `integration_accounts`
- `integration_sources`
- `integration_field_mappings`
- `integration_webhook_events`
- `integration_errors`

### Audit Tables

- `audit_logs`

## 8. Multi-Tenant Rules

Use single database, row-level tenant scoping.

Rules:

- Every tenant-owned record has `organization_id`.
- Every query must be scoped by current organization.
- API tokens must resolve both user and organization.
- LiveView session must load current user and current organization.
- Unique constraints should usually include `organization_id`.
- Imports, integrations, and background jobs must carry `organization_id`.
- Oban jobs must never infer tenant from global state.

Suggested examples:

```elixir
unique_index(:pipelines, [:organization_id, :name])
index(:leads, [:organization_id, :phone])
index(:lead_assignments, [:organization_id, :assigned_user_id])
```

## 9. Phase-Wise Roadmap

## Phase 0: Product Definition And Technical Foundation

Goal: finalize the exact MVP boundaries and create the Phoenix and Android foundations.

Backend tasks:

- Create Phoenix app with LiveView, Ecto, PostgreSQL.
- Configure dev/test environments for local development.
- Add production config placeholders without making production deployment part of the first milestone.
- Add Oban.
- Add polished base layout and navigation.
- Create the first LeadFlow design system tokens for colors, spacing, typography, buttons, cards, tables, badges, forms, and empty states.
- Create reusable LiveView components for dashboard shell, page headers, metric cards, filters, tables, drawers, modals, badges, and action menus.
- Add test setup.
- Add code quality tooling.
- Define project conventions for contexts, LiveViews, API controllers, and workers.

Android tasks:

- Create Kotlin Android project.
- Configure Jetpack Compose.
- Add navigation structure.
- Add Retrofit or Ktor.
- Add DataStore.
- Add Room.
- Add Firebase skeleton.

Deliverables:

- Running Phoenix app.
- Running Android app shell.
- Basic health page.
- Basic API health endpoint.
- First polished dashboard shell.
- First reusable LeadFlow UI component set.
- Initial architecture document.

Acceptance criteria:

- Phoenix app starts locally.
- PostgreSQL migrations run.
- Android app builds.
- Test command runs on both projects.
- Dashboard shell looks product-grade before feature screens are built.
- New LiveView screens can reuse standard LeadFlow components instead of raw generated scaffold UI.

Estimated duration: 1 week.

## Phase 1: SaaS Tenancy, Authentication, Users, And Teams

Goal: create the foundation for a multi-company SaaS CRM.

Backend tasks:

- Create `organizations`.
- Create user auth for dashboard.
- Add Android API token login.
- Add roles: owner, admin, manager, telecaller.
- Add teams and team members.
- Add user active/inactive state.
- Add telecaller availability state.
- Add tenant-safe query helpers.
- Add audit logging for user/team changes.

LiveView screens:

- Login.
- Organization switch/profile if needed.
- Users list.
- User create/edit.
- Teams list.
- Team create/edit.
- Team member assignment.

Android API endpoints:

- `POST /api/v1/sessions`
- `DELETE /api/v1/sessions`
- `GET /api/v1/me`
- `PATCH /api/v1/me/availability`

Suggested API response:

```json
{
  "data": {
    "id": "user_uuid",
    "organization_id": "org_uuid",
    "name": "Caller Name",
    "role": "telecaller",
    "available": true
  }
}
```

Tests:

- User auth tests.
- API token tests.
- Tenant isolation tests.
- Role permission tests.

Acceptance criteria:

- Admin can create teams and telecallers.
- Telecaller can log in on Android using API auth.
- Telecaller cannot access another organization.

Estimated duration: 1 to 2 weeks.

## Phase 2: Configurable Pipelines And Lead Core

Goal: build tenant-configurable lead management.

Backend tasks:

- Create pipelines.
- Create pipeline stages.
- Add default pipeline for new organizations.
- Create leads.
- Support lead contact details.
- Support lead source and campaign fields.
- Add custom field definitions.
- Add custom field values.
- Add lead timeline.
- Add lead notes.
- Add duplicate detection by phone/email inside organization.

LiveView screens:

- Pipeline builder.
- Stage reorder screen.
- Lead list with filters.
- Lead create/edit.
- Lead detail.
- Lead timeline.
- Custom field settings.

Android API endpoints:

- `GET /api/v1/leads/assigned`
- `GET /api/v1/leads/:id`
- `PATCH /api/v1/leads/:id/stage`
- `POST /api/v1/leads/:id/notes`

Lead list filters:

- stage
- assigned user
- team
- source
- campaign
- date range
- search by name/phone/email

Tests:

- Pipeline creation.
- Stage ordering.
- Lead creation.
- Custom field validation.
- Tenant isolation.
- Duplicate detection.

Acceptance criteria:

- Each organization can configure its own pipeline stages.
- Leads can move between stages.
- Lead history records stage changes.
- Custom fields work without code changes.

Estimated duration: 2 weeks.

## Phase 3: Lead Import And Manual Assignment

Goal: allow admins/managers to load leads and assign them manually before automation.

Backend tasks:

- CSV upload and parsing.
- Column mapping.
- Import preview.
- Import validation.
- Duplicate detection during import.
- Manual assignment to user/team.
- Import event history.

LiveView screens:

- Lead import upload.
- Field mapping.
- Import preview.
- Import result screen.
- Manual assignment modal.

Tests:

- CSV parser tests.
- Import validation tests.
- Duplicate handling tests.
- Manual assignment tests.

Acceptance criteria:

- Admin can import leads from CSV.
- Invalid rows are reported clearly.
- Duplicate rows do not silently create bad data.
- Manager can assign leads manually.

Estimated duration: 1 to 2 weeks.

## Phase 4: Round-Robin Assignment Engine

Goal: distribute new leads automatically across telecallers.

Backend tasks:

- Create assignment rules.
- Add team-based round robin.
- Add filters by source, campaign, city, product, and pipeline.
- Add caller availability check.
- Add max active leads per caller.
- Add assignment pointer per rule/team.
- Add transactional assignment to avoid race conditions.
- Add assignment event audit.
- Add reassignment for stale untouched leads.

LiveView screens:

- Assignment rules list.
- Rule create/edit.
- Rule priority ordering.
- Rule test/simulation view.
- Assignment event log.

Assignment algorithm v1:

1. Lead enters system.
2. Find active assignment rule matching organization and lead attributes.
3. Resolve eligible team.
4. Load active and available telecallers.
5. Remove callers over max active lead limit.
6. Use assignment pointer to select next caller.
7. Create `lead_assignment`.
8. Move pointer forward.
9. Enqueue push notification job.
10. Broadcast dashboard update.

Tests:

- Round-robin ordering.
- Skipping inactive users.
- Skipping unavailable users.
- Max active lead limit.
- Concurrent assignment safety.
- Reassignment rules.

Acceptance criteria:

- New leads are distributed evenly.
- Assignment is race-safe.
- Managers can see why a lead was assigned to a caller.
- Push job is enqueued after assignment.

Estimated duration: 2 weeks.

## Phase 5: Android Lead Workflow MVP

Goal: give telecallers a usable mobile workflow.

Android tasks:

- Login screen.
- Session persistence.
- Assigned leads list.
- Lead detail screen.
- Lead timeline summary.
- Call button.
- Notes screen.
- Stage update.
- Follow-up scheduling.
- Offline cache for assigned leads.
- Sync pending actions with WorkManager.

Backend API tasks:

- Assigned leads endpoint.
- Lead detail endpoint.
- Notes endpoint.
- Stage update endpoint.
- Follow-up endpoint.
- API pagination.
- API error format.

Android screens:

- Login.
- Today/Assigned leads.
- Lead detail.
- Call disposition.
- Add note.
- Follow-up schedule.
- Settings/profile.

API error format:

```json
{
  "errors": {
    "message": "Lead not found",
    "code": "not_found"
  }
}
```

Tests:

- Android unit tests for repositories.
- API controller tests.
- Auth failure tests.
- Offline queue tests.

Acceptance criteria:

- Telecaller can log in.
- Telecaller sees only assigned leads.
- Telecaller can update lead stage and add notes.
- App handles basic offline/poor-network situations.

Estimated duration: 2 to 3 weeks.

## Phase 6: Push Notifications

Goal: notify telecallers when leads are assigned or follow-ups are due.

Backend tasks:

- Store Android FCM device tokens.
- Add token create/update endpoint.
- Add token invalidation handling.
- Add `SendPushNotificationWorker`.
- Add notification logs.
- Add notification preferences.
- Add assignment notification trigger.
- Add follow-up reminder trigger.

Android tasks:

- Configure Firebase.
- Implement `FirebaseMessagingService`.
- Capture FCM token.
- Send token to backend.
- Handle token refresh.
- Show notification for assigned lead.
- Deep link notification tap to lead detail.
- Request Android notification permission where required.

API endpoints:

- `POST /api/v1/device-tokens`
- `DELETE /api/v1/device-tokens/:id`

Notification payload:

```json
{
  "type": "lead_assigned",
  "lead_id": "lead_uuid",
  "assignment_id": "assignment_uuid"
}
```

Tests:

- Device token registration.
- Push job creation.
- Push payload formatting.
- Notification log update.
- Android notification routing.

Acceptance criteria:

- Telecaller receives push after new lead assignment.
- Tapping notification opens the correct lead.
- If notification fails, failure is logged.
- Android syncs lead details from API after notification tap.

Estimated duration: 1 week.

## Phase 7: Calling, Duration, And Disposition

Goal: track calls made from the Android app using the telecaller own SIM number.

Backend tasks:

- Create call attempts.
- Start call attempt endpoint.
- Complete call attempt endpoint.
- Disposition endpoint.
- Add call attempt to lead timeline.
- Add follow-up creation from disposition.
- Add call disposition settings per organization.

Android tasks:

- Start call attempt before launching dialer.
- Launch phone dialer or call intent.
- Track call start/end where permitted.
- Calculate duration.
- Show disposition screen after call ends.
- Submit call result to backend.
- Allow manual duration correction if needed.
- Handle abandoned attempts.

API endpoints:

- `POST /api/v1/call-attempts`
- `PATCH /api/v1/call-attempts/:id/start`
- `PATCH /api/v1/call-attempts/:id/complete`
- `PATCH /api/v1/call-attempts/:id/disposition`

Disposition fields:

- connected
- not_picked
- busy
- switched_off
- wrong_number
- interested
- follow_up
- converted
- not_interested

Important constraint:

- Do not rely on Android call-log access for MVP.
- Track app-initiated calls and duration using call-state observation where available.
- Provide manual fallback when exact duration is unavailable.
- Add cloud telephony later if guaranteed call duration and recordings become mandatory.

Tests:

- Call attempt lifecycle.
- Duration calculation.
- Disposition validation.
- Follow-up creation.
- Timeline entry creation.

Acceptance criteria:

- Call attempt is created before call.
- Duration is captured after call when available.
- Caller must submit disposition.
- Managers can see call history on lead detail.

Estimated duration: 2 weeks.

## Phase 8: Follow-Ups And Task Management

Goal: make caller follow-up work reliable.

Backend tasks:

- Create follow-ups.
- Add due date/time.
- Add assigned user.
- Add status: open, completed, missed, cancelled.
- Add reminders through Oban.
- Add overdue calculation.
- Add follow-up completion from Android and dashboard.

LiveView screens:

- Follow-up calendar/list.
- Overdue follow-ups.
- User/team follow-up report.

Android screens:

- Today follow-ups.
- Follow-up detail.
- Complete/reschedule follow-up.

Tests:

- Follow-up creation.
- Reminder scheduling.
- Overdue status.
- Tenant isolation.

Acceptance criteria:

- Callers can schedule follow-ups.
- Callers receive reminder notifications.
- Managers can see overdue follow-ups.

Estimated duration: 1 week.

## Phase 9: Analytics And Reporting

Goal: make CRM performance visible to managers and admins.

Backend tasks:

- Define analytics queries.
- Add report filters.
- Add date grouping.
- Add source/campaign grouping.
- Add user/team grouping.
- Add export to CSV.
- Add performance indexes.

LiveView dashboards:

- Overview dashboard.
- Lead funnel report.
- Caller performance report.
- Team performance report.
- Source/campaign report.
- Follow-up overdue report.
- First response time report.

Metrics:

- Total leads.
- New leads by source.
- Assigned leads.
- Contacted leads.
- Connected calls.
- Call attempts per caller.
- Average call duration.
- First response time.
- Follow-ups due/overdue.
- Conversion rate.
- Lost rate.
- Campaign-wise conversion.

Tests:

- Analytics query tests.
- Date range tests.
- Tenant isolation tests.
- CSV export tests.

Acceptance criteria:

- Manager can filter reports by date, source, campaign, team, and caller.
- Reports do not leak data across organizations.
- Dashboard numbers match raw lead/call data.

Estimated duration: 2 weeks.

## Phase 10: Webforms And Public Lead Capture API

Goal: allow customers to collect leads from their own websites and external systems.

Backend tasks:

- Create webform definitions.
- Generate public form endpoint.
- Add API key support.
- Add spam protection/rate limiting.
- Add field mapping.
- Add source/campaign tagging.
- Enqueue assignment after lead creation.
- Add integration event logs.

LiveView screens:

- Webforms list.
- Form builder.
- Embed code screen.
- Field mapping.
- Submission logs.
- API key management.

Public endpoints:

- `POST /public/forms/:form_key/submissions`
- `POST /api/public/v1/leads`

Tests:

- Form submission.
- API key auth.
- Rate limiting.
- Field mapping.
- Automatic assignment after submission.

Acceptance criteria:

- Admin can create a webform.
- Website can submit leads into CRM.
- Submitted leads are assigned automatically.
- Integration errors are visible.

Estimated duration: 2 weeks.

## Phase 11: Meta Lead Ads Integration

Goal: import leads automatically from Meta Lead Ads campaigns.

Backend tasks:

- Configure Meta app credentials.
- Implement Meta OAuth.
- Store integration account tokens securely.
- Fetch Pages.
- Fetch Lead Forms.
- Let admin connect form to CRM source/pipeline.
- Implement webhook verification endpoint.
- Receive leadgen webhook events.
- Fetch full lead by `leadgen_id`.
- Map Meta fields to CRM fields.
- Create CRM lead.
- Enqueue assignment.
- Log raw webhook event and processing result.
- Add retry for failed events.

LiveView screens:

- Meta integration setup.
- Connected pages.
- Connected forms.
- Field mapping.
- Webhook event logs.
- Error/retry screen.

Webhook endpoints:

- `GET /integrations/meta/webhook`
- `POST /integrations/meta/webhook`

Tests:

- OAuth callback handling.
- Webhook verification.
- Webhook signature validation where applicable.
- Lead retrieval mock.
- Field mapping.
- Duplicate handling.
- Assignment trigger.

Acceptance criteria:

- Admin can connect Meta account.
- Admin can select Page and Lead Form.
- New Meta leads enter CRM automatically.
- Meta leads are assigned using configured rules.
- Failed webhook events are visible and retryable.

Estimated duration: 2 to 3 weeks, not including Meta app review waiting time.

## Phase 12: Automation And Extensibility

Goal: make the platform flexible for different customer workflows.

Backend tasks:

- Add automation rule engine.
- Add triggers:
  - lead created
  - lead assigned
  - stage changed
  - call disposition submitted
  - follow-up overdue
- Add actions:
  - assign to team/user
  - move stage
  - create follow-up
  - send push notification
  - send webhook
- Add outbound webhooks.
- Add custom lead sources.
- Add integration framework conventions.

LiveView screens:

- Automation rules list.
- Rule builder.
- Outbound webhooks.
- Webhook logs.

Tests:

- Rule matching.
- Action execution.
- Duplicate prevention.
- Webhook delivery retries.

Acceptance criteria:

- Admin can configure basic automations without code changes.
- Integrations can be added using a repeatable pattern.
- Outbound webhook failures are logged and retried.

Estimated duration: 2 weeks.

## Phase 13: Hardening, Security, QA, And Production Readiness

Goal: make the MVP production-ready.

Backend tasks:

- Add permission checks across LiveView and API.
- Add rate limiting for public endpoints.
- Add audit logging for sensitive actions.
- Add secure headers and CSRF protections.
- Add API request logging.
- Add structured error handling.
- Add database indexes.
- Add backup strategy.
- Add seed/demo data.
- Add production config.
- Add observability.

Android tasks:

- Crashlytics.
- Network failure handling.
- Session expiry handling.
- Offline sync conflict handling.
- Release build signing.
- QA test build distribution.

Testing tasks:

- Backend unit tests.
- Backend integration tests.
- LiveView tests for critical flows.
- API tests.
- Android unit tests.
- Android instrumentation tests for critical screens.
- Manual QA checklist.

Acceptance criteria:

- No cross-tenant data leakage in tests.
- Core flows pass end-to-end QA.
- Local setup can be repeated from documented steps.
- Production deployment notes exist for later implementation.
- Android app can be distributed to testers.

Estimated duration: 2 weeks.

## Phase 14: Post-MVP Enhancements

These should be planned after the core CRM is usable.

- Billing and subscription plans.
- Cloud telephony for guaranteed call duration, recordings, and call masking.
- WhatsApp integration.
- Google Ads lead form integration.
- IndiaMART/Justdial integrations.
- Email/SMS follow-up campaigns.
- Advanced scoring.
- AI call note summarization if call recordings become available.
- Advanced permissions.
- White-label tenant branding.
- Mobile manager app.
- Data warehouse or ClickHouse for high-volume analytics.

## 10. Suggested MVP Scope

The MVP should include:

- Multi-tenant organizations.
- Users, roles, teams.
- Tenant-configurable pipelines.
- Lead CRUD.
- CSV import.
- Manual assignment.
- Round-robin assignment.
- Android login.
- Android assigned leads.
- Android call attempt, duration, disposition.
- Push notifications for assigned leads.
- Follow-ups.
- Basic analytics.
- Webforms.

The MVP should exclude:

- Billing.
- Call recording.
- Call masking.
- Full automation builder.
- Meta integration if launch speed is more important than marketing automation.
- Advanced reporting warehouse.

## 11. Recommended Build Order

Build order should optimize for usable end-to-end value:

1. Phoenix foundation.
2. Auth and tenancy.
3. Users and teams.
4. Pipelines and leads.
5. Assignment engine.
6. Android assigned lead workflow.
7. Push notifications.
8. Calling and disposition.
9. Follow-ups.
10. Analytics.
11. Webforms.
12. Meta Lead Ads.

This order lets you test the full workflow early:

```txt
Lead created -> assigned by round robin -> caller receives push -> caller calls -> disposition saved -> analytics updated
```

## 12. Key API Endpoints For Android

```txt
POST   /api/v1/sessions
DELETE /api/v1/sessions
GET    /api/v1/me
PATCH  /api/v1/me/availability

GET    /api/v1/leads/assigned
GET    /api/v1/leads/:id
PATCH  /api/v1/leads/:id/stage
POST   /api/v1/leads/:id/notes

POST   /api/v1/call-attempts
PATCH  /api/v1/call-attempts/:id/start
PATCH  /api/v1/call-attempts/:id/complete
PATCH  /api/v1/call-attempts/:id/disposition

GET    /api/v1/follow-ups
POST   /api/v1/follow-ups
PATCH  /api/v1/follow-ups/:id
PATCH  /api/v1/follow-ups/:id/complete

POST   /api/v1/device-tokens
DELETE /api/v1/device-tokens/:id
```

## 13. Main LiveView Screens

```txt
/dashboard
/leads
/leads/:id
/leads/imports
/pipelines
/pipelines/:id
/teams
/users
/assignment-rules
/follow-ups
/analytics/overview
/analytics/callers
/analytics/sources
/integrations
/integrations/webforms
/integrations/meta
/settings
```

## 14. Testing Strategy

### Backend

- Context tests for business logic.
- Controller tests for Android API.
- LiveView tests for critical dashboard workflows.
- Oban worker tests.
- Tenant isolation tests for every context.
- Assignment concurrency tests.
- Integration webhook tests with fixtures.

### Android

- ViewModel tests.
- Repository tests.
- API client tests with mock server.
- Room DAO tests.
- Compose screen smoke tests.
- Notification deep link tests.
- Manual device tests for call duration behavior across Android versions.

## 15. Deployment Plan

Initial local deployment:

- Phoenix app running locally with `mix phx.server`.
- PostgreSQL running locally.
- Oban running inside the same Phoenix app.
- Android app connected to local API through emulator/device networking.
- Local seed/demo data for realistic UI testing.
- Local environment variables for secrets.
- Firebase project can be configured later; push schema and token endpoints can be built first.

Later production deployment:

- Phoenix release running web, API, and Oban workers.
- Managed PostgreSQL database.
- HTTPS through reverse proxy or platform load balancer.
- Firebase project for Android push.
- Runtime environment variables for secrets.

Later scaling:

- Separate Phoenix web/API nodes from Oban worker nodes.
- Add read replicas for reporting if needed.
- Add object storage for file uploads.
- Add dedicated analytics store if PostgreSQL reporting becomes slow.

## 16. Operational Requirements

Minimum production monitoring:

- Application errors.
- Oban job failures.
- API latency.
- Database CPU and slow queries.
- Push notification failure rates.
- Meta webhook failure rates.
- Android crash rate.

Minimum admin tools:

- Retry failed integration events.
- Retry failed push notifications where useful.
- View assignment event history.
- View user activity.
- Export leads and reports.

## 17. Security Requirements

- HTTPS only.
- Password hashing using Phoenix recommended auth setup.
- Bearer tokens stored hashed server-side.
- Android stores tokens in DataStore.
- Tenant scoping on every query.
- Permission checks on every LiveView and API action.
- Public form endpoints rate limited.
- Integration tokens encrypted or protected through runtime secret management.
- Audit logs for user, assignment rule, integration, and pipeline changes.
- No cross-tenant analytics.

## 18. Main Risks And Mitigations

### Android Call Duration Reliability

Risk:

- Android restrictions and device behavior can make exact call duration unreliable without being the default dialer or using cloud telephony.

Mitigation:

- Track only app-initiated calls.
- Use call-state observation where available.
- Add manual duration fallback.
- Add cloud telephony later if guaranteed duration is required.

### Meta App Review Timeline

Risk:

- Production Meta Lead Ads access may require app review and approval.

Mitigation:

- Build webforms and CSV import first.
- Develop Meta integration behind feature flag.
- Prepare privacy policy and permission justification early.

### Tenant Data Leakage

Risk:

- SaaS systems can accidentally leak data if queries are not scoped.

Mitigation:

- Require `organization_id` in schemas.
- Add tenant isolation tests.
- Centralize query helpers.
- Review all reports and background jobs for tenant scope.

### Assignment Race Conditions

Risk:

- Multiple leads arriving at once can assign incorrectly.

Mitigation:

- Use database transactions.
- Lock assignment pointer rows.
- Add concurrency tests.

## 19. Milestone Timeline

Approximate MVP timeline:

```txt
Weeks 1:      Phase 0
Weeks 2-3:    Phase 1
Weeks 4-5:    Phase 2
Week 6:       Phase 3
Weeks 7-8:    Phase 4
Weeks 9-11:   Phase 5
Week 12:      Phase 6
Weeks 13-14:  Phase 7
Week 15:      Phase 8
Weeks 16-17:  Phase 9
Weeks 18-19:  Phase 10
Weeks 20-22:  Phase 11
Weeks 23-24:  Phase 13
```

Practical launch target:

- Internal MVP: 10 to 12 weeks.
- Production beta: 16 to 20 weeks.
- Meta-integrated production version: 20 to 24 weeks, depending on app review.

## 20. Immediate Next Steps

1. Confirm final MVP scope.
2. Create Phoenix app scaffold.
3. Create Android app scaffold.
4. Implement tenant/auth foundation.
5. Implement users, teams, pipelines, and leads.
6. Build round-robin assignment.
7. Build Android assigned-leads flow.
8. Add push notifications.
9. Add call duration and disposition.

## 21. Open Product Decisions

- Should telecallers have any web dashboard access, or Android only?
- Should managers be able to manually override round-robin assignment?
- Should duplicate leads be blocked, merged, or allowed with warning?
- Should each organization have multiple pipelines or only one pipeline initially?
- Should webform builder be included before Meta Lead Ads?
- Should Android be distributed privately first or prepared for Play Store from the start?
