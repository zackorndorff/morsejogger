# Release notes

One section per App Store build, newest first. The text under each heading is written for players and is meant to be pasted into App Store Connect's "What's New" box as it is: plain text, no Markdown inside the notes, and under 4,000 characters. Leave out changes nobody using the app would notice (refactors, tests, build scripts, documentation).

Changes merged since the last build go under "Unreleased". When a build is uploaded, rename that heading to the version and build number (`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`) and the date, and start a new "Unreleased" section.

## Unreleased

- ARRL 10 Meter: a DX station's serial number that you copy with cut numbers (for example 7T for 70) is now logged as digits, so the log no longer shows it next to the expected value as if it were wrong.
- ARRL 10 Meter: a wrong serial number is now reported as a serial number error, and the correct one is shown with three digits (for example 066).
- The settings screen now describes the ARRL DX exchange as state or power, the ARRL 10 Meter exchange as state, serial number or ITU region, and the ALL JA and ACAG exchanges as including the power letter.
- In every contest, a mistake in the log now names the part of the exchange you got wrong, as Morse Runner does: for example ZN for a CQ zone, ST for a state, PWR for power, NAME for a name and CL for a Field Day class. Before, most of these showed NR or EXCH.

## 0.0.2 (2)

- Your callsign now starts as N0CALL until you set your own.
- The Super Check Partial call list is checked for updates at most once a day, and is downloaded again only when it has changed.

## 0.0.1 (1)

- First release.
