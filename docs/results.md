# Results and findings

| Field                 | Value                                                                       |
| --------------------- | --------------------------------------------------------------------------- |
| **System under test** | Keycloak 26.4 with PostgreSQL 17, in Docker                                 |
| **Where it ran**      | GitHub Actions, standard `ubuntu-latest` runner (JMeter and Keycloak share it) |
| **Date**              | November 2026                                                               |
| **Test plan**         | [`test-plan.md`](test-plan.md) · goals in [`test-cases.md`](test-cases.md) |

## 1. Summary

| Profile    | Users         | Login p95  | `userinfo` p95 | Errors | Verdict                                    |
| ---------- | ------------- | ---------- | -------------- | ------ | ------------------------------------------ |
| **Smoke**  | 1             | 100 ms     | 33 ms          | 0%     | ✅ Every goal met                          |
| **Load**   | 50            | 99 ms      | 3 ms           | 0%     | ✅ Every goal met, 11.5 logins per second  |
| **Stress** | 25 → 300      | 806 ms     | 37 ms          | 0%     | ⚠️ Login slows down past ~220 users        |
| **Spike**  | 10 → 200 → 10 | 183 ms     | 6 ms           | 0%     | ✅ Absorbed the rush and recovered in 1 min |
| **Soak**   | 30            | 41 ms      | 2 ms           | 0%     | ✅ Stable for 1 hour, no slow-down         |

**In one sentence:** on a standard CI machine, Keycloak serves a normal day, a sudden rush of 200 users and a full hour of steady traffic without a single error; the limit is the login step, which slows down from about 220 users because checking passwords is CPU-heavy, while every other request stays fast.

## 2. Load: a normal busy day

50 users for 10 minutes, each repeating the full journey with 1 s of think time.

| Metric                             | Result | Goal    | Status |
| ---------------------------------- | ------ | ------- | ------ |
| Log in, 95th percentile            | 99 ms  | < 500   | ✅     |
| Get user info, 95th percentile     | 3 ms   | < 200   | ✅     |
| Error rate                         | 0%     | < 1%    | ✅     |
| Logins per second                  | 11.5   | ≥ 7     | ✅     |

**Finding:** at the expected peak, the server has a wide margin. Login answers 5 times faster than its goal and throughput is close to the most this profile can produce (about 12 logins per second, set by the think time, not by the server).

## 3. Stress: where it breaks

The base load stays at 25 users while extra users are added steadily, up to about 300, over 15 minutes.

| Request            | Requests | Errors | Average | Median | 95th pct | 99th pct | Per second |
| ------------------ | -------- | ------ | ------- | ------ | -------- | -------- | ---------- |
| Log in             | 36 252   | 0      | 204 ms  | 211 ms | 806 ms   | 1084 ms  | 37.8       |
| Get user info      | 36 141   | 0      | 6 ms    | 3 ms   | 37 ms    | 183 ms   | 37.7       |
| Log out            | 36 023   | 0      | 9 ms    | 7 ms   | 44 ms    | 198 ms   | 37.6       |
| Refresh the token  | 18 039   | 0      | 16 ms   | 11 ms  | 28 ms    | 127 ms   | 18.9       |
| Validate the token | 10 811   | 0      | 7 ms    | 2 ms   | 12 ms    | 116 ms   | 11.3       |
| Wrong password     | 1 812    | 0      | 192 ms  | 53 ms  | 749 ms   | 969 ms   | 1.9        |
| **Total**          | **139 078** | **0** | 62 ms | 20 ms  | 809 ms   | 1094 ms  | **144.9**  |

Average login time, minute by minute, against the number of active users:

| Active users | Log in (average) | What happens                         |
| ------------ | ---------------- | ------------------------------------ |
| 40 – 200     | 40 – 65 ms       | Flat: the server has spare capacity  |
| ~220         | 80 ms            | Starts to rise                       |
| ~235         | 150 ms           | Degrading                            |
| ~255         | 260 ms           | The 95th percentile passes 500 ms    |
| ~272         | 560 ms           | Even the average misses the goal     |
| ~290         | 740 ms           | Highest load of the run              |

**Findings:**

1. **Breaking point: about 220 users** (around 145 requests and 38 logins per second). Below it, response times do not change; above it, login time grows quickly. The 95th percentile of login passes the 500 ms goal at roughly 240 – 255 users.
2. **It degrades, it does not fail.** 139 078 requests and not one error: Keycloak queues the extra logins and makes users wait rather than rejecting them. For a login server this is the right behavior.
3. **The bottleneck is password checking.** Only *Log in* and *Wrong password* slow down, the two requests that hash a password (a deliberately slow, CPU-heavy step). Requests that only work with tokens (*userinfo*, *refresh*, *validate*, *logout*) stay under 40 ms at the 95th percentile.

