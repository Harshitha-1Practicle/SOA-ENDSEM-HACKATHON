# Healthcare Platform — Phase 1, Phase 2, and Phase 3

A Java 21 / Spring Boot 3.4 microservices application for patient profiles, practitioner profiles, appointments, prescriptions, remote patient monitoring, smart alerts, and JWT authentication. Services register with Eureka, traffic enters through a JWT-checking API Gateway, and MySQL databases are separate per service.

> This is a local-development/demo foundation. The monitoring service checks patient/practitioner ownership against JWT subjects and validates appointment association, but other domains still need a full record-ownership review before handling real patient data. Replace `ddl-auto` with schema migrations, use TLS and managed secrets, and review the AWS template and security posture before production.

## Architecture

```mermaid
flowchart LR
  Client[Web / Mobile Client] --> Gateway[API Gateway :8080]
  Gateway --> Auth[Auth Service :8085]
  Gateway --> Patient[Patient Service :8081]
  Gateway --> Practitioner[Practitioner Service :8082]
  Gateway --> Appointment[Appointment Service :8083]
  Gateway --> Prescription[Prescription Service :8084]
  Gateway --> Monitoring[Monitoring Service :8086]
  Gateway --> Redis[(Redis rate limit)]
  Auth --> Eureka[Eureka Discovery :8761]
  Patient --> Eureka
  Practitioner --> Eureka
  Appointment --> Eureka
  Prescription --> Eureka
  Monitoring --> Eureka
  Gateway --> Eureka
  Appointment -. OpenFeign + Resilience4j .-> Practitioner
  Appointment -. OpenFeign + Resilience4j .-> Prescription
  Monitoring -. OpenFeign + Resilience4j .-> Patient
  Monitoring -. OpenFeign + Resilience4j .-> Practitioner
  Monitoring -. OpenFeign + Resilience4j .-> Appointment
  Auth --> AuthDB[(auth_db)]
  Patient --> PatientDB[(patient_db)]
  Practitioner --> PractitionerDB[(practitioner_db)]
  Appointment --> AppointmentDB[(appointment_db)]
  Prescription --> PrescriptionDB[(prescription_db)]
  Monitoring --> MonitoringDB[(monitoring_db)]
  AuthDB -. one MySQL server .- PatientDB
  PatientDB -. isolated schemas .- PractitionerDB
  PractitionerDB -. isolated schemas .- AppointmentDB
  AppointmentDB -. isolated schemas .- PrescriptionDB
  PrescriptionDB -. isolated schemas .- MonitoringDB
```

Services share only the `common` library for JWT parsing, roles, and consistent errors. Appointment and prescription records refer to patient/practitioner/appointment IDs without creating cross-database foreign keys. This keeps ownership and persistence isolated; distributed transactions are intentionally not used.

| Component | Port(s) | Database | Main routes |
|---|---:|---|---|
| Discovery server | 8761 | — | Eureka dashboard `/` |
| API Gateway | 8080 | Redis for rate limits | Public API routes, JWT and role filters |
| Auth service | 8085 | `auth_db` | `/api/auth/register`, `/login`, `/accounts` |
| Patient service | 8081 | `patient_db` | `/api/patients` |
| Practitioner service | 8082 | `practitioner_db` | `/api/practitioners` |
| Appointment service | 8083 | `appointment_db` | `/api/appointments` |
| Prescription service | 8084 | `prescription_db` | `/api/prescriptions` |
| Monitoring service | 8086 | `monitoring_db` | `/api/monitoring` |

Swagger UI is available at `http://localhost:8080/swagger-ui.html`; the gateway aggregates each service's OpenAPI JSON at `/api/<service-route>/v3/api-docs`. Individual service Swagger UIs are also available at `http://localhost:<port>/swagger-ui.html` when running the Maven processes directly.
Import [`Healthcare-Phase2.postman_collection.json`](./postman/Healthcare-Phase2.postman_collection.json) for authentication and the appointment workflow, and [`Healthcare-Phase3-Monitoring.postman_collection.json`](./postman/Healthcare-Phase3-Monitoring.postman_collection.json) for monitoring requests. [`Healthcare-Phase1.postman_collection.json`](./postman/Healthcare-Phase1.postman_collection.json) remains as the Review 1 request reference.

