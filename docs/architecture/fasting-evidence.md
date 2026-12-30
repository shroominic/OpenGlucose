# Fasting evidence contract

`openhealth/lib/src/fasting/fasting.dart` estimates the time since the last
food and compares it with an eating window the user sets. The feature is off
by default. It is a wellness reference. It gives no treatment advice, sends no
alerts and cannot confirm that someone fasted.

## Last food

The timer starts at the latest logged meal, enabled nutrition record or
later unexplained rise on the selected sensor. A rise restarts the timer
as a **possible meal**. It creates no journal entry. The app checks the
last 48 hours of confirmed readings in the chosen display units, before
optional chart cleanup.

- A local climb can count within the reference range. Its baseline is the
  lowest adjacent pair in the preceding hour, using the higher reading of
  each pair. The climb must reach 12 mg/dL above baseline and stay at least
  10 mg/dL above it for four minutes. A decline of 8 mg/dL closes the
  rise. A qualifying climb is already reviewable before that decline.
- A crossing that reaches at least 10 mg/dL above the upper limit can
  also count. Use the last reading at or below the limit before the crossing.
  If a local climb already qualified, keep its original start and answers.
  Merge detections at the same maximum. After a sustained climb turns
  down, a brief higher rebound within the same crossing must keep the
  original onset and answer. A second sustained climb gets its own
  baseline and question. A high starting level alone has no observed
  onset. Gaps can cut a rise short. Open, interrupted and
  completed rises all restart the estimate at the observed onset.
- Provisional values never supply evidence. A provisional copy does not
  invalidate a confirmed reading. Conflicting confirmed times or sensor
  minutes interrupt the scan. For live broadcasts at most five minutes
  apart, a numbered backfill can establish continuity between them.
- A change in sampling rate uses local intervals on the chart and in the
  detector. A five-minute step needs a matching neighbor in a faster
  stream. Up to 15 seconds of clock drift is allowed only when the
  sensor's own minute numbers also confirm the five-minute step.

These thresholds are product choices. A rise can have another cause.
Meals can also produce no detected rise. A change in average glucose over
the wear period does not establish sensor error. The first-day reminder
uses sensor age alone and never changes values.

The chart looks back 48 hours before clipping to the visible time range.
It selects up to three recent groups of rises within 24 hours, newest first,
before checking answers. Answering one does not reveal
another prompt. Other rings remain available. The user can ignore all
questions. **Review recent rises** opens other unanswered rises from
the last 24 hours, including those outside the current window. It is
available when the dashboard has a verified live reading and no active
transfer. There are no reminders to label rises.

Recorded food in the two hours before a peak can
answer it. For a slow rise the window can extend to one hour before
its start. A preceding notable peak cuts off the window. An entry cannot
answer two peaks. A manual non-food entry must start by the peak and end
no earlier than 30 minutes before the rise or the start of the answer window.
Sleep must overlap the onset window. Imported sleep and workouts are only context.
**I didn’t eat** saves an ordinary note at that peak with an undo action.
An exercise or other non-food answer restores the preceding start.
The app cannot establish cause from timing.

## Local replay

The [private replay test](../../openhealth/README.md#replay-local-csv-files-privately)
compares two ways of finding rises. It counts the app's notable peaks once
per full session. Daily checkpoints compare the chart with the 48-hour
fasting estimate, then check that answering the latest rise with **I didn’t
eat** restores the previous estimate.

The separate retrospective check takes a three-reading median of confirmed
values and splits at intervals over six minutes or non-increasing times.
It looks for a local maximum at least 15 mg/dL above a low in the preceding
hour with at least four minutes at or above 10 mg/dL over that low.
It tracks the maximum until an 8 mg/dL decline or the end of the segment.
It pairs peaks in time order, at most once each, within 15 minutes.
It also flags single readings at least 10 mg/dL above both neighbors when
each neighbor is within five minutes. It reports spans up to four minutes
separately from longer spans.

These checks find disagreements to inspect. They cannot identify actual
meals, measure fasting accuracy or establish a false-positive rate without
an independent activity log. They never change the readings or the app's
detection thresholds.

## Withheld results

| Condition | Result |
| --- | --- |
| Log not loaded | Hides timer and questions |
| No food found | Asks for the last meal, shows no duration |
| More than one hour without a confirmed reading since the last food | Shows “up to” and withholds the goal indicator |
| Confirmed reading below the lower reference limit, even with a newer provisional point | Hides timer and goal |
| No current confirmed reading or an active history download | Hides timer, activity overlays, eating window and questions. An open fasting sheet pauses the estimate. |

## When the timer appears

With current data, **Now** shows the timer during a fast, in the last hour
of the eating window, and when an active schedule has no known last food.
A possible meal stays visible for review even inside the eating window.
The details show elapsed time, the user's chosen goal and the basis for
the estimate. The app makes no inference about metabolism from elapsed time.
The user can still edit the plan in Settings and record meals in Log.

## Safety

Fasting can lower glucose in people who use insulin or sulfonylureas
([NIDDK](https://www.niddk.nih.gov/health-information/professionals/diabetes-discoveries-practice/fasting-safely-with-diabetes)).
The settings show a safety note, and the longest choice is 18 hours.

## Storage and recovery

`openHealth.fasting.v1` in platform preferences stores whether the feature is
on, the opening time and the window length. Invalid data turns it off. The
app recalculates estimates in memory and never stores or sends them.
Older builds ignore the preference. Removing the feature needs no migration.
