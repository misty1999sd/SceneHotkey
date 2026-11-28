#Requires AutoHotkey v2.0

class App {
    static PausedByUser := false
    static CurrentInfo := Map("hwnd", 0, "exe", "", "title", "", "class", "")
    static CurrentRule := ""
    static OutsideIme := ""
    static InImeProfile := false
    static OverrideActive := false
    static ShiftGuardOn := false
    static MasterInstalled := ""
    static OverrideInstalled := []
    static _ready := false

    static Start() {
        AppPaths.Init()
        HotkeyFormat.Init()
        Config.Load()
        Startup.SyncFromConfig()
        A_IconTip := Defaults.AppName
        TrayUi.Build()
        App.InstallMasterToggle()
        App.InstallOverrideHotkey()
        App.InstallShiftGuard()
        FocusWatcher.Start(ObjBindMethod(App, "OnFocus"))
        App._ready := true
        App.OnFocus(Profiles.ForegroundInfo())
        if Config.IsFirstRun {
            TrayTip "规则已开启",
                "总开关打开后，默认在任意软件里屏蔽其它应用的全局快捷键（放行名单除外）。要放行的软件请自己加例外规则。`n按 " HotkeyFormat.Display(Config.Data["masterToggleHotkey"]) " 可暂时关闭。",
                1
            SettingsGui.Show()
        } else {
            TrayTip Defaults.AppName,
                (Config.Data.Get("rulesEnabled", true) ? "规则已开启" : "规则已关闭")
                " · 总开关 " HotkeyFormat.Display(Config.Data["masterToggleHotkey"]),
                1
        }
        SetTimer(() => TrayTip(), -6000)
    }

    static OnFocus(info) {
        if !App._ready
            return
        App.CurrentInfo := info
        if Profiles.IsOurWindow(info["hwnd"]) {
            ; 设置窗口不套用其它应用的规则，避免编辑设置时焦点判断错乱。
            App.CurrentRule := ""
            App.ApplyState()
            TrayUi.Refresh()
            if IsSet(SettingsGui) && SettingsGui.Visible
                SettingsGui.RefreshStatus()
            return
        }
        rule := Profiles.Match(info["exe"], info["title"], info["class"])
        prev := App.CurrentRule
        App.CurrentRule := rule
        App.ApplyState(prev)
        TrayUi.Refresh()
        if IsSet(SettingsGui) && SettingsGui.Visible
            SettingsGui.RefreshStatus()
    }

    static EffectiveRule() {
        if App.CurrentRule is Map
            return App.CurrentRule
        return Profiles.DefaultRule()
    }

    static ApplyState(prevRule := "") {
        enabled := App.RulesAreOn()
        ; 热键：无匹配规则时走默认策略（任意前台都拦截）。
        ; 输入法：仍只看具体应用规则，不会套到所有软件。
        rule := enabled ? App.EffectiveRule() : ""

        if enabled && rule is Map
            HotkeyBlock.Apply(rule)
        else
            HotkeyBlock.Clear()

        wantIme := enabled && App.CurrentRule is Map && App.CurrentRule.Get("imeSwitch", false)
        if wantIme {
            if !App.InImeProfile {
                App.OutsideIme := Ime.Snapshot()
                App.InImeProfile := true
            }
            if App.OverrideActive
                Ime.SwitchToChinese(App.OutsideIme)
            else
                Ime.SwitchToEnglish(Config.Get("ime.strategy", "layout"))
        } else if App.InImeProfile {
            Ime.Restore(App.OutsideIme)
            App.InImeProfile := false
            App.OverrideActive := false
        }

        App.UpdateShiftGuard()
        App.InstallOverrideHotkey()
    }

    static RulesAreOn() {
        return Config.Data.Get("rulesEnabled", true) && !App.PausedByUser
    }