**What it means for a team:** to support more simultaneous logins, add CPU or Keycloak instances; tuning the database or the token endpoints would not move the limit. Fewer password logins (longer sessions, refresh tokens instead of logging in again) also raise capacity.

## 4. Spike: a sudden rush

10 users for the whole run; at minute 3, 190 extra users arrive in 10 seconds, stay for 2 minutes and leave.

| Metric                         | Result | Goal  | Status |
| ------------------------------ | ------ | ----- | ------ |
| Log in, 95th percentile        | 183 ms | < 500 | ✅     |
| Get user info, 95th percentile | 6 ms   | < 200 | ✅     |
| Error rate                     | 0%     | < 1%  | ✅     |

| Moment                   | Active users | Log in (average) |
| ------------------------ | ------------ | ---------------- |
| Before the spike         | 10           | 31 – 38 ms       |
| During the spike         | ~200         | 90 ms            |
| End of the spike         | ~200 → 10    | 57 ms            |
| 1 minute after the spike | 10           | 27 ms            |

**Findings:**

1. **The rush is absorbed.** Going from 10 to 200 users in 10 seconds triples the average login time (to 90 ms), but every request stays well within its goal and nothing fails.
2. **Recovery is immediate.** One minute after the extra users leave, login time is back to its starting level (27 ms) and stays flat until the end. No slow tail, no leftover errors.
3. **Consistent with stress.** 200 users is just under the ~220 breaking point, so the spike lands on the edge of the comfortable zone without crossing it.

## 5. Soak: stability over time

30 users for 1 hour, repeating the full journey with 1 s of think time.

| Metric                         | Result | Goal  | Status |
| ------------------------------ | ------ | ----- | ------ |
| Log in, 95th percentile        | 41 ms  | < 500 | ✅     |
| Get user info, 95th percentile | 2 ms   | < 200 | ✅     |
| Error rate                     | 0%     | < 1%  | ✅     |

| Request            | Requests | Errors | Average | Median | 95th pct | 99th pct |
| ------------------ | -------- | ------ | ------- | ------ | -------- | -------- |
| Log in             | 27 543   | 0      | 30 ms   | 26 ms  | 41 ms    | 102 ms   |
| Get user info      | 27 532   | 0      | 1 ms    | 1 ms   | 2 ms     | 2 ms     |
| Log out            | 27 519   | 0      | 4 ms    | 2 ms   | 4 ms     | 68 ms    |
| Refresh the token  | 13 763   | 0      | 7 ms    | 4 ms   | 8 ms     | 76 ms    |
| Validate the token | 8 256    | 0      | 1 ms    | 1 ms   | 2 ms     | 4 ms     |
| Wrong password     | 1 377    | 0      | 24 ms   | 23 ms  | 35 ms    | 42 ms    |
| **Total**          | **105 990** | **0** | 10 ms | 2 ms   | —        | —        |

Average login time over the hour (from the minute-by-minute dashboard data):

| Period          | Log in (average)                  |
| --------------- | --------------------------------- |
| Minutes 1 – 2   | 35 – 45 ms (warm-up)              |
| Minutes 3 – 10  | 28 – 32 ms                        |
| Minutes 11 – 50 | 27 – 34 ms, a few isolated minutes up to 48 ms |
| Minutes 51 – 61 | 27 – 32 ms                        |

**Findings:**

1. **No slow-down over time.** Login takes about 28 ms at minute 5 and about 28 ms at minute 60; `userinfo` stays between 1 and 5 ms the whole hour. A memory leak or a growing database would show as a line that rises; this one stays flat.
2. **No errors in 105 990 requests**, and the 30 users stayed active the whole hour.
3. **Only a short warm-up.** The first two minutes are slower (up to 45 ms) while Java compiles the code paths it uses most; after that the server reaches its normal speed and keeps it.
4. **Isolated bumps, no trend.** A few single minutes reach 40 – 48 ms and come back down the next minute. They are most likely Java garbage collection or noise from the shared CI machine, and they do not repeat or grow.

## 6. Limits of these results

- JMeter and Keycloak share the same GitHub runner, so part of the CPU goes to generating the load. A dedicated server would have a higher breaking point; the shape of the results (where it slows down and why) is the useful finding, not the exact number.
- The minute-by-minute values come from the dashboard charts, which average each minute. The breaking point is therefore given as a range.
- The one-hour soak shows that nothing grows over an hour; slower leaks would need runs of several hours.
- Each profile was run once. GitHub runners vary a little between runs, so small differences on a rerun are expected.
