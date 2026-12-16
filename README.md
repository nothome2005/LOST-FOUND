<div align="center">
  <a href="https://github.com/nothome2005/LOST-FOUND/tree/main">
    <img src="https://raw.githubusercontent.com/nothome2005/LOST-FOUND/dev/.github/assets/github_banner.png" width="100%" alt="LOST&amp;FOUND — Terminal 04 Banner">
  </a>
  <p>
    <strong>Crack open unclaimed luggage, hunt down contraband, and automate your airport sorting hangar under the wing of the An-225 Mriya.</strong>
  </p>
  <p>
    <strong>English</strong> | <a href="README.uk.md">Українська</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-0.9.0-D99B26" alt="Version 0.9.0">
    <img src="https://img.shields.io/badge/Engine-Godot%204.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
    <img src="https://img.shields.io/badge/Genre-Inspection%20%26%20Automation-D94E28" alt="Inspection & Automation">
    <img src="https://img.shields.io/badge/Platform-Windows%20%7C%20Linux-2A1F18" alt="Windows | Linux">
  </p>
</div>

> **Clean Runtime Branch (`main`):** This branch contains only the files needed to open and run **LOST&amp;FOUND** in **Godot 4.8**.  
> Looking for contributor docs, Blender/audio source pipelines, GDDs, and test suites? Switch to **[`dev`](../../tree/dev)**.

---

## About the Game

Welcome to **Terminal 04** — a retro-industrial airport Lost &amp; Found hangar from the late 80s–90s where the giant **An-225 Mriya** cargo plane arrives loaded with mountains of unclaimed baggage.

There are no artificial day timers or shift cutoffs: your shift is one continuous operation to inspect, sort, and completely unload both the starting hangar pile and the **An-225** cargo hold.

- **Tactile First-Person Inspection:** Carry suitcases and trunks from the pile to your steel workbench. Pop latches, unzip seams by hand, and solve mechanical locks: 3-digit combination dials decoded via flight tags, scribbled math clues, or invisible **UV ink**; padlocks opened with a **lockpick** reaction skill check; security zip-ties snipped with **cutters**; or bypass dials with an electronic **decoder**.
- **Security Directives &amp; Pneumatic Tubes:** Check the latest Security Service circulars on your **Claims Board** and retro **CRT terminal**. Drop legitimate belongings into the **Green Tube (`ACCEPT`)**, route flagged contraband into the **Red Tube (`REJECT`)**, and send cleared luggage into the **Archive Lift**.
- **Paper Dossier &amp; Collectibles (`Tab`):** Open your 80s-style kraft dossier to unlock **23 equipment upgrades**, track **26 standard finds + 9 hidden Easter eggs** in your **Bestiary** (and display curiosities on your trophy shelf), and earn **12 service commendations**.
- **Modular Hangar Automation:** Reinvest credits into machines that work independently and synergize together: an autonomous **Baggage Turtle**, a **Sorting Conveyor** with **X-Ray Scanner (`SCAN-04`)** and **Pneumatic Flipper**, a **Ground Vacuum Hopper** at the aircraft ramp, and an **Auto-Workbench** (`Bench Opener` + `Confiscator Arm`). Rare anomalies trigger an alarm for manual review on your bench.

---

## Screenshots

<table>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/nothome2005/LOST-FOUND/dev/.github/assets/screen_hangar.jpg" alt="Terminal 04 Hangar">
      <br><sub><b>Terminal 04 Hangar</b> — Warm golden-hour lighting &amp; sorting line</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/nothome2005/LOST-FOUND/dev/.github/assets/screen_workbench.jpg" alt="Workbench Inspection">
      <br><sub><b>Inspection Workbench</b> — Tactile luggage opening &amp; pneumatic tubes</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/nothome2005/LOST-FOUND/dev/.github/assets/screen_automation.jpg" alt="X-Ray Scanner and Conveyor">
      <br><sub><b>Automated Sorting Line</b> — Conveyor, X-Ray scanner &amp; archive receiver</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/nothome2005/LOST-FOUND/dev/.github/assets/screen_mriya.jpg" alt="An-225 Mriya on the Airfield">
      <br><sub><b>An-225 Mriya</b> — Unload the giant cargo hold on the apron</sub>
    </td>
  </tr>
</table>

---

## Controls

| Input | Action |
| :--- | :--- |
| **W, A, S, D** | Move around the hangar and airfield |
| **Shift** | Sprint |
| **E** | Interact / Pick up / Place on workbench / Use terminal &amp; buttons |
| **F** | Quick-inspect baggage |
| **Left Mouse Button (`LMB`)** | Turn combination dials, unlatch, unzip, drag items into tubes |
| **Right Mouse Button (`RMB`)** | Drop or toss held item |
| **Q** or **1 – 4** | Cycle / select inspection tool (UV Lamp, Cutters, Lockpick, Decoder) |
| **V** | Toggle UV lamp |
| **Tab** | Open Service Dossier (Tech Tree, Bestiary, Achievements) |
| **H** / **F1** | Open Field Manual / Tutorial Notebook (`A` / `D` to flip pages) |
| **Esc** | Pause menu &amp; Settings |
| **`[` / `]` / `\`** | Cycle / reset visual shader presets |

---

## How to Run in Godot Editor

1. Clone or download this repository (**`main`** branch):
   ```bash
   git clone -b main https://github.com/nothome2005/LOST-FOUND.git
   ```
2. Install **Godot Engine 4.8** (Standard build with `Forward Plus` support).
3. Launch **Godot Project Manager** → click **Import** → select `project.godot` inside the repository folder → click **Import &amp; Edit**.
4. Press **Play (`F5`)** (the entry scene is the interactive dossier menu `scenes/ui/dossier_menu.tscn`) and click **PLAY** to enter Terminal 04.

---

## Minimum System Requirements

- **OS:** Windows 10/11 (64-bit) or Linux (64-bit)
- **Graphics:** GPU supporting **Vulkan 1.2+** or **Direct3D 12** (`Forward Plus` renderer)
- **Engine:** **Godot 4.8** (when running from source)

---

## Credits

Third-party audio attributions and licenses are listed in [`CREDITS.md`](CREDITS.md).
