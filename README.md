# WTaskbar

A Windows-style taskbar for macOS that replaces the Dock, in Windows 10, Windows Vista and
Windows XP themes: Start menu, taskbar buttons you can drag around, window grouping, keyboard
layout indicator, clock with a calendar flyout and the “show desktop” strip.

> **Windows-style utilities for macOS** — one set, each works on its own:  
> [WExplorer](https://github.com/opewix/wexplorer) — file manager  
> **WTaskbar** — taskbar and Start menu instead of the Dock  
> [WPhoto](https://github.com/opewix/wphoto) — picture viewer  
> [WTortoise](https://github.com/opewix/wtortoise) — Git in the right-click menu, like TortoiseGit

![Taskbar](reference/taskbar.png)

<img src="reference/start.png" width="420" alt="Start menu"> <img src="reference/calendar.png" width="240" alt="Calendar"> <img src="reference/network.png" width="240" alt="Network flyout">

## Features

- **Taskbar buttons:** pinned and running apps; click to launch, bring to front, or minimize the active
  window, as in Windows. Underline for running apps, highlight for the active one,
  “stacked” look when an app has several windows.
- **Drag to reorder:** hold a button and move it left or right, like in Windows; works for pinned
  apps that aren't running and for window buttons. The order of pinned apps is remembered.
- **Drag over a button:** hold a file (or a link, or text) you are dragging over a button for half a
  second and its window comes to the front, so you can drop into it, like in Windows. Over a grouped
  button the app's windows take turns.
- **Jump list (right-click):** the app's windows, pin / unpin, show in Finder, hide, quit, close the window (or all of the group's windows).
- **Virtual desktops:** only the current desktop's windows get buttons, as in Windows 10 (can be turned off). The buttons switch as soon as you swipe or press Control-Left / Control-Right, without waiting for the macOS animation.
- **Shift-click** or, by default, **middle-click** a button to open another window of that app.
  Middle-click can instead close its window (or all windows on a grouped button). Several running
  copies of one app share a single button; a grouped button with several windows shows a list to pick from.
- **Windows-style font:** Tahoma, which ships with macOS (Segoe UI is used instead if you have installed it yourself). Can be switched back to the macOS system font in Taskbar settings.
- **Start menu** (click or ⌃Esc): alphabetical list of installed apps, type to search, Enter to
  launch, pinned tiles, Documents / Pictures / Settings, lock, sign out, sleep, restart, shut down.
- **Notification area:** network, volume control (click for the slider, scroll over the speaker to change volume, right-click to pick the output device), keyboard layout (ENG / РУС, click to switch), clock and date, calendar flyout.
- **Network:** the icon shows how the Mac is connected — Wi-Fi with signal strength, a wired
  connection, or no connection. Click it for the list of Wi-Fi networks, as in Windows 10: pick one
  and press **Connect** (a saved network joins without asking, a new one asks for the security
  key), **Disconnect** from the current one, switch Wi-Fi on and off with the tile at the bottom,
  or open the macOS network settings. macOS reveals the names of nearby networks only to apps with
  Location access; without it the list shows the current and the saved networks in range, and any
  other network can still be joined by typing its name under **Other network…**.
- **Show desktop** strip can be placed at the left or right edge, or follow the macOS display
  arrangement; **Task View** button opens Mission Control.
- **Stays still when switching desktops**, like the Dock (uses a private macOS API; can be
  turned off in settings).
- **Hides in full screen** — full-screen video and apps, like in Windows.
- **Hides the Dock** the same way uBar does (autohide with a very long delay) and restores it on quit.
- English and Russian, following the system language.

## Themes

Pick a theme in **Taskbar settings → Appearance**. Each theme has its own taskbar, Start menu and
calendar: Windows 10 (dark), Windows Vista (black glass, round Start button, “Start Search”) and
Windows XP (blue Luna, green Start button, two-column Start menu with “All Programs”).

![XP taskbar](reference/taskbar-xp.png)
![Vista taskbar](reference/taskbar-vista.png)

<img src="reference/start-xp.png" width="300" alt="XP Start menu"> <img src="reference/start-vista.png" width="300" alt="Vista Start menu">

## Settings

Right-click the taskbar → **Taskbar settings…**, modeled after the Windows 10 page and split
into four tabs — Appearance, Taskbar, Buttons and notification area, System:

- theme and scale (70–200 % in 10 % steps, remembered per theme — XP and Vista are smaller by design);
- keep maximized windows above the taskbar (needs Accessibility: macOS doesn't know about the
  taskbar, so WTaskbar trims windows whose bottom edge lands under it);
- automatically hide the taskbar, small taskbar buttons;
- taskbar compactness: decrease gaps and label-button padding, as well as the top/bottom padding;
- window label font size (8–20 pt, remembered per theme);
- combine taskbar buttons: *always, hide labels* / *when taskbar is full* / *never* — without
  combining, every window gets its own labeled button; labeled button width;
- what clicking the active app does: minimize the window (default) / hide the app / nothing;
- middle-click: open a new window (default) / close the window (or the group's windows);
- search: hidden / icon / box; Task View button, network icon, volume control, keyboard layout
  indicator, date, seconds, clock, Start button, “show desktop” strip;
- “Show desktop” strip position: left / right / follow the macOS display layout; width: 2–20 pt;
- multiple displays: taskbar on all displays, buttons on all taskbars / main taskbar and the one
  where the window is open / only where the window is open;
- hide the Dock, start at login, ⌃Esc for Start.

![Labeled buttons](reference/taskbar-labels.png)

<img src="reference/options-appearance.png" width="400" alt="Taskbar settings: Appearance"> <img src="reference/options-taskbar.png" width="400" alt="Taskbar settings: Taskbar">

<img src="reference/options-buttons.png" width="400" alt="Taskbar settings: Buttons and notification area"> <img src="reference/options-system.png" width="400" alt="Taskbar settings: System">

## Install

1. Download `wtaskbar-<version>.dmg` from [Releases](https://github.com/opewix/wtaskbar/releases).
2. Open it and drag **WTaskbar** to **Applications**.
3. The app is not notarized by Apple, so macOS blocks the first launch. Open it once, then go to
   **System Settings → Privacy & Security** and click **Open Anyway**. Or run:

   ```sh
   xattr -dr com.apple.quarantine /Applications/WTaskbar.app
   ```

On first launch WTaskbar asks whether to hide the Dock. Right-click the taskbar for its menu and
**Taskbar settings…**; to quit, choose **Quit WTaskbar** there — the Dock comes back.

Requires macOS 13 Ventura or later.

## Permissions

- **Accessibility** (optional) — for per-window buttons, the window list, raising a specific
  window, the stacked look, per-display buttons and keeping maximized windows above the taskbar. Taskbar settings → **Allow…**.
  If WTaskbar is switched on in the list but access still isn't granted, the permission belongs to
  an older build: click **Ask again** in Taskbar settings. Builds from 0.7 on keep the permission
  across updates (they are signed with a requirement on the bundle identifier, not the build hash).
- **Automation → loginwindow** — asked the first time you use restart / shut down / sign out.

## Build from source

Only the Swift toolchain is needed (Xcode Command Line Tools), no Xcode project.

```sh
swift build                                   # debug build
./scripts/bundle.sh                           # build/WTaskbar.app
VERSION=0.9 ./scripts/make-dmg.sh             # build/wtaskbar-0.9.dmg
.build/debug/WTaskbar -snapshot reference     # re-render the screenshots above (add -theme xp|vista)
```

If the app crashes while the Dock is hidden, bring the Dock back with:

```sh
defaults write com.apple.dock autohide -bool false; defaults delete com.apple.dock autohide-delay; killall Dock
```

## License

[MIT](LICENSE). Free to use, modify and distribute; provided as is, without any warranty.

## Disclaimer

WTaskbar is an independent project, not affiliated with or endorsed by Microsoft. Windows is a
trademark of Microsoft Corporation. The app ships no Microsoft code, icons or fonts: all graphics
are drawn by the app itself; app icons come from macOS.
