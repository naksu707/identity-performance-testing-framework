<div align="center">

# Identity Performance Testing Framework

**Performance testing of a single sign-on (SSO) server, with Apache JMeter, Keycloak and Docker**

<p align="center">
<img src="https://img.shields.io/badge/Apache_JMeter-F9B7D6?style=flat-square&logo=apachejmeter&logoColor=5B4688" alt="Apache JMeter" />
<img src="https://img.shields.io/badge/Keycloak-D4B8F5?style=flat-square&logo=keycloak&logoColor=5B4688" alt="Keycloak" />
<img src="https://img.shields.io/badge/OpenID_Connect-ADBEF7?style=flat-square&logo=openid&logoColor=5B4688" alt="OpenID Connect" />
<img src="https://img.shields.io/badge/Java-21-A8DDF0?style=flat-square&labelColor=B8A4E3&logo=openjdk&logoColor=5B4688" alt="Java 21" />
<img src="https://img.shields.io/badge/Docker-FBE3A9?style=flat-square&logo=docker&logoColor=5B4688" alt="Docker" />
<img src="https://img.shields.io/badge/GitHub_Actions-F9C6B6?style=flat-square&logo=githubactions&logoColor=5B4688" alt="GitHub Actions" />
</p>

<p align="center">
<a href="https://github.com/naksu707/identity-performance-testing-framework/actions/workflows/performance-tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/naksu707/identity-performance-testing-framework/performance-tests.yml?style=flat-square&label=Performance%20tests&labelColor=B8A4E3&logo=githubactions&logoColor=5B4688" alt="Performance tests" /></a>
</p>

