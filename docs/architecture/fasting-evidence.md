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

These thresholds are product choices. A rise can have another cause.
Meals can also produce no detected rise. A change in average glucose over
the wear period does not establish sensor error. The first-day reminder
uses sensor age alone and never changes values.

The chart looks back 48 hours before clipping to the visible time range.
It selects up to three recent groups of rises within 24 hours, newest first,
before checking answers. Answering one does not reveal
another prompt. Other rings remain available. The user can ignore all
questions. There are no reminders to label rises.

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
| More than one hour without a confirmed reading since the last food | Shows “up to”, no reached goal, no fat-burning level |
| Newest reading below the lower reference limit, even after the connection drops | Hides timer, goal and level |

## When the timer appears

**Now** shows the timer during a fast, in the last hour of the eating window,
and when an active schedule has no known last food. A possible meal stays
visible for review even inside the eating window. A reading below the lower
reference limit always hides the timer. The settings and
the shaded window on the chart remain available.

## Fat-burning level

The level depends only on the time since food: low below 4 hours, rising from
4 to 12 hours, higher from 12 hours. The app does not show the low level. Glucose readings do not measure it. The
app shows no rate, percentage, ketone value or autophagy claim, and states
that the level is an estimate from time.

The boundaries are a product simplification. A review describes the switch
from glucose to fatty acids and ketones as typically beyond 12 hours after
food stops, depending on liver glycogen and exercise
([Anton et al., 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5783752)).
After an overnight fast, the respiratory quotient differed between
participants in [a study of 192 adults](https://pmc.ncbi.nlm.nih.gov/articles/PMC8371005).
One person can therefore be far from the typical level. The 4-hour boundary
has no direct source here and needs review by the health owner before release.

Fasting can lower glucose in people who use insulin or sulfonylureas
([NIDDK](https://www.niddk.nih.gov/health-information/professionals/diabetes-discoveries-practice/fasting-safely-with-diabetes)).
The settings show a safety note, and the longest choice is 18 hours.

## Storage and recovery

`openHealth.fasting.v1` in platform preferences stores whether the feature is
on, the opening time and the window length. Invalid data turns it off. Fasts,
estimates and levels are recalculated in memory and never stored or sent.
Older builds ignore the preference. Removing the feature needs no migration.
