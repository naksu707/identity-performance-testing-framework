<div align="center">

# 🔐 Identity Performance Testing Framework

**Performance testing for a single sign-on (SSO) platform, with Apache JMeter, Keycloak and Docker**

![JMeter](https://img.shields.io/badge/JMeter-D22128?style=flat-square&logo=apachejmeter&logoColor=white)
![Keycloak](https://img.shields.io/badge/Keycloak-4D4D4D?style=flat-square&logo=keycloak&logoColor=white)
![OAuth 2.0](https://img.shields.io/badge/OAuth_2.0-OpenID_Connect-F78C40?style=flat-square&logo=openid&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat-square&logo=docker&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-2088FF?style=flat-square&logo=githubactions&logoColor=white)

</div>

> [!NOTE]
> **Status: in progress 🚧** · The scope, workload model and architecture are defined. Implementation starts with the environment in Docker and the smoke and load tests.

---

## 💡 About

Every employee of a company starts the day by logging in. If the **single sign-on (SSO)** platform is slow, every application behind it is slow too, and on Monday at 8:00 a.m. everyone logs in at the same time.

This project tests the performance of **[Keycloak](https://www.keycloak.org/)**, the open-source identity and access management platform, under that kind of traffic. It measures how fast users log in, how many logins per second the platform handles, where it starts to fail, and how it recovers.

Keycloak runs in **Docker**, locally and inside the CI pipeline, so the load always goes to an environment the project owns. **No public website is load tested.**

| What is measured                           | Why it matters                                                |
| ------------------------------------------ | ------------------------------------------------------------- |
| **Response time** (average, p90, p95, p99) | How long a user waits to log in                               |
| **Throughput** (requests per second)       | How many logins the platform handles at once                  |
| **Error rate**                             | How many users cannot log in under load                       |
| **Breaking point**                         | The load where response times or errors stop being acceptable |
| **Recovery**                               | Whether the platform returns to normal after a sudden peak    |

---

## 🧪 Test scope

### User journeys

| Journey                      | What the virtual user does                                                                                                                            | Status  |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| **Browser login**            | Opens the login page, submits the form, follows the redirect and exchanges the authorization code for tokens (OpenID Connect authorization code flow) | Planned |
| **Service-to-service token** | An application gets a token with its own credentials (client credentials grant)                                                                       | Planned |
| **Session use**              | Reads the user's profile (`userinfo`), refreshes the token, and logs out                                                                              | Planned |
| **Token validation**         | An API checks whether a token is still valid (introspection)                                                                                          | Planned |

### Test types

| Type          | Load profile                          | Question it answers                                                  |
| ------------- | ------------------------------------- | -------------------------------------------------------------------- |
| **Smoke**     | 1 user, 1 minute                      | Does the script work end to end?                                     |
| **Load**      | Ramp up to the expected peak, hold it | Does the platform meet the SLAs at the expected peak?                |
| **Stress**    | Keep increasing the users             | At what load does it break, and how?                                 |
| **Spike**     | From a few users to many in seconds   | Does it survive "Monday at 8:00 a.m."?                               |
| **Endurance** | Moderate load for a long time         | Do response times grow over time (memory leaks, sessions piling up)? |

### Service level objectives (SLAs)

| Metric             | Target at the expected peak |
| ------------------ | --------------------------- |
| Browser login, p95 | under 800 ms                |
| Token request, p95 | under 300 ms                |
| Error rate         | under 1%                    |

The targets are checked automatically after each run: if one is missed, the CI pipeline fails.

> Results from GitHub Actions runners are comparable between runs of this project, but they are not production numbers: the runner is a small shared machine.

---

## 🛠️ Tech stack

| Purpose           | Tool                                                                                              |
| ----------------- | ------------------------------------------------------------------------------------------------- |
| Load testing      | Apache JMeter 5.6, run in non-GUI mode                                                            |
| System under test | Keycloak, in Docker                                                                               |
| Environment       | Docker Compose: Keycloak and a PostgreSQL database                                                |
| Test data         | Users created through the Keycloak Admin REST API, read from CSV by JMeter                        |
| Correlation       | Regular expression, CSS selector and JSON extractors (session codes, authorization codes, tokens) |
| Reporting         | JMeter HTML dashboard, published on GitHub Pages                                                  |
| SLA check         | A script that reads the run statistics and fails the pipeline when a target is missed             |
| CI/CD             | GitHub Actions                                                                                    |

---

## 🏗️ Architecture

```text
identity-performance-testing-framework
├── jmeter/
│   ├── plans/
│   │   └── identity-platform.jmx     One test plan; the test type is chosen with properties
│   ├── fragments/                    Reusable steps: browser login, client token, refresh, logout
│   ├── data/                         users.csv (generated), clients.csv
│   └── config/                       Properties per test type: smoke, load, stress, spike, endurance
├── environment/
│   ├── docker-compose.yml            Keycloak and PostgreSQL
│   └── realm/                        The test realm: clients, roles and settings, imported at start
├── scripts/
│   ├── create-users.sh               Creates the test users through the Admin REST API
│   ├── run-test.sh                   Runs JMeter for a test type and builds the HTML dashboard
│   └── check-slas.py                 Compares the results with the SLAs
├── docs/                             Test strategy, workload model, results and findings
└── .github/workflows/                Smoke test on every push, load test on demand
```

**How a run flows:**

```text
   docker compose up        ──►  Keycloak and PostgreSQL, with the test realm imported
          │
   create-users.sh          ──►  test users created through the Admin REST API → users.csv
          │
   run-test.sh load         ──►  JMeter in non-GUI mode with the "load" properties
          │
   results.jtl              ──►  HTML dashboard: response times, throughput, errors
          │
   check-slas.py            ──►  pass or fail against the SLAs
```

---

## ✍️ Example

**Correlation in the browser login flow**

The login page returns a form whose URL carries one-time values. JMeter extracts them and sends them back, as a browser would:

```text
GET  /realms/company/protocol/openid-connect/auth?client_id=portal&response_type=code...
     └─ CSS selector extractor: form#kc-form-login → action URL (session_code, execution, tab_id)

POST <action URL>   username=${username}&password=${password}
     └─ Regular expression extractor: Location header → code=([^&]+)

POST /realms/company/protocol/openid-connect/token   grant_type=authorization_code&code=${code}
     └─ JSON extractor: $.access_token, $.refresh_token
     └─ Duration assertion: 800 ms
```

---

## ▶️ Run the tests

**Requirements:** Docker, Java 17+ and Apache JMeter 5.6 (`brew install jmeter` on macOS).

```bash
# Start Keycloak and PostgreSQL
docker compose -f environment/docker-compose.yml up -d

# Create the test users
./scripts/create-users.sh 200

# Run a test type: smoke, load, stress, spike or endurance
./scripts/run-test.sh smoke

# Open the HTML dashboard
open results/smoke/dashboard/index.html

# Stop the environment
docker compose -f environment/docker-compose.yml down
```

To build or debug the test plan, open it in the JMeter GUI: `jmeter -t jmeter/plans/identity-platform.jmx`. Load tests always run in non-GUI mode.

---

## ⚙️ CI/CD

GitHub Actions will:

- **On every push:** start Keycloak in Docker, run the **smoke** test and check the SLAs.
- **On demand** (_Run workflow_): run the **load**, **stress** or **spike** test, chosen from a list.
- **Publish** the JMeter HTML dashboard of the latest run on GitHub Pages.

---

## 🗺️ Roadmap

- [ ] Environment: Keycloak and PostgreSQL in Docker Compose, with the test realm imported
- [ ] Test data: users created through the Admin REST API
- [ ] Test plan: browser login with correlation, client credentials, refresh, userinfo, logout
- [ ] Test types: smoke, load, stress, spike and endurance, selected with properties
- [ ] SLA check that fails the run when a target is missed
- [ ] CI with GitHub Actions: smoke on every push, other types on demand
- [ ] HTML dashboard published on GitHub Pages
- [ ] Test strategy, workload model, results and findings

---

## ⚠️ Known limitations

- The numbers depend on the machine that runs the test. GitHub Actions runners are small and shared, so they show trends between runs, not the capacity of a production deployment.
- Keycloak runs with one node and default settings. Tuning it (cache, database pool, more nodes) is out of scope; the goal is to measure and report, not to optimize the platform.
- Load is only ever sent to the local or CI environment that this project starts. The tests must not be pointed at a server you do not own.

---

<div align="center">

Made by 💜 **[Maria Jose Ospina](https://github.com/naksu707)** 💜

</div>