## Prerequisites

- JDK 21
- Maven 3.9+
- Docker Desktop with Compose v2 (needed for the full-stack container demo)

## Run locally (Windows PowerShell)

From the repository root, the full container stack is the quickest demo option:

```powershell
Copy-Item .env.example .env
notepad .env
docker compose up --build -d
docker compose ps
```

Fill `.env` with unique local values for every listed key before starting the stack. `.env` is ignored by Git and Compose rejects missing values; never commit it or use local credentials in a shared environment. The Compose stack builds and starts MySQL, Redis, Eureka, the gateway, and all application services. It starts two appointment instances and two practitioner instances on distinct internal ports. MySQL is published at configurable `MYSQL_HOST_PORT` (3307 by default) to avoid colliding with a host-local MySQL on 3306; services use Compose DNS and the internal 3306 port. Browse Eureka at `http://localhost:8761`, then send APIs to `http://localhost:8080`. `docker compose down` stops containers; `docker compose down -v` also deletes the local database volume.

### Run individual Java processes instead

For iterative development outside the application containers, start only the infrastructure dependencies:

```powershell
docker compose up -d mysql redis
```

When running Java processes outside Compose against this MySQL container, override `DB_URL` to use `localhost:3307` (or your configured `MYSQL_HOST_PORT`) for the relevant service.

Use one signing key consistently for every Java process (at least 32 UTF-8 bytes), and configure an initial administrator. Use a stronger unique password outside local development:

For individually launched processes, supply `JWT_SECRET`, `BOOTSTRAP_ADMIN_EMAIL`, and `BOOTSTRAP_ADMIN_PASSWORD` from a local secret manager or untracked shell environment. Never paste secret values into source files.

PowerShell environment variables are per-process. Repeat the `JWT_SECRET` assignment in each service/gateway terminal; set the bootstrap admin variables in the Auth terminal. Alternatively, configure these in your user environment and open new terminals.

Install the reactor once so the shared `common` artifact is available to each standalone service:

```powershell
mvn -DskipTests install
```

Start the services in separate PowerShell terminals from the repository root. Start the registry before the gateway and services:

```powershell
mvn -pl discovery-server spring-boot:run
mvn -pl api-gateway spring-boot:run
mvn -pl auth-service spring-boot:run
mvn -pl patient-service spring-boot:run
mvn -pl practitioner-service spring-boot:run
mvn -pl appointment-service spring-boot:run
mvn -pl prescription-service spring-boot:run
mvn -pl monitoring-service spring-boot:run
```

Check `http://localhost:8761` for the registry dashboard. Database URLs, names, credentials, service ports, and Eureka URL can be overridden with `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `SERVER_PORT`, and `EUREKA_URL`. All applications use the same `JWT_SECRET`; Auth accepts `JWT_EXPIRATION_MS` (default one hour).

For each application process, set the same `JWT_SECRET`; Auth additionally needs `BOOTSTRAP_ADMIN_EMAIL` and `BOOTSTRAP_ADMIN_PASSWORD`. Gateway also uses `GATEWAY_PORT`, `REDIS_HOST`, and `REDIS_PORT`. Rate limits default to 20 requests/second with a burst of 40 per token subject (or remote address when unauthenticated). CORS allows `WEB_ORIGIN` (default `http://localhost:3000`) and `http://localhost:5173`.

### Two instances and gateway round-robin check

Compose starts a second appointment and practitioner instance by default. They share the respective service name and database but use distinct internal ports (appointment 8083/8088; practitioner 8082/8087), so Eureka and `X-Service-Instance` expose the selected replica.