    static ToggleRules(*) {
        Config.Data["rulesEnabled"] := !Config.Data.Get("rulesEnabled", true)
        Config.Save()
        App.ApplyState(App.CurrentRule)
        TrayUi.Refresh()
        on := App.RulesAreOn()
        TrayTip on ? "规则已开启" : "规则已关闭",
            on ? "已在任意软件中拦截其它程序的全局热键（放行名单除外）。要放行的软件请加例外规则。再按一次总开关可关闭。"
              : "所有拦截已解除，全局热键可以正常使用。再按一次总开关可重新开启。",
            1
        SetTimer(() => TrayTip(), -3500)
        if IsSet(SettingsGui) && SettingsGui.Visible
            SettingsGui.RefreshStatus()
    }

    static SetRulesEnabled(on) {
        Config.Data["rulesEnabled"] := !!on
        Config.Save()
        App.ApplyState(App.CurrentRule)
        TrayUi.Refresh()
        if IsSet(SettingsGui) && SettingsGui.Visible
            SettingsGui.RefreshStatus()
    }

    static InstallMasterToggle() {
        if App.MasterInstalled != "" {
            try Hotkey(App.MasterInstalled, "Off")
            App.MasterInstalled := ""
        }
        combo := ""
        try combo := HotkeyFormat.Normalize(Config.Data["masterToggleHotkey"])
        if combo = ""
            combo := Defaults.MasterToggleDefault
        cb := ObjBindMethod(App, "ToggleRules")
        try {
            Hotkey(combo, cb, "On")
            App.MasterInstalled := combo
        } catch {
            try {
                Hotkey("$" combo, cb, "On")
                App.MasterInstalled := "$" combo
            } catch as err {
                MsgBox "无法注册总开关热键 " HotkeyFormat.Display(combo) "`n`n" err.Message, Defaults.AppName, "Icon!"
            }
        }
    }

    static OverrideHotIf(*) {
        return App.RulesAreOn() && App.CurrentRule is Map && App.CurrentRule.Get("imeSwitch", false)
    }

    static InstallOverrideHotkey() {
        for hk in App.OverrideInstalled {
            try Hotkey(hk, "Off")
        }
        App.OverrideInstalled := []
        combo := ""
        try combo := HotkeyFormat.Normalize(Config.Data["imeOverride"]["hotkey"])
        if combo = ""
            return
        mode := Config.Get("imeOverride.mode", "hold")
        HotIf ObjBindMethod(App, "OverrideHotIf")
        try {
            if mode = "hold" {
                Hotkey(combo, ObjBindMethod(App, "BeginOverride"), "On")
                Hotkey(combo " up", ObjBindMethod(App, "EndOverride"), "On")
                App.OverrideInstalled.Push(combo, combo " up")
            } else {
                Hotkey(combo, ObjBindMethod(App, "ToggleOverride"), "On")
                App.OverrideInstalled.Push(combo)
            }
        } catch as err {
            OutputDebug "注册临时中文热键失败: " err.Message
        }
        HotIf()
    }

    static BeginOverride(*) {
        if !App.OverrideHotIf()
            return
        App.OverrideActive := true
        Ime.SwitchToChinese(App.OutsideIme)
        TrayUi.Refresh()
    }

    static EndOverride(*) {
        App.OverrideActive := false
        if App.OverrideHotIf()
            Ime.SwitchToEnglish(Config.Get("ime.strategy", "layout"))
        TrayUi.Refresh()
    }

    static ToggleOverride(*) {
        if !App.OverrideHotIf()
            return
        if App.OverrideActive
            App.EndOverride()
        else
            App.BeginOverride()
    }

    static ShiftGuardIf(*) {
        if !Config.Get("ime.shiftTapGuard", true)
            return false
        if !App.RulesAreOn() || App.OverrideActive
            return false
        if !(App.CurrentRule is Map) || !App.CurrentRule.Get("imeSwitch", false)
            return false
        if App.CurrentRule.Get("category", "") = "game"
            return false
        if !App.CurrentRule.Get("useHook", true) && App.CurrentRule.Get("category", "") = "game"
            return false
        return true
    }

    static InstallShiftGuard() {
        HotIf ObjBindMethod(App, "ShiftGuardIf")
        try Hotkey("~LShift", ObjBindMethod(App, "OnShiftTap"), "On")
        try Hotkey("~RShift", ObjBindMethod(App, "OnShiftTap"), "On")
        HotIf()
        App.ShiftGuardOn := true
    }

