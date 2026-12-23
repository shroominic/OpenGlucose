# Fasting evidence contract

`openhealth/lib/src/fasting/fasting.dart` estimates the time since the last
food and compares it with an eating window the user sets. The feature is off
by default. It is a wellness reference. It gives no treatment advice, sends no
alerts and cannot confirm that someone fasted.

## Last food

The start of a fast is the latest of these instants before now:

- a manual meal, or a nutrition record from an enabled health connection;
- the last in-range reading before an unanswered rise to at least 10 mg/dL
  above the user's upper reference limit, found in the last 48 hours of the
  selected sensor. If a gap or a provisional reading cuts the rise off, its
  highest reading counts instead.

A rise is an estimate, and the app labels it. Coffee does not end a fast. A
rise has an answer when the log holds a manual entry or recorded food in the
two hours before the peak, or from one hour before the start of a slower
rise. Sleep that covers the start of the rise also answers it. One entry can
answer two close rises, so a snack soon after a logged meal can go unnoticed. An
answer is bookkeeping. It does not claim a cause. **I didn’t eat** saves an
ordinary note at the peak, with an undo action. It answers that peak only.

The 10 mg/dL margin is a product choice that keeps small steps over the limit
from raising questions. The chart asks about rises in the last 24 hours only.

Meals that stay below that level are not detected. Food eaten while glucose is
already above the limit is not detected as a separate meal. A higher limit detects
fewer meals. The settings state the limit and ask the user to log such meals.

## Withheld results

| Condition | Result |
| --- | --- |
| Log not loaded | Hides timer and questions |
| No food found | Asks for the last meal, shows no duration |
| More than one hour without a confirmed reading since the last food | Shows “up to”, no reached goal, no fat-burning level |
| Newest reading below the lower reference limit, even after the connection drops | Hides timer, goal and level |

## When the timer appears

**Now** shows the timer during a fast, in the last hour of the eating window,
and when an active schedule has no known last food. It hides while eating is
open and while glucose is below the lower reference limit. The settings and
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