```powershell
.\scripts\phase2-demo.ps1
```

The demo creates separate temporary patient and practitioner accounts, walks one appointment through the clinical workflow, then makes 12 practitioner-search calls through the gateway. Every service response includes `X-Service-Instance`; the script fails unless it sees at least two distinct practitioner instance IDs. Spring Cloud LoadBalancer uses its round-robin strategy for each `lb://` route.

Build the complete project:

```powershell
mvn clean verify
```

## Authentication and authorization

- `POST /api/auth/register` creates a `PATIENT` account. Role cannot be selected during public registration.
- `POST /api/auth/login` issues a short-lived signed access JWT and a random refresh token. Include the JWT as `Authorization: Bearer <accessToken>`.
- `POST /api/auth/refresh` accepts `{ "refreshToken": "..." }`, revokes that refresh token, and returns a replacement access/refresh pair (single-use rotation). Refresh expiry defaults to 7 days (`JWT_REFRESH_EXPIRATION_MS`); access expiry defaults to 1 hour (`JWT_EXPIRATION_MS`). Expired access tokens return 401.
- `POST /api/auth/logout` accepts the refresh token and revokes it; it returns 204.
- An initial `ADMIN` is optionally created from `BOOTSTRAP_ADMIN_EMAIL` and `BOOTSTRAP_ADMIN_PASSWORD` on Auth startup. If either is configured, both must be valid.
- `POST /api/auth/accounts` creates `PATIENT` or `PRACTITIONER` accounts and requires an `ADMIN` token. `ADMIN` accounts cannot be provisioned through that route.
- Invalid/missing authentication returns 401; authenticated requests rejected by role policy return 403.
- The gateway validates JWT signature/expiry and applies method/path role rules; services validate the same JWT and repeat role checks at controller methods. Refresh tokens are stored as SHA-256 hashes and rotated once.
- Monitoring patient/practitioner history access checks the JWT subject against the profile owner; practitioner-submitted measurements must reference an appointment matching both profiles and in an allowed workflow state. Do not treat this partial ownership protection as a production-wide authorization review.

## Endpoint summary

All write bodies are JSON. Profiles keep their Phase 1 CRUD APIs. Appointments support booking/read/edit while REQUESTED, then explicit confirm, start, prescription, and complete transitions. Prescription issue is restricted to an in-progress appointment; direct create is admin-only. One prescription is allowed per appointment.

| Method | Route | Success | Roles |
|---|---|---|---|
| POST | `/api/patients` | 201 | PATIENT, ADMIN |
| GET | `/api/patients/{id}` | 200 | PATIENT, PRACTITIONER, ADMIN |
| GET | `/api/patients` | 200 | PRACTITIONER, ADMIN |
| PUT / DELETE | `/api/patients/{id}` | 200 / 204 | PATIENT or ADMIN / ADMIN |
| POST | `/api/practitioners` | 201 | PRACTITIONER, ADMIN |
| GET | `/api/practitioners?specialization=Cardiology&available=true` | 200 | Any authenticated role |
| PUT / DELETE | `/api/practitioners/{id}` | 200 / 204 | PRACTITIONER or ADMIN / ADMIN |
| POST / GET / PUT | `/api/appointments[/{id}]` | 201 / 200 | Patient booking; authenticated read; practitioner/admin edit while REQUESTED |
| POST | `/api/appointments/{id}/confirm` | 200 | PRACTITIONER, ADMIN |
| POST | `/api/appointments/{id}/start` | 200 | PRACTITIONER, ADMIN |
| POST | `/api/appointments/{id}/prescriptions` | 201 | PRACTITIONER, ADMIN (appointment must be IN_PROGRESS) |
| POST | `/api/appointments/{id}/complete` | 200 | PRACTITIONER, ADMIN (prescription required) |
| POST | `/api/appointments/{id}/cancel` | 200 | PATIENT, PRACTITIONER, ADMIN (before consultation starts) |
| GET | `/api/appointments/patient/{patientId}` | 200 | PATIENT, ADMIN |
| GET | `/api/appointments/practitioner/{practitionerId}` | 200 | PRACTITIONER, ADMIN |
| POST / GET / PUT | `/api/prescriptions[/{id}]` | 201 / 200 | Admin direct create; authenticated read; practitioner/admin update |
| GET | `/api/prescriptions/patient/{patientId}` | 200 | PATIENT, PRACTITIONER, ADMIN |
| POST | `/api/monitoring/readings` | 201 | PATIENT, PRACTITIONER, ADMIN; practitioner submissions must reference an appointment |
| GET | `/api/monitoring/patients/{patientId}/readings` | 200 | Patient owner, ADMIN |
| GET | `/api/monitoring/practitioners/{practitionerId}/readings` | 200 | Practitioner owner, ADMIN |
| GET | `/api/monitoring/patients/{patientId}/alerts` | 200 | Patient owner, ADMIN |
| GET | `/api/monitoring/practitioners/{practitionerId}/alerts?status=OPEN` | 200 | Practitioner owner, ADMIN |
| PATCH | `/api/monitoring/alerts/{alertId}/acknowledge` | 200 | Owning practitioner, ADMIN |

