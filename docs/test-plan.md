# Test plan

| Field                   | Value                                       |
| ----------------------- | ------------------------------------------- |
| **System under test**   | Keycloak 26.4 with PostgreSQL 17, in Docker |
| **Approach**            | See [`test-strategy.md`](test-strategy.md)  |
| **Scenarios and goals** | See [`test-cases.md`](test-cases.md)        |
| **Results**             | See [`results.md`](results.md)              |

## 1. Runs

| Profile  | Users         | Duration | Where it runs               | Goals enforced                         |
| -------- | ------------- | -------- | --------------------------- | -------------------------------------- |
| `smoke`  | 1             | 1 min    | Every push and pull request | Response times, error rate             |
| `load`   | 50            | 10 min   | On demand                   | Response times, error rate, throughput |
| `stress` | 25 → 300      | 16 min   | On demand                   | Reported only                          |
| `spike`  | 10 → 200 → 10 | 10 min   | On demand                   | Reported only                          |
| `soak`   | 30            | 1 hour   | On demand                   | Response times, error rate             |

## 2. Schedule

| Phase | Content                                                                              | Status         |
| ----- | ------------------------------------------------------------------------------------ | -------------- |
| 1     | Environment in Docker, test plan, profiles, SLA check, CI and published dashboard    | ✅ Done        |
| 2     | Load, stress and spike runs; results and findings; test strategy and test plan       | ✅ Done        |
| 3     | Soak run (1 hour) and its findings                                                   | ✅ Done        |

## 3. How to run

```bash
docker compose up -d                 # Keycloak and PostgreSQL
./scripts/run.sh load                # a profile, with its HTML dashboard
./scripts/check-slas.sh load         # the performance goals
open results/load/report/index.html  # the dashboard
docker compose down
```

In CI: **Actions → Performance tests → Run workflow**, then pick the profile.

## 4. Risks

| Risk                                        | Impact                                          | Mitigation                                                        |
| ------------------------------------------- | ----------------------------------------------- | ----------------------------------------------------------------- |
| JMeter and Keycloak share the CI machine    | Higher response times than on separate machines | Results compare runs on the same kind of runner; findings say so  |
| GitHub runners vary between runs            | Small differences in the numbers                | Look at trends and repeat a run when a result looks off           |
| Another container uses port 8080            | Keycloak does not start                         | Stop other environments first (`docker compose down`)             |
| The admin token expires during a long setup | Test users are not created                      | Setup creates 50 users in seconds, well within the token lifetime |
