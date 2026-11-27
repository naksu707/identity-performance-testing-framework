# Test cases

Performance scenarios for Keycloak (OAuth 2.0 / OpenID Connect), run with Apache JMeter against a private Docker environment.

## Environment

| Item       | Value                                                                                                 |
| ---------- | ----------------------------------------------------------------------------------------------------- |
| Server     | Keycloak 26.4 in development mode, with PostgreSQL 17 (`docker-compose.yml`)                          |
| Realm      | `shop`, imported at startup from `keycloak/realm-export.json`                                         |
| Clients    | `shop-web` (the app users log in to, password grant) and `shop-api` (a backend that validates tokens) |
| Test users | 50 users from `data/users.csv`, created before the test and deleted after it                          |

## User journey

Every virtual user repeats this journey for the whole test, as a new person each time, with a think time (1 s by default) before each request.

| ID      | Step                          | Request                                                     | Share of users | Checks                                                                    |
| ------- | ----------------------------- | ----------------------------------------------------------- | -------------- | ------------------------------------------------------------------------- |
| PERF-01 | Wrong password                | `POST /token`, password grant with a wrong password         | 5%             | Status 401, `"error": "invalid_grant"`                                    |
| PERF-02 | Log in                        | `POST /token`, password grant, `scope=openid`               | 100%           | Status 200, `"token_type": "Bearer"`; access and refresh tokens extracted |
| PERF-03 | Use the app                   | `GET /userinfo` with `Authorization: Bearer <access token>` | 100%           | Status 200, `preferred_username` is the user who logged in                |
| PERF-04 | Keep the session alive        | `POST /token`, refresh token grant                          | 50%            | Status 200, a new access token; the new tokens replace the old ones       |
| PERF-05 | A backend validates the token | `POST /token/introspect` as `shop-api`                      | 30%            | Status 200, `"active": true`                                              |
| PERF-06 | Log out                       | `POST /logout` with the refresh token                       | 100%           | Status 204                                                                |

The expected 401 of PERF-01 counts as a success: the assertion checks the status code itself.

## Setup and teardown

| ID          | Step                  | Request                                                     | Checks                                                       |
| ----------- | --------------------- | ----------------------------------------------------------- | ------------------------------------------------------------ |
| SETUP-01    | Get an admin token    | `POST /realms/master/.../token` as `admin-cli`              | Status 200                                                   |
| SETUP-02    | Create each test user | `POST /admin/realms/shop/users`, one per row of `users.csv` | Status 201, or 409 when the user is left from an earlier run |
| TEARDOWN-01 | Find each test user   | `GET /admin/realms/shop/users?username=…&exact=true`        | Status 200, user id extracted                                |
| TEARDOWN-02 | Delete each test user | `DELETE /admin/realms/shop/users/{id}`                      | Status 204                                                   |

Setup and teardown requests are left out of the dashboard and of the performance goals.

## Load profiles

| Profile  | Users                                                                | Ramp-up           | Duration | Purpose                                       | Goals enforced                            |
| -------- | -------------------------------------------------------------------- | ----------------- | -------- | --------------------------------------------- | ----------------------------------------- |
| `smoke`  | 1                                                                    | 1 s               | 1 min    | The plan and the environment work             | Response times and error rate             |
| `load`   | 50                                                                   | 2 min             | 10 min   | The expected peak of a normal day             | Response times, error rate and throughput |
| `stress` | 25, plus 275 added steadily over 15 min (25 → 300)                   | 30 s, then 15 min | 16 min   | Where the server starts to break              | Reported, never fail the run              |
| `spike`  | 10, plus 190 arriving in 10 s at minute 3, for 2 min (10 → 200 → 10) | 10 s              | 10 min   | The impact of a sudden rush, and the recovery | Reported, never fail the run              |
| `soak`   | 30                                                                   | 1 min             | 1 hour   | Stability over time                           | Response times and error rate             |

## Performance goals

Checked by `scripts/check-slas.sh` on the dashboard statistics of each run.

| Metric                         | Goal     | Profiles          |
| ------------------------------ | -------- | ----------------- |
| Log in, 95th percentile        | < 500 ms | smoke, load, soak |
| Get user info, 95th percentile | < 200 ms | smoke, load, soak |
| Error rate                     | < 1%     | smoke, load, soak |
| Logins per second              | ≥ 7      | load              |

The throughput goal follows from the design of the load profile: 50 users each repeat a journey of about 4 requests with 1 s of think time before each one, so a journey takes about 4 s and the profile can produce about 12 logins per second at most (the load run produced 11.5). The goal checks that the server keeps up with that pace. The stress and spike profiles are the ones that look for the maximum throughput.
