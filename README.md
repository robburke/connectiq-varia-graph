# Modern, Varia-Safe Graphs for the Garmin Edge 1000

Four Connect IQ data fields, **Power**, **Cadence**, **Heart Rate**, and **Speed**, that bring big, legible, **live graph visualizations** to the aging **Garmin Edge 1000**, and keep your numbers readable even when a Garmin Varia radar is warning you about traffic behind.

> Made for Edge 1000 owners who want the kind of graph dashboards the newer Edge units (1040/1050) have, and **especially for anyone whose eyes aren't what they used to be.** Big numbers, clear colours, glance and go.

![On the bike: Power, Heart Rate, and Cadence with live graphs on a Garmin Edge 1000](docs/on-the-bike.jpg)

*The real glance test, on the road: Power 182 / Heart Rate 139 / Cadence 88, each with its own live graph, plus distance. Readable at speed in real light.*

The fields up close (simulator):

| Power | Heart Rate | Cadence | Speed |
|:---:|:---:|:---:|:---:|
| ![Power](docs/screenshot-power.png) | ![Heart Rate](docs/screenshot-hr.png) | ![Cadence](docs/screenshot-cadence.png) | ![Speed](docs/screenshot-speed.png) |

*The fields with live (simulated) data: small metric icon + big number on the left, colour-coded auto-scaling graph on the right.*

## Why this exists

The Edge 1000 (2014) **can't run modern Connect IQ graph dashboards**, its hardware and API are too old, and the store's "compatible devices" list is misleading (modern fields appear installable but won't actually run on it). On top of that, the stock graph fields are small and render the current value on the **right edge**, which is exactly where a **Varia radar draws its threat bar**, hiding the number you most want to see when a car is behind you.

These fields fix both problems: a **big number on the left** (always readable, where the radar overlay can't reach) with a **live, colour-coded graph** filling the rest.

## What each field gives you

- **Big auto-sized number** in the device's largest font, with a small metric icon stacked above it (lightning / heart / rotation ring / chevron). The number is sized and positioned exactly like the **stock** fields' digits, by measuring the fonts' true digit ink, so the fields sit flush beside built-in ones on a 4- or 5-field screen.
- **Live rolling graph** that **auto-scales** to your recent data so the variation always fills the height, smoothed so the axis glides instead of jittering.
- **Zone colours that carry the meaning**, so the floating graph stays honest:
  - **Power** — Coggan-style zones by % FTP.
  - **Heart Rate** — your **actual device HR zones**, read from your Garmin profile and auto-updating.
  - **Cadence** — a configurable **target band** (default green 85-100 rpm) to encourage a smooth, higher spin; fully tunable and switchable to plain grey.
  - **Speed** — one calm blue (speed has no universal zones; the sparkline's shape carries the trend). Shown as a big integer with a small decimal, like the stock Distance field, in your device's units (km/h or mph). A stop is plotted as a real 0, not a gap.
- **Varia-safe layout**: numbers stay on the left; a small right margin (default 10px) is kept clear for the radar bar.
- **Automatic dark mode**: the fields follow the device's day/night theme. Set **Display > Color Mode > Auto** on the Edge and they flip to a black background with a light number at dusk on their own, no setting to toggle, no separate field.

## Compatibility

Built and ridden on the **Edge 1000 / Explore 1000**. The manifests also target Edge 520/820/1030/530/830/520 Plus and should run there (PRs welcome).

One hardware limit worth knowing: the Edge 1000's API has **no power-zone access** (`getPowerZones` is a newer-device call), so **FTP is a manual setting** on the 1000. HR zones *do* auto-read.

## Settings

Edit in Garmin Express (device → the field's settings):

| Setting | Default | Applies to |
|---|---|---|
| FTP (watts) | 200 | Power, set yours; the 1000 can't auto-read it |
| Max HR fallback (bpm) | 185 | HR, only used if zones aren't available |
| Graph window (seconds) | 120 | all |
| Right margin px (Varia) | 10 | all |
| Cadence: colour bars | on | Cadence, off = clean grey |
| Cadence grey/green/red cutoffs | 70 / 85 / 100 / 110 | Cadence |

The fields share one settings list, so each shows the others' options too; just ignore the ones that don't apply. Speed has no settings of its own beyond the shared window and margin; it follows the device's units automatically.

## Build it

Requires the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) (provides `monkeyc`) and a JDK. See [`NEXT-STEPS.md`](NEXT-STEPS.md) for SDK/JDK/device-id gotchas.

1. Generate a developer key once:
   ```sh
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key -nocrypt
   ```
2. Build all four:
   ```sh
   ./build.sh            # or build.ps1   ->  bin/VariaSafe-power.prg, -cadence.prg, -hr.prg, -speed.prg
   ```

## Install it

Connect the Edge over USB and copy whichever fields you want:

```sh
cp bin/VariaSafe-*.prg /<EDGE>/GARMIN/Apps/
```

Eject, unplug, then assign each to a data screen (**→ Connect IQ**). Since v1.1 the numbers match the stock fields' size on 4- and 5-field screens, so a full 5-up dashboard (four graphs + stock Distance) reads exactly like a native screen; 1- or 2-field screens still give the biggest digits of all. Sideloading is the only reliable install path for the Edge 1000.

## How it was made

Built collaboratively by **Rob Burke** and Claude Code in an afternoon — the story of the build is on Rob's site: **[Man, Machine, Drawer](https://robburke.net/side-quests/man-machine-drawer/)**. From "my hand-me-down Edge 1000 is hard to read on the road" to a compiled, sideloaded graph suite. The data-visualization choices, dynamic autoscale with zone colour, the sparkline-style layout, the cadence target band, lean on Edward Tufte's principles and a bit of cycling-coaching research.

v1.1 added the Speed field and made every field's digits match the stock fields pixel-for-pixel, which took measuring the true digit ink inside Garmin's padded fonts and reading the stock layout geometry out of the device definition. The full testing method (including how to drive the simulator's multi-field layouts programmatically) is documented in a comment block in [`source/GraphFieldBase.mc`](source/GraphFieldBase.mc).

## License

MIT, see [LICENSE](LICENSE). Share, fork, and improve, especially if it helps you keep your eyes on the road.

## Disclaimer

Garmin, Edge, Varia, and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries. This is an independent, community project, not affiliated with, endorsed by, or supported by Garmin. Use at your own risk; sideload at your own discretion.