## cURL examples

For PowerShell, `curl.exe` invokes the native cURL binary. First register/log in; copy the returned `accessToken` into `$token`.

```powershell
curl.exe -i -X POST http://localhost:8085/api/auth/register `
  -H "Content-Type: application/json" `
  -d '{"email":"alex@example.com","password":"<your locally supplied password>"}'

curl.exe -s -X POST http://localhost:8085/api/auth/login `
  -H "Content-Type: application/json" `
  -d '{"email":"alex@example.com","password":"<same locally supplied password>"}'
$token = "<accessToken from login response>"
```

Register a practitioner account as admin, then login with that account to use practitioner-only writes:

```powershell
$admin = (curl.exe -s -X POST http://localhost:8085/api/auth/login `
  -H "Content-Type: application/json" `
  -d '{"email":"<bootstrap admin email>","password":"<bootstrap admin password>"}' | ConvertFrom-Json).accessToken
curl.exe -i -X POST http://localhost:8085/api/auth/accounts `
  -H "Authorization: Bearer $admin" -H "Content-Type: application/json" `
  -d '{"email":"dr.lee@example.com","password":"<locally supplied practitioner password>","role":"PRACTITIONER"}'
```

Create a profile and find available cardiologists:

```powershell
curl.exe -i -X POST http://localhost:8081/api/patients `
  -H "Authorization: Bearer $token" -H "Content-Type: application/json" `
  -d '{"firstName":"Alex","lastName":"Morgan","email":"alex@example.com","phone":"+15555550123","dateOfBirth":"1990-04-12","address":"10 Main Street"}'
curl.exe -i "http://localhost:8082/api/practitioners?specialization=Cardiology&available=true" `
  -H "Authorization: Bearer $token"
```

After creating records and noting their IDs, book with the patient token, then run each clinical transition with the practitioner token:

```powershell
curl.exe -i -X POST http://localhost:8080/api/appointments `
  -H "Authorization: Bearer $token" -H "Content-Type: application/json" `
  -d '{"patientId":1,"practitionerId":1,"scheduledAt":"2027-01-15T10:30:00","reason":"Routine consultation"}'
$practitionerToken = "<accessToken from practitioner login>"
curl.exe -i -X POST http://localhost:8080/api/appointments/1/confirm -H "Authorization: Bearer $practitionerToken"
curl.exe -i -X POST http://localhost:8080/api/appointments/1/start -H "Authorization: Bearer $practitionerToken"
curl.exe -i -X POST http://localhost:8080/api/appointments/1/prescriptions `
  -H "Authorization: Bearer $practitionerToken" -H "Content-Type: application/json" `
  -d '{"medication":"Example medication","dosage":"10 mg once daily","instructions":"Take with food","expiresOn":"2027-02-15"}'
curl.exe -i -X POST http://localhost:8080/api/appointments/1/complete -H "Authorization: Bearer $practitionerToken"
curl.exe -i http://localhost:8080/api/appointments/patient/1 -H "Authorization: Bearer $token"
curl.exe -i http://localhost:8080/api/prescriptions/patient/1 -H "Authorization: Bearer $token"
```

