# Test strategy

The approach used to test the performance of a single sign-on server, [Keycloak](https://www.keycloak.org/), with Apache JMeter.

## 1. Goals

- Measure how fast users can log in and use their session at the load expected on a normal day.
- Find the breaking point: the number of users at which response times or errors go past the goals.
- Check how the server behaves during a sudden rush of logins, and how quickly it recovers.
- Check that the server stays stable over a long period, without slowing down or failing more over time.

## 2. Test types

| Type             | Question it answers                                     | Profile  |
| ---------------- | ------------------------------------------------------- | -------- |
| Smoke            | Do the plan and the environment work?                   | `smoke`  |
| Load             | Does it meet the goals at the expected peak?            | `load`   |
| Stress           | Where does it break, and how?                           | `stress` |
| Spike            | What happens during a sudden rush, and does it recover? | `spike`  |
| Soak (endurance) | Does it stay stable for an hour?                        | `soak`   |

## 3. Workload model

- **One realistic journey**, not isolated requests: wrong password (5%), log in, user info, refresh (50%), token introspection by a backend (30%), log out.
- **Think time** of 1 s before each step, so each virtual user behaves like a person and not like a loop of requests.
- **A different user** per iteration, from a CSV of 50 test users, and a new session each time.
- **Correlation:** tokens are taken from each response and sent in the next requests, as a real client does.

## 4. What is in and out of scope

**In scope:** the OpenID Connect endpoints a web app uses (token, userinfo, introspection, logout), with the password and refresh token grants.

**Out of scope:** the login page in a browser (authorization code flow with HTML forms), the Admin console, federation with LDAP or social providers, multi-node clusters, and front-end performance.

## 5. Metrics and goals

| Metric                        | Why it matters                                                               | Goal                                                  |
| ----------------------------- | ---------------------------------------------------------------------------- | ----------------------------------------------------- |
| 95th percentile response time | What almost every user experiences, without being skewed by one slow request | Log in < 500 ms; user info < 200 ms                   |
| Error rate                    | Failed logins lock people out                                                | < 1% (expected 401s of wrong passwords are successes) |
| Throughput                    | Whether the server keeps the pace of the profile                             | ≥ 7 logins/s at the load profile                      |
| APDEX                         | A single satisfaction score from the dashboard                               | Reported                                              |

Averages are reported but never used as goals, because they hide slow requests.

## 6. Environment

- Keycloak 26.4 and PostgreSQL 17 in Docker Compose, on a private network, with the `shop` realm imported at startup.
- The same environment locally and in CI (a standard GitHub runner with 2 to 4 CPUs).
- JMeter runs in non-GUI mode on the same machine as Keycloak. Results compare runs with each other and show trends; they are not the capacity of a production cluster.
- **Load is only ever generated against this private environment.**

## 7. Test data

50 synthetic users from `data/users.csv`, created through the Admin API before each run and deleted after it. No real accounts or personal data are used.

## 8. Entry and exit criteria

**Entry:** the `shop` realm answers `/.well-known/openid-configuration`, and the smoke profile passes.

**Exit:** smoke, load and soak meet every goal; stress and spike results are analyzed and documented in [`results.md`](results.md).

## 9. Reporting

- JMeter HTML dashboard of every run: percentiles, throughput, errors, response times over time and APDEX.
- The goals table in the summary of every GitHub Actions run.
- The latest dashboard published on GitHub Pages, and the raw results kept as an artifact.
- Findings, with numbers and charts, in [`results.md`](results.md).
