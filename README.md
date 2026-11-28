# Scene Hotkey (场景热键)

[English](README.md) | [简体中文](README.zh-CN.md)

A Windows tray app that, once its master toggle is on, blocks other programs' global hotkeys in whatever app you are using. You can allow specific software or add per-app exceptions, and optionally auto-switch the Chinese IME so Shift is not stolen inside Photoshop and similar tools.

Windows 10 / 11. The settings UI and default config are in Simplified Chinese.

## What it is for

While you work in Photoshop or a game, two things often interrupt you:

1. Another program's global hotkey fires (a screenshot tool, a launcher, a chat window popping up).
2. A tap of Shift switches the IME to Chinese, and Photoshop shortcuts stop working — yet sometimes you really do need a global hotkey, or a few Chinese characters, in the middle of that work.

The workflow is:

**Detect installed software and global hotkeys → with the master toggle on, block those hotkeys in every app by default → allow or except specific software with rules → press the toggle again to release everything.**

- **Installed software:** Settings scans the uninstall registry, Start Menu shortcuts, and running processes. You can search the list instead of capturing windows one by one.
- **Hotkey detection:** The app tries to find global hotkeys already registered on this PC and lists them for you.
- **Master toggle:** Default is **Ctrl+Alt+F12**. While it is on, other programs' global hotkeys are blocked no matter which app is in the foreground. The system-key allowlist (Alt+Tab, Win+L, screenshots, and so on) and hotkeys recorded in the **software allowlist** still work. Press the toggle again to turn blocking off.
- **Software allowlist:** For example, add WeChat and enter its global hotkey so you can still summon it from Photoshop. Windows does not tell this app which process owns a registered hotkey, so an allowlist entry needs the actual key combination (a built-in catalog often fills it in).
- **Rules:** You do not need a rule for every app. Add one only for exceptions (for example a game that should not block hotkeys or install a keyboard hook) or for IME auto-switch (for example Photoshop to English). A matching rule overrides the default policy.

IME auto-switch is optional and per-app. It is not applied to every program.

## How to run it

### Option 1: Run the script (good for a first try)

