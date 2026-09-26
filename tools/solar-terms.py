"""Prints the rows of `TERMS` in crates/core/src/season.rs (ADR-0092).

Every instant the sun's apparent longitude of date crosses a multiple of
fifteen degrees - the start of each of the twenty-four solar terms - from the
December solstice of FIRST to the December solstice of LAST, as
`(unix_ms, step), // UTC` with step = longitude / 15 (0 is the spring equinox).

This is a generator, not a dependency: nothing in the app or the core runs it.
It needs PyEphem, which does not have to be installed anywhere permanent:

    pip install --target /tmp/pylib ephem
    PYTHONPATH=/tmp/pylib python tools/solar-terms.py 2024 2040

**Then check one or more new years against the published table before
pasting a single row.** Japan's National Astronomical Observatory publishes
each year's terms (暦要項, 二十四節気) at
https://eco.mtk.nao.ac.jp/koyomi/yoko/<year>/rekiyou<yy>2.html - every date
must agree, and every time must be within a minute of the observatory's.
2025, 2026 and 2027 were checked on 26 Sep 2026: all dates agree and the worst
instant was 40 seconds from the observatory's rounded minute.
"""

import calendar
import datetime
import math
import sys

import ephem  # PyEphem 4.2.1 when the table was made


def longitude(date: ephem.Date) -> float:
    """The sun's apparent geocentric ecliptic longitude of date, in degrees."""
    sun = ephem.Sun(date)
    ecliptic = ephem.Ecliptic(ephem.Equatorial(sun.ra, sun.dec, epoch=date), epoch=date)
    return math.degrees(ecliptic.lon) % 360


def crossing(target: float, guess: ephem.Date) -> ephem.Date:
    """When the longitude passes `target`, within three days of `guess`."""
    lo, hi = ephem.Date(guess - 3), ephem.Date(guess + 3)

    def off(d: ephem.Date) -> float:
        return ((longitude(d) - target + 180) % 360) - 180

    f_lo = off(lo)
    for _ in range(60):  # six days halved sixty times is far under a second
        mid = ephem.Date((lo + hi) / 2)
        f_mid = off(mid)
        if (f_lo < 0) == (f_mid < 0):
            lo, f_lo = mid, f_mid
        else:
            hi = mid
    return ephem.Date((lo + hi) / 2)


def main(first: int, last: int) -> None:
    # Sanity against the equinox PyEphem computes by its own method.
    equinox = ephem.next_equinox(f"{first + 1}/9/1")
    assert abs(crossing(180, equinox) - equinox) * 86400 < 5, "the root finder drifted"

    rows = [(crossing(270, ephem.Date(f"{first}/12/21")), 18)]
    step = 18
    while True:
        step = (step + 1) % 24
        at = crossing(step * 15, ephem.Date(rows[-1][0] + 15.2))
        if at.datetime().year > last:
            break
        rows.append((at, step))

    year = None
    for at, step in rows:
        moment = at.datetime().replace(microsecond=0) + datetime.timedelta(
            seconds=round(at.datetime().microsecond / 1e6)
        )
        if moment.year != year:
            year = moment.year
            print(f"    // {year}")
        ms = calendar.timegm(moment.timetuple()) * 1000
        print(f"    ({ms}, {step}), // {moment:%Y-%m-%d %H:%M} UTC")
    print(f"// {len(rows)} rows", file=sys.stderr)


if __name__ == "__main__":
    main(int(sys.argv[1]), int(sys.argv[2]))