An unauthenticated request to a protected route returns `401`; using a patient token for practitioner-only prescription creation returns `403`. Replace IDs/dates with actual values; appointment `scheduledAt` must be in the future.

## Phase 2: resilience and test coverage

- **Gateway routing:** `api-gateway` routes via `lb://auth-service`, `lb://patient-service`, `lb://practitioner-service`, `lb://appointment-service`, and `lb://prescription-service`. Its global filter validates JWTs, applies role policy, handles `401`/`403`, and works with Spring Cloud Gateway CORS.
- **Load balancing:** Gateway uses Spring Cloud LoadBalancer's round-robin selection across same-name Eureka registrations. Both running instances emit `X-Service-Instance` so routing is observable.
- **Resilience:** Appointment uses OpenFeign to verify practitioners, toggle busy state, issue prescriptions, and check prescription completion. Resilience4j circuit breakers protect each downstream operation, retry is enabled for practitioner reads and idempotent busy-state updates, and fallback factories return explicit 503 errors rather than fake success. Prescription writes are not retried.
- **Workflow:** `REQUESTED -> CONFIRMED -> IN_PROGRESS -> COMPLETED`. Only REQUESTED bookings can be edited. Overlapping REQUESTED/CONFIRMED/IN_PROGRESS appointments for a practitioner are rejected; a slot uses its start time and 15–480 minute duration (30 minutes by default). Starting a consult marks the practitioner busy; completion requires its prescription and marks the practitioner available again. Cancelled/completed appointments no longer reserve a slot.
- **Test types present:** Mockito/AssertJ/JUnit 5 workflow and auth unit tests, `@WebMvcTest` authorization tests, `@DataJpaTest` repository tests, `@SpringBootTest` service startup/auth integration test, and Spring Cloud Contract provider contract. JaCoCo `verify` gates the gateway JWT filter and appointment workflow service at 80% line coverage; this is a targeted core-class gate, not a claim that every class in the entire reactor has 80% coverage.

Run all module tests and coverage gates from the root:

```powershell
mvn clean verify
```

Reports are generated under `api-gateway/target/site/jacoco/` and `appointment-service/target/site/jacoco/`. Individual fast suites can be run with:

```powershell
mvn -pl api-gateway test
mvn -pl auth-service -am test
mvn -pl practitioner-service -am test
mvn -pl appointment-service -am test
mvn -pl monitoring-service -am test
```

## Phase 3: remote monitoring and smart alerts

The Eureka-registered `monitoring-service` persists validated readings in its own `monitoring_db`, verifies patient/practitioner identities through OpenFeign, and checks appointment IDs and allowed statuses before accepting practitioner-submitted vitals. It creates alerts in the same local transaction as the reading. Patient and practitioner histories are limited to the caller's own profile; practitioners can acknowledge alerts for their own profile. Feign calls forward the bearer token and fail closed with explicit downstream-unavailable errors.

Default alert thresholds are configurable through environment variables:

| Metric | Alert threshold | Default severity |
|---|---:|---|
| Heart rate | `>=120` or `<=45` bpm | Critical / Warning |
| Systolic pressure | `>=180` or `<=90` mmHg | Critical / Warning |
| Oxygen saturation | `<92%` | Critical |
| Temperature | `>=38.5 C` | Warning |

Submit an alerting reading with the patient JWT (use actual patient/practitioner/appointment IDs; practitioner-submitted measurements require a matching CONFIRMED, IN_PROGRESS, or COMPLETED appointment):