1. Install [AutoHotkey v2](https://www.autohotkey.com/) (64-bit).
2. Clone or download this repository and double-click `SceneHotkey.ahk`.
3. A tray icon shows on / off / English / Chinese / temporary-Chinese. Left-click it to open settings.

```bat
git clone https://github.com/misty1999sd/SceneHotkey.git
cd SceneHotkey
```

Then double-click `SceneHotkey.ahk`.

### Option 2: Compile an exe

On Windows with AutoHotkey v2 (including Ahk2Exe), double-click `tools\compile.bat`.

That produces `bin\SceneHotkey.exe`. You can put the exe anywhere; AutoHotkey does not need to stay installed. Settings live in `%AppData%\SceneHotkey\`, independent of the exe path.

Or compile it yourself:

```bat
Ahk2Exe.exe /in SceneHotkey.ahk /out bin\SceneHotkey.exe /icon assets\icon.ico /base AutoHotkey64.exe
```

## First-run checklist

1. **Confirm the master toggle.**  
   The default is `Ctrl+Alt+F12`. If it conflicts with something you already use, re-record it on the Status page. Pick a combination you will not press by accident and that other software rarely takes.

2. **Review Installed software.**  
   Settings scans programs on this PC when it opens. Search for the ones you use, then edit or add a rule, or add them to the software allowlist.

3. **Scan global hotkeys and check the allowlist.**  
   On the Global hotkeys page, run a Standard scan (do not type during the scan). Alt+Tab, Win+L, Explorer, clipboard, and screenshot shortcuts are allowed by default; you can edit that list here.  
   Put another program's own global hotkeys (WeChat, QQ, launchers, and so on) in the **software allowlist**, not only in the system-key allowlist.

4. **If you want IME handling, pick the right brand and strategy.**  
   On the IME page, choose the Chinese IME you actually use. The recommended strategy is "switch to the English keyboard": once Photoshop is in front, Shift is just Shift and no longer toggles Chinese/English.  
   To type Chinese temporarily in Photoshop's type tool, hold **Pause / Break** (this is changeable) and release to return to English. If your laptop has no Pause key, change it to something like `Ctrl+Alt+Space`.

5. **Adobe rules are IME exceptions only; hotkey blocking is already global by default.**  
   Photoshop, Illustrator, After Effects, Premiere, InDesign, Lightroom, Bridge, and Audition already have "auto-switch to English IME" presets. Global hotkey blocking does not depend on those rules: with the master toggle on, it also applies in Notepad, a browser, or any other foreground app.  
   Before playing a game, add a foreground-app exception set to "do not block hotkeys, do not use a keyboard hook," or turn the master toggle off. Otherwise the default policy will also install a hook in the game.

You can also enable Start with Windows.

## How rules work

**With the master toggle on, other apps' global hotkeys are blocked in every program by default. Add exceptions for software you want to allow.**

When no per-app rule matches, the default policy in the config is used:

| Setting | Factory default | Meaning |
| --- | --- | --- |
| `defaultHotkeyPolicy` | `block-known-except-allow` | Block detected/known global hotkeys, except the allowlist |
| `defaultUseHook` | `true` | Allow a keyboard hook (same as the Adobe presets) |

IME switching is not part of the default policy. It only happens when a per-app rule has "auto-switch to English IME" enabled.

App rules match on process name, and optionally window title or class. A match **fully overrides** the default hotkey policy (for example a game can opt out of blocking and hooks; Adobe can keep blocking and also switch the IME). You do not need a rule for every app. You can edit rules from the Installed software list.

### Software allowlist

Stored in the `softwareAllowlist` array in `%AppData%\SceneHotkey\config.json`. Each item has `name`, `exe`, and `hotkeys`. While the master toggle is on, those hotkeys are never blocked (this takes priority over the default block policy and a rule's blocklist).

Adding software without filling in `hotkeys` has no effect. Settings try to prefill from a catalog and from scan results; you can also record keys by hand.

There are three hotkey policies (available for both the default policy and a per-app rule):

| Policy | Meaning |
| --- | --- |
| Block detected/known hotkeys, except the allowlist | Factory default. Blocks registered hotkeys found by a scan, hotkeys you marked for blocking, and the blocklist. Anything on an allowlist is passed through. |
| Block only this rule's blocklist | Blocks only the combinations you list. |
| Do not block hotkeys | Leaves shortcuts alone. Use this for game exceptions. IME switching can still be enabled on its own. |

"Allow keyboard hook" installs a hook only when blocking is needed, and only for the combinations that should be blocked — **it does not swallow the whole keyboard**. When the master toggle is off, the hook is unloaded. You can change the default policy on the Rules page.

## Settings pages

| Page | Contents |
| --- | --- |
| Status | Master toggle, change the toggle hotkey, start with Windows, current foreground app, capture the foreground app |
| Installed software | Auto-scan and search programs on this PC; edit a rule or add the selected app to the software allowlist |
| Rules | Default hotkey policy, plus per-app overrides (including no-hook games and optional IME) |
| Software allowlist | Which programs' global hotkeys stay allowed while the master toggle is on |
| Global hotkeys | Scan registered hotkeys; edit the system-key allowlist |
| IME | Optional per-app Chinese/English switching, temporary-Chinese key, Shift-tap guard |
| About | Detection limits and config paths |

## Global hotkey detection: what it can and cannot do

Windows has **no** official API to list every registered global hotkey, and no API that tells you which process registered a combination. The complete table lives in an undocumented `win32k` structure; reading it would require a driver, and this app will not go that route.

What it actually uses is all documented:

| Source | How | What you learn |
| --- | --- | --- |
| Probe | Call `RegisterHotKey` for a set of common combinations; if it fails with `ERROR_HOTKEY_ALREADY_REGISTERED` (1409), stop immediately | That combination is taken. **Not who registered it** |
| IME | `ImmGetHotKey` for system-registered IME hotkey IDs | Chinese/English toggle, full/half width, and similar, if the IME registered them |
| Window | Send `WM_GETHOTKEY` to top-level windows | Rare window-activation hotkeys (`WM_SETHOTKEY`) |
| Catalog | Built-in Windows and common-app shortcuts | For reference only; **not proof they are registered on this PC** |
| Manual add | Record a combination in settings | You decide whether it is blocked by default |

**What a scan will not see:**

- Shortcuts implemented with a **low-level keyboard hook (`WH_KEYBOARD_LL`)**, such as PowerToys Keyboard Manager, AutoHotkey, and many launchers or chat apps. They never call `RegisterHotKey`, so a scan may say "available" even though the key still fires. Add those combinations to the block list yourself.
- Many Win+ shortcuts handled inside Explorer, which also may not show up in probe results. Add them manually if you need them blocked; the default allowlist already covers the common ones.
- Microsoft Pinyin's **Shift to switch Chinese/English**, which is often IME-internal and may not appear in `ImmGetHotKey`.
- Reserved combinations such as `Ctrl+Alt+Del` and `Win+L`. Do not expect to detect or block them.

A Standard scan covers Ctrl+Alt / Ctrl+Shift / Alt+Shift / Win and their common combinations, plus letters, digits, function keys, and frequent symbols. A Full scan also includes Ctrl+letter, Alt+letter, and similar, takes longer, and you should be even more careful not to type during it. Combinations that register successfully are unregistered immediately — a window may flash for an instant — so run scans when you are idle.

## IME (optional per-app rule)

When rules are on and the foreground app has "auto-switch to English IME" enabled:

- Entering the app: switch to English (default is the US English layout, KLID `00000409`).
- Leaving the app, or turning the master toggle off: restore the Chinese IME that was active before.
- Hold the temporary-Chinese key: switch back to Chinese without leaving Photoshop; release to return to English.

The implementation uses only public TSF / IMM interfaces, not private APIs from Sogou, WeChat, or similar:

- `WM_INPUTLANGCHANGEREQUEST`, `LoadKeyboardLayout` / `GetKeyboardLayout`
- `ImmGetDefaultIMEWnd` + `WM_IME_CONTROL` (`IMC_GET/SETCONVERSIONMODE`, `OPENSTATUS`)
- `ITfInputProcessorProfileMgr::ActivateProfile` when needed

### IME-specific limits

- **Microsoft Pinyin:** Conversion mode usually works. You can turn off Shift to toggle Chinese/English under Settings → Time & language → Language & region → Chinese → Language options → Microsoft Pinyin → keys, which complements this app. The recommended strategy here is still "switch to the English keyboard," so Shift will not toggle IME inside Photoshop even if that system option stays on.
- **Sogou / WeChat / QQ IME:** Layout switching usually works; conversion mode may ignore `WM_IME_CONTROL`. If they have "remember IME state per app" enabled, that can fight auto-switch — turn it off and retry.
- **Rime (小狼毫):** `WM_IME_CONTROL` support is incomplete; layout switching is more reliable.
- **Administrator rights:** If Photoshop is elevated and this app is not, switching may fail. Run this app elevated too.
- **UWP apps, some exclusive-fullscreen games, and consoles:** Focus can be unusual. The app tries IME windows and `GetGUIThreadInfo`, but success is not guaranteed.

### About Shift

With "switch to the English keyboard," Shift no longer toggles Chinese/English, so Photoshop actions that use Shift (for example constraining proportions) stay intact. This is the recommended approach.

If you instead choose "switch the Chinese IME into English mode only," the IME may still treat a lone Shift tap as a toggle. Enable the **Shift-tap guard** in that case: it **does not swallow Shift**; it only restores English after a tap that was Shift alone. Holding Shift as a modifier and pressing another key (for example Shift+drag) does not trigger the restore.

Game rules leave this guard off by default, so a hook is not installed just for it.

## Games and anti-cheat

Blocking someone else's global hotkeys requires a low-level keyboard hook. That is how Windows works: a combination another program has already registered with `RegisterHotKey` cannot be registered again to steal it. Hooks can look risky to anti-cheat software.

So:

- With the master toggle on, **apps without their own rule (including games you have not added yet) use the default policy: block hotkeys and install a hook**.
- The sample game rule is "IME only, do not block hotkeys, do not install a hook," but it is off by default. Add your game as an exception first, or turn the master toggle off before you play.
- For competitive games, the safer options are to turn the toggle off or exit this app entirely.
- Even running AutoHotkey or this app with no hook installed may still be flagged by some anti-cheat. Use your own judgment.
- Do not disable antivirus or integrity checks for this app or for a game.

## How it differs from existing tools

- **Sogou / WeChat "remember IME per app":** Only stores Chinese/English state. It cannot manage other programs' global hotkeys, and Shift can still scramble the state.
- **Turning off Shift toggle in Microsoft Pinyin:** Solves only half of the IME problem, and does nothing about other programs' hotkeys.
- **IME status tools such as InputTip:** Good at showing state and switching Chinese/English per window, often by simulating Shift. This app is built around "block globally by default once the master toggle is on, allow per-app exceptions, and release everything with the same toggle." IME switching is only an optional rule; when English is needed, it prefers the English keyboard layout instead of sending another Shift.

This project is an original implementation. It does not copy code from those tools. IMM / TSF usage follows Microsoft's public documentation and public discussion of `WM_IME_CONTROL` and `RegisterHotKey` probing.

## Config files

| Path | Contents |
| --- | --- |
| `%AppData%\SceneHotkey\config.json` | Rules, master toggle, default block policy, key allowlist, software allowlist, IME options |
| `%AppData%\SceneHotkey\detected.json` | Latest scan results |
| `config\default-config.json` in this repo | Factory defaults, including the default policy and Adobe rules |
| `config\known-hotkeys.json` in this repo | Catalog of system and common-app shortcuts |

The first run copies the factory config into `%AppData%`. Later setting changes stay in the user folder and do not overwrite the samples in the repo.

On upgrade, the app migrates the user config and writes `configVersion` (currently `3`):

- If `defaultHotkeyPolicy` / `defaultUseHook` are missing, it fills in the factory defaults (block detected hotkeys in any foreground app, and allow a keyboard hook).
- If `softwareAllowlist` is missing, it fills in an empty array.

Your rules, key allowlist, and master-toggle hotkey are kept. You can also delete the `%AppData%\SceneHotkey\` folder and start again from factory defaults.

## Project layout

```
SceneHotkey/
  SceneHotkey.ahk          Entry point
  lib/                     Modules (JSON, detection, blocking, IME, UI, …)
  config/                  Default rules and hotkey catalog
  assets/                  Tray and app icons
  tools/compile.bat        Build an exe on Windows
  tools/generate-icons.py  Regenerate icons (optional)
  README.md                English
  README.zh-CN.md          Simplified Chinese
  LICENSE
```

## License

MIT. See [LICENSE](LICENSE).
