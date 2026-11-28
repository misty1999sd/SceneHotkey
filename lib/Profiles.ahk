#Requires AutoHotkey v2.0

class Profiles {
    static Match(exe, title, cls) {
        exe := Profiles.NormExe(exe)
        title := String(title)
        cls := String(cls)
        for rule in Config.Data["rules"] {
            if !(rule is Map) || !rule.Get("enabled", true)
                continue
            if !Profiles.RuleMatches(rule, exe, title, cls)
                continue
            return rule
        }
        return ""
    }

    static RuleMatches(rule, exe, title, cls) {
        rExe := Profiles.NormExe(rule.Get("exe", ""))
        rTitle := Trim(rule.Get("title", ""))
        rClass := Trim(rule.Get("class", ""))
        if rExe = "" && rTitle = "" && rClass = ""
            return false
        if rExe != "" && exe != rExe
            return false
        if rClass != "" && !StrEqualsI(cls, rClass)
            return false
        if rTitle != "" && !InStr(title, rTitle, false)
            return false
        return true
    }

    static NormExe(exe) {
        exe := Trim(String(exe))
        if exe = ""
            return ""
        exe := StrSplit(exe, "\").Pop()
        exe := StrSplit(exe, "/").Pop()
        if !InStr(exe, ".")
            exe .= ".exe"
        return StrLower(exe)
    }

    static FindById(id) {
        for rule in Config.Data["rules"] {
            if rule is Map && rule.Get("id", "") = id
                return rule
        }
        return ""
    }

    static FindByExe(exe) {
        exe := Profiles.NormExe(exe)
        if exe = ""
            return ""
        for rule in Config.Data["rules"] {
            if rule is Map && Profiles.NormExe(rule.Get("exe", "")) = exe
                return rule
        }
        return ""
    }

    static NewId() {
        return "rule-" A_Now "-" Random(1000, 9999)
    }

    ; 无匹配规则时使用的兜底策略。不开启输入法切换。
    static DefaultRule() {
        policy := Defaults.DefaultHotkeyPolicy
        if Config.Data is Map {
            p := Trim(String(Config.Data.Get("defaultHotkeyPolicy", "")))
            if p != ""
                policy := p
        }
        useHook := true
        if Config.Data is Map
            useHook := !!Config.Data.Get("defaultUseHook", true)
        return Map(
            "id", "default-fallback",
            "name", "默认（任意应用）",
            "enabled", true,
            "exe", "",
            "title", "",
            "class", "",
            "category", "default",
            "hotkeyPolicy", policy,
            "allowlist", [],
            "blocklist", [],
            "imeSwitch", false,
            "useHook", useHook
        )
    }

    static NewRule(exe, title := "", cls := "", name := "") {
        if name = ""
            name := exe != "" ? exe : (cls != "" ? cls : title)
        return Map(
            "id", Profiles.NewId(),
            "name", name,
            "enabled", true,
            "exe", exe,
            "title", title,
            "class", cls,
            "category", "custom",
            "hotkeyPolicy", "block-known-except-allow",
            "allowlist", [],
            "blocklist", [],
            "imeSwitch", false,
            "useHook", true
        )
    }

    static ForegroundInfo() {
        hwnd := DllCall("GetForegroundWindow", "Ptr")
        info := Map("hwnd", hwnd, "exe", "", "title", "", "class", "", "pid", 0)
        if !hwnd
            return info
        try info["title"] := WinGetTitle("ahk_id " hwnd)
        try info["class"] := WinGetClass("ahk_id " hwnd)
        try info["exe"] := WinGetProcessName("ahk_id " hwnd)
        try info["pid"] := WinGetPID("ahk_id " hwnd)
        return info
    }

    static IsOurWindow(hwnd) {
        if !hwnd
            return false
        selfPid := DllCall("GetCurrentProcessId", "UInt")
        try {
            if WinGetPID("ahk_id " hwnd) = selfPid
                return true
        }
        try {
            title := WinGetTitle("ahk_id " hwnd)
            if InStr(title, Defaults.AppName)
                return true
        }
        return false
    }
}

StrEqualsI(a, b) {
    return StrLower(String(a)) = StrLower(String(b))
}