```powershell
$patientToken = "<patient access token>"
curl.exe -i -X POST http://localhost:8080/api/monitoring/readings `
  -H "Authorization: Bearer $patientToken" -H "Content-Type: application/json" `
  -d '{"patientId":1,"practitionerId":1,"appointmentId":1,"heartRate":130,"systolicPressure":145,"diastolicPressure":92,"oxygenSaturation":88.0,"temperatureCelsius":37.2}'
curl.exe -i http://localhost:8080/api/monitoring/patients/1/alerts `
  -H "Authorization: Bearer $patientToken"
```

The scripted end-to-end walkthrough handles registration, profile setup, appointment creation/confirmation/start, vital submission, alert viewing/acknowledgment, prescription, and appointment completion:

```powershell
.\scripts\phase3-monitoring-demo.ps1
```

It expects the bootstrap admin variables to be configured and services to be reachable at `GATEWAY_URL` (defaults to `http://localhost:8080`). The Postman collection documents the same monitoring endpoints; set its tokens and IDs after running the Phase 2 collection or the script.

### Docker and scaling

Each runnable module has a multi-stage Java 21 Dockerfile at the workspace root. Maven builds only that service and its `common` dependency; the runtime image uses a non-root user. Compose exposes only the gateway and Eureka console, and persists MySQL data in a named volume.

```powershell
docker compose up --build -d
docker compose ps
docker compose logs -f api-gateway monitoring-service
```

The Compose file already includes two instances of each load-balanced service; do not pass `--scale` unless you deliberately want additional replicas. Container healthchecks probe the existing actuator health endpoint, and the gateway waits for all dependencies to become healthy. Lean Java runtime images include `curl` solely for these checks.

### AWS Terraform and GitHub Actions

[`infra/terraform/`](./infra/terraform/) provisions a VPC with public and private subnets, internet gateway, security groups, private encrypted RDS MySQL with backups/deletion protection, encrypted in-transit ElastiCache Redis for the gateway, ECR repositories with immutable tags/scanning, ECS/Fargate services, Service Connect discovery, CloudWatch logs, and an HTTP ALB for the gateway. Application tasks receive their database/JWT secrets from Secrets Manager. ECS tasks use public subnets with public IPs for outbound image pulls (security groups still deny direct inbound except ALB-to-gateway and service-tier traffic); RDS/Redis remain on private subnets. The template does not yet provision HTTPS/ACM, NAT, a WAF, or VPC endpoints; add these before a production deployment.

Provisioning is deliberately a separate operator action from the deploy workflow:

1. Create a Secrets Manager JSON secret whose `password` key is the application DB password, and a separate JWT signing-key secret (at least 32 bytes). Do not commit secret values or `.tfvars`.
2. From `infra/terraform`, run `terraform init` and `terraform apply -var="aws_region=<region>" -var="db_app_secret_arn=<secret-arn>" -var="jwt_secret_arn=<secret-arn>" -var="enable_services=false"`. Keep Terraform state in a private, encrypted remote backend with locking; no backend is configured in this sample.
3. Keep the GitHub Actions variable `DEPLOY_TO_ECS` set to `false` for initial image publication. Run the `${project_name}-database-bootstrap` ECS task once in the cluster and VPC using Terraform outputs `public_subnet_ids` and `service_security_group_id`:

   ```powershell
   $network = "awsvpcConfiguration={subnets=[<public-subnet-1>,<public-subnet-2>],securityGroups=[<service-security-group-id>],assignPublicIp=ENABLED}"
   $run = aws ecs run-task --cluster healthcare-cluster --launch-type FARGATE `
     --task-definition healthcare-database-bootstrap --network-configuration $network | ConvertFrom-Json
   $taskArn = $run.tasks[0].taskArn
   aws ecs wait tasks-stopped --cluster healthcare-cluster --tasks $taskArn
   aws ecs describe-tasks --cluster healthcare-cluster --tasks $taskArn
   ```

   Substitute the actual cluster, task-definition, subnet, and security-group outputs when `project_name` differs from `healthcare`. Confirm task/container exit code `0` in the output and CloudWatch log group. The task creates six isolated schemas and a least-privilege app user; it reads DB passwords from Secrets Manager and does not print them.
4. Build and push the first image set using the GitHub Actions workflow (configure the variables and OIDC role below), then run `terraform apply` with `enable_services=true` and `image_tag=<commit-sha>`. The first run creates ECS services; subsequent main-branch pushes deploy new immutable image tags automatically. Set `DEPLOY_TO_ECS=true` after the first successful Terraform apply.
5. Add a DNS record and HTTPS listener/ACM certificate before exposing the API beyond a controlled demo.

The CI job runs `mvn clean verify`. The main-branch deploy job assumes an AWS role through GitHub OIDC, builds/pushes all eight images to ECR using the commit SHA, registers new ECS task-definition revisions, and rolls out the ECS services. Configure GitHub Actions repository variables `AWS_REGION`, `AWS_ACCOUNT_ID`, `ECR_PREFIX` (same as Terraform `project_name`, default `healthcare`), `ECS_CLUSTER` (Terraform output), `PROJECT_PREFIX` (same as `project_name`), and `DEPLOY_TO_ECS` (`false` until initial Terraform provisioning is complete; `true` afterwards); configure secret `AWS_DEPLOY_ROLE_ARN`. The IAM role trust policy must restrict `token.actions.githubusercontent.com` to this repository and branch and grant only ECR push plus ECS task-definition/service deployment permissions. Provision the ECR repositories, cluster/task definitions/services, and OIDC role before relying on automatic deploys.

**Deployment URL:** Not deployed from this workspace. After provisioning, the Terraform `api_url` output contains the ALB URL; it is HTTP-only until HTTPS is configured.

### Final test report

Full reactor verification: `mvn clean verify` passed with 34 tests, including the monitoring service's unit, MVC/security, JPA, and Spring Boot integration tests, and the configured 80% class-specific JaCoCo gates. The monitoring-only run also passed. This README does not claim that Docker images or AWS infrastructure were deployed.

### Five-minute demo walkthrough

| Time | Demo step |
|---|---|
| 0:00–0:40 | Start Compose, show Eureka registrations and the API Gateway entry point. |
| 0:40–1:20 | Register/login as patient, provision/login as practitioner, and show signed JWT role claims. |
| 1:20–2:10 | Create patient/practitioner profiles; book and confirm an appointment. |
| 2:10–3:10 | Start consultation, submit a reading with high HR/low SpO2 through `/api/monitoring/readings`, and show generated critical alerts. |
| 3:10–4:00 | Read patient/practitioner alert histories and acknowledge an alert as the owning practitioner; show a role/ownership denial if time permits. |
| 4:00–4:40 | Issue prescription and complete the consultation; demonstrate appointment/practitioner state changes. |
| 4:40–5:00 | Show two registered instances / `X-Service-Instance`, Resilience4j behavior, test results, then summarize deployment caveats. |

### Viva Q&A cheat sheet

| Topic | Short answer |
|---|---|
| Eureka | The registry holds service IDs and instance addresses. Clients register on startup and resolve service names instead of hard-coding instance URLs. |
| JWT flow | Auth signs short-lived access JWTs with subject/role claims; Gateway validates signature and expiry, then services validate again. Refresh tokens are opaque, stored hashed, and rotated once. |
| Gateway routing | Spring Cloud Gateway applies CORS, rate limiting, and method/path role checks, then `lb://service-name` routes resolve through Eureka/LoadBalancer. Domain services still enforce their own role rules. |
| Load balancing | Spring Cloud LoadBalancer chooses among healthy Eureka instances; the instance response header and repeated gateway requests make selection observable. |
| Circuit breaker | Feign calls use Resilience4j circuit breakers and explicit fail-closed fallbacks. An open circuit returns a service-unavailable error rather than fabricated data or successful writes. |
| Transactions | `@Transactional` protects updates inside one service database. Cross-service calls are not a distributed transaction; failures can require retry/compensation. |
| Double booking | The appointment service checks overlapping active intervals before creating/updating a booking, but a check-then-insert race is still possible under concurrent requests. Production hardening needs a DB-backed slot reservation/locking or serializable transaction strategy plus concurrency tests. |
| Monitoring alerts | Readings and threshold alerts commit together in `monitoring_db`; remote profile/appointment checks are network calls outside a distributed transaction. Practitioner writes require a matching eligible appointment. |