**[📊 Latest HTML dashboard](https://naksu707.github.io/identity-performance-testing-framework/)** · **[📄 Results and findings](docs/results.md)**

</div>

---

## 📈 In numbers

| Profile    | Users         | Login p95 | Errors | Result                                         |
| ---------- | ------------- | --------- | ------ | ---------------------------------------------- |
| **Load**   | 50            | 99 ms     | 0%     | ✅ Every goal met, 11.5 logins per second      |
| **Stress** | 25 → 300      | 806 ms    | 0%     | ⚠️ Breaking point at about 220 users           |
| **Spike**  | 10 → 200 → 10 | 183 ms    | 0%     | ✅ Absorbed the rush, back to normal in 1 min  |
| **Soak**   | 30, 1 hour    | 41 ms     | 0%     | ✅ Stable: same speed at minute 60 as at minute 5 |

- **139 078 requests in the stress run, 0 errors:** past its limit, Keycloak makes users wait instead of rejecting them.
- **The bottleneck is password checking:** only login slows down; token requests (`userinfo`, refresh, validation, logout) stay under 40 ms at the 95th percentile.
- **One hour of steady traffic, 105 990 requests:** response times stay flat, with no sign of memory leaks or slow-down.
- The full analysis, minute by minute, is in [`docs/results.md`](docs/results.md).

---

## 💡 About

A performance testing framework for **[Keycloak](https://www.keycloak.org/)**, the open-source identity server that many companies use for single sign-on: every time a user logs in to an app, the app asks Keycloak for a token through **OAuth 2.0 and OpenID Connect**.

Login is the front door of every product. If it gets slow at 9 a.m. on a Monday, nobody can work. This project answers the questions a team asks before a launch:

- How many logins per second can the server handle while staying fast?
- How does response time change as users grow, and where does it break?
- Does it recover after a sudden spike?
- Does it stay stable over a long period, without getting slower or leaking memory?

Keycloak runs in **Docker** with its own database, started by the CI pipeline. Load tests are only ever run against this private environment, **never against a public or shared server**.

| Technique                           | What it is used for                                                                                                    |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| **Thread groups and load profiles** | Smoke, load, stress, spike and soak tests from one test plan, chosen with properties                                   |
| **Realistic user journeys**         | Log in, call a protected endpoint, refresh the token, log out, with think time between steps                           |
| **Correlation**                     | Access and refresh tokens extracted from each response (JSON Extractor) and reused in the next requests                |
| **Data-driven users**               | Hundreds of test users created before the test from a CSV file, so each thread logs in as a different person           |
| **Assertions and SLAs**             | Status codes and response content checked on every request; response time and error rate goals checked after every run |
| **HTML dashboard**                  | JMeter's report with percentiles, throughput and errors over time, published on GitHub Pages                           |

---

## 🧪 Test scope

### User journeys

| Journey                                 | Requests                                              | Weight        |
| --------------------------------------- | ----------------------------------------------------- | ------------- |
| Log in                                  | `POST /token` with the user's credentials             | 100% of users |
| Use the app                             | `GET /userinfo` with the access token                 | 100% of users |
| Keep the session alive                  | `POST /token` with the refresh token                  | 50% of users  |
| Log out                                 | `POST /logout` with the refresh token                 | 100% of users |
| Validate a token (as a backend service) | `POST /token/introspect`                              | 30% of users  |
| Wrong password                          | `POST /token` with invalid credentials, expecting 401 | 5% of users   |

### Load profiles

| Profile    | What it shows                                                                | Users              | Duration   | Status |
| ---------- | ---------------------------------------------------------------------------- | ------------------ | ---------- | ------ |
| **Smoke**  | The plan and the environment work                                            | 1                  | 1 minute   | Ready  |
| **Load**   | Behavior at the expected peak of a normal day                                | 50                 | 10 minutes | Ready  |
| **Stress** | The breaking point: users grow until goals are missed                        | 25 → 300, steadily | 16 minutes | Ready  |
| **Spike**  | A sudden rush, like everyone logging in at 9 a.m., and the recovery after it | 10 → 200 → 10      | 10 minutes | Ready  |
| **Soak**   | Stability over time: no slow-down and no growing errors                      | 30                 | 1 hour     | Ready  |

### Performance goals (SLAs)

| Metric                                    | Goal                                                                                                            |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| Login response time, 95th percentile      | under 500 ms at the load profile                                                                                |
| `userinfo` response time, 95th percentile | under 200 ms                                                                                                    |
| Error rate                                | under 1% (the expected 401s of wrong passwords do not count)                                                    |
| Throughput                                | at least 7 logins per second at the load profile (50 users with think time; the most it can produce is about 12) |

The goals apply to the CI machine (a standard GitHub runner), so they compare runs with each other, not with a production cluster.

Detailed scenarios, checks and goals are in [`docs/test-cases.md`](docs/test-cases.md); the approach is in [`docs/test-strategy.md`](docs/test-strategy.md) the runs in [`docs/test-plan.md`](docs/test-plan.md), and the results and findings in [`docs/results.md`](docs/results.md).

---

## 🛠️ Tech stack

| Purpose             | Tool                                                                                 |
| ------------------- | ------------------------------------------------------------------------------------ |
| Performance testing | Apache JMeter (non-GUI mode for runs, GUI to edit the plan)                          |
| System under test   | Keycloak, with PostgreSQL, in Docker Compose                                         |
| Protocols           | OAuth 2.0 and OpenID Connect over HTTP                                               |
| Test data           | Users from a CSV file, created through the Keycloak Admin API before each test       |
| Reporting           | JMeter HTML dashboard, published on GitHub Pages                                     |
| Quality gate        | A script that reads the dashboard statistics and fails the run when a goal is missed |
| CI/CD               | GitHub Actions                                                                       |
| Runtime             | Java 21                                                                              |

---

## 🏗️ Architecture

```text
identity-performance-testing-framework
├── test-plans/
│   └── identity-load-test.jmx     One test plan: setup, user journeys, teardown
├── profiles/                      Load profiles as JMeter properties
│   ├── smoke.properties
│   ├── load.properties
│   ├── stress.properties
│   ├── spike.properties
│   └── soak.properties
├── data/
│   └── users.csv                  Test users (username, password)
├── keycloak/
│   └── realm-export.json          Test realm with its client, roles and settings, imported at startup
├── scripts/
│   ├── run.sh                     Runs a profile and builds the HTML dashboard
│   └── check-slas.sh              Reads the results and fails when a goal is missed
├── docs/                          Test strategy, test plan, test cases and results
├── .github/                       CI: smoke test on every push, other profiles on demand, dashboard publishing
├── report/                        Landing page of the published dashboard
└── docker-compose.yml             Keycloak and PostgreSQL
```

**How a run flows:**

```text
   docker compose up        ──►  Keycloak + PostgreSQL, test realm imported
          │
   setUp thread group       ──►  creates the test users from users.csv (Admin API)
          │
   user journeys            ──►  log in → userinfo → refresh → logout, with think time
          │                       for the users, ramp-up and duration of the profile
   tearDown thread group    ──►  deletes the test users
          │
   HTML dashboard + SLA check  ──►  published report, and the run fails if a goal is missed
```

---

## ✍️ Examples

**A load profile** (`profiles/load.properties`)

```properties
# 50 users, reached in 2 minutes, for 10 minutes in total
users=50
rampup=120
duration=600
think.time.ms=1000
```

**Correlation: the token from the login is reused by the next request**

```text
POST /realms/shop/protocol/openid-connect/token
  grant_type=password, client_id=shop-web, username=${username}, password=${password}

  JSON Extractor  access_token  ->  ${accessToken}
  JSON Extractor  refresh_token ->  ${refreshToken}
  Assertion       status 200 and "token_type": "Bearer"

GET /realms/shop/protocol/openid-connect/userinfo
  Authorization: Bearer ${accessToken}
```

---

## ▶️ Run the tests

**Requirements:** Docker, Java 21, Apache JMeter and `jq` (`brew install jmeter jq`).

```bash
# Start Keycloak and PostgreSQL (Keycloak on http://localhost:8080)
docker compose up -d

# Run a profile in non-GUI mode and build the HTML dashboard
./scripts/run.sh smoke
./scripts/run.sh load

# Check the performance goals of a run
./scripts/check-slas.sh load

# Open the dashboard
open results/load/report/index.html

# Edit the test plan in the JMeter GUI (only to edit, never to run load)
jmeter -t test-plans/identity-load-test.jmx

# Stop everything
docker compose down
```

---

## ⚙️ CI/CD

GitHub Actions:

- **On every push and pull request:** starts Keycloak and PostgreSQL in Docker, waits until the realm answers, and runs the **smoke** profile, so a broken plan is caught right away.
- **On demand (Run workflow):** runs any profile, chosen from a list.
- **After every run:** checks the performance goals (shown in the run summary), publishes the HTML dashboard on GitHub Pages, and keeps the raw results as an artifact. The published dashboard always shows the latest run.

---

## 🗺️ Roadmap

- [x] Environment: Keycloak and PostgreSQL in Docker Compose, test realm imported at startup
- [x] Test plan: setup and teardown of test users, login journey with correlation and assertions
- [x] Load profiles: smoke, load, stress, spike and soak
- [x] SLA check and HTML dashboard
- [x] CI with GitHub Actions and the dashboard published on GitHub Pages
- [x] Results and findings: load, breaking point, behavior under a spike and stability over one hour
- [x] Test cases
- [x] Test strategy and test plan

---

## ⚠️ Known limitations

- Results depend on the machine that runs them. A GitHub runner has 2 to 4 CPUs, so the numbers compare runs with each other and show trends, not the capacity of a production cluster.
- JMeter and Keycloak run on the same machine in CI, so they share CPU and memory. Local runs on a separate machine give cleaner numbers.
- Load is only ever generated against the private Docker environment. Never point these tests at a server you do not own.

---

<div align="center">

Made by 💜 **[Maria Jose Ospina](https://github.com/naksu707)** 💜

</div>