    static UpdateShiftGuard() {
        ; HotIf 已按前台状态决定是否生效。游戏规则下 ShiftGuardIf 为假。
        ; 若当前是游戏且不使用钩子，把这两个热键关掉，避免 AHK 钩子留在游戏里。
        gameSafe := App.RulesAreOn() && App.CurrentRule is Map
            && App.CurrentRule.Get("category", "") = "game"
            && !App.CurrentRule.Get("useHook", false)
        if gameSafe && App.ShiftGuardOn {
            try Hotkey("~LShift", "Off")
            try Hotkey("~RShift", "Off")
            App.ShiftGuardOn := false
        } else if !gameSafe && !App.ShiftGuardOn {
            App.InstallShiftGuard()
        }
    }

    static OnShiftTap(*) {
        key := InStr(A_ThisHotkey, "RShift") ? "RShift" : "LShift"
        KeyWait key
        if A_PriorKey != key
            return
        ; 轻点 Shift 可能把输入法切到中文；不吞掉 Shift 本身，只在之后把英文状态拉回来。
        SetTimer(ObjBindMethod(App, "ReapplyEnglish"), -40)
    }

    static ReapplyEnglish(*) {
        if !App.ShiftGuardIf()
            return
        Ime.SwitchToEnglish(Config.Get("ime.strategy", "layout"))
        TrayUi.Refresh()
    }

    static ReloadFromSettings() {
        App.InstallMasterToggle()
        App.InstallOverrideHotkey()
        App.ApplyState(App.CurrentRule)
        TrayUi.Refresh()
        Startup.SyncFromConfig()
    }

    static AddForegroundRule() {
        hint := "请在 5 秒内切到目标窗口，不要点本程序。"
        TrayTip "正在捕获前台应用", hint, 1
        ToolTip hint
        Loop 5 {
            Sleep 1000
            ToolTip "还剩 " (5 - A_Index) " 秒，请切到目标窗口…"
        }
        ToolTip()
        TrayTip()
        info := Profiles.ForegroundInfo()
        if Profiles.IsOurWindow(info["hwnd"]) || info["exe"] = "" {
            MsgBox "没有捕获到其它应用。请再试一次，并在倒计时结束前点到目标窗口。", Defaults.AppName, "Icon!"
            return ""
        }
        rule := Profiles.NewRule(info["exe"], "", "", info["exe"])
        ; Adobe 经验值：同类软件默认也开输入法切换
        if InStr(info["exe"], "Photoshop") || InStr(info["exe"], "Adobe") || InStr(info["exe"], "Illustrator") || InStr(info["exe"], "AfterFX")
            rule["imeSwitch"] := true
        Config.Data["rules"].Push(rule)
        Config.Save()
        FocusWatcher.Force()
        return rule
    }

    static StatusLine() {
        on := App.RulesAreOn()
        info := App.CurrentInfo
        exe := info.Get("exe", "")
        rule := App.CurrentRule
        parts := []
        parts.Push(on ? "规则：开" : "规则：关")
        parts.Push("前台：" (exe != "" ? exe : "无"))
        if rule is Map
            parts.Push("配置：" rule.Get("name", rule.Get("exe", "")))
        else if on
            parts.Push("配置：默认（任意应用）")
        else
            parts.Push("配置：无匹配")
        if App.OverrideActive
            parts.Push("输入法：临时中文")
        else
            parts.Push("输入法：" Ime.StatusText())
        if HotkeyBlock.HookActive
            parts.Push("拦截：" HotkeyBlock.Installed.Length " 组")
        return JoinCsv(parts, "  ·  ")
    }

    static TrayKind() {
        if !App.RulesAreOn()
            return "off"
        if App.OverrideActive
            return "ovr"
        if App.CurrentRule is Map && App.CurrentRule.Get("imeSwitch", false) {
            snap := Ime.Snapshot()
            if snap["chineseInput"]
                return "zh"
            return "en"
        }
        return "on"
    }

    static ExitApp(*) {
        try HotkeyBlock.Clear()
        if App.InImeProfile
            try Ime.Restore(App.OutsideIme)
        ExitApp()
    }
}