## Review 1 completion checklist

| Review 1 requirement | Status | Evidence |
|---|---|---|
| Parent Maven POM and Eureka discovery server | Complete | Reactor parent and `discovery-server`; Eureka health smoke-tested |
| Patient, practitioner, appointment, prescription services registered with Eureka | Complete | Each has a named Eureka client and independent MySQL schema |
| Per-service entities/repositories/services/DTO validation/errors | Complete | Module source and shared API exception model |
| Patient and practitioner profile CRUD | Complete | Controllers cover create/read/update/list/delete with role policies |
| Appointment/prescription read-write endpoints and correct HTTP methods | Complete | Phase 1 endpoints retained; workflow adds transitions and prescription gating |
| JWT register/login/generation/validation and three roles | Complete | Auth endpoints, common service filter, and gateway filter |
| Refresh tokens, gateway role enforcement, service security | Complete | Rotating hashed refresh tokens; independent gateway and service role checks |
| 401/403 handlers | Complete | JSON handlers at gateway and services; exercised by security tests |
| Transactions and specialization/availability/patient-history queries | Complete | `@Transactional` services and repository derived queries |
| Swagger documentation and architecture diagram | Complete | Springdoc on services; Mermaid diagram and service/API map in this README |
| Four-member task split, branching strategy, commit plan | Complete | Tables in this README |

Review 1–3 are application code/documentation changes; no Git branch or commits were created in this workspace.

## Team task split (4 members)

| Member | Ownership | Deliverables |
|---|---|---|
| Member 1 | Platform foundation | Parent POM, common errors/security, Eureka, local MySQL/Compose, integration coordination |
| Member 2 | Identity and patient domain | Auth registration/login/JWT, bootstrap admin, patient CRUD, validation and API checks |
| Member 3 | Practitioner domain | Practitioner CRUD, specialization/availability queries, Swagger and role checks |
| Member 4 | Care workflows and docs | Appointment/prescription APIs and history queries, transaction checks, README/cURL/Postman collection |

Each member owns their module and tests; changes to `common`, `pom.xml`, or database contracts should be coordinated through pull requests before dependent work is merged.

## Git branching strategy

- `main`: reviewed, stable integration branch; protect it and require CI/review.
- `develop`: shared Phase 1 integration branch.
- Feature branches: `feature/<member-or-ticket>-<short-scope>` (example `feature/m2-auth-jwt`).
- Fix branches: `fix/<ticket>-<short-scope>`.
- Merge feature branches into `develop` with pull requests and at least one reviewer; merge a verified release candidate from `develop` to `main`.
- Rebase/update feature branches from `develop` before opening or refreshing a PR; do not commit generated `target/`, credentials, or `.env` files.

## Suggested commit plan

1. `build: add Spring Boot Maven reactor and common module`
2. `feat: add Eureka discovery server and local MySQL schemas`
3. `feat(auth): add registration, login, JWT validation, and role policies`
4. `feat(patient): implement validated profile CRUD`
5. `feat(practitioner): implement profiles and availability search`
6. `feat(appointments): add booking, updates, and patient history`
7. `feat(prescriptions): add prescription CRUD and patient history`
8. `docs: add architecture, local run guide, and API examples`

Commit each independently reviewable feature only after its module builds and tests pass. Do not combine secrets or environment-specific credentials with commits.
"# SOA-ENDSEM-HACKATHON" 
