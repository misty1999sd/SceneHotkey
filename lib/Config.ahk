#Requires AutoHotkey v2.0

class Config {
    static Data := ""
    static Detected := []
    static _firstRun := false

    static IsFirstRun => Config._firstRun

    static Load() {
        DirCreate(Defaults.ConfigDir())
        path := Defaults.ConfigPath()
        factory := Defaults.LoadFactory()
        if !FileExist(path) {
            Config.Data := factory
            Config._firstRun := true
            Config.Save()
        } else {
            try {
                user := Json.Parse(FileRead(path, "UTF-8"))
            } catch as err {
                MsgBox "配置文件损坏，将备份后写入一份默认配置。`n`n" err.Message, Defaults.AppName, "Icon!"
                try FileMove(path, path ".bak", 1)
                Config.Data := factory
                Config._firstRun := true
                Config.Save()
                Config.LoadDetected()
                return Config.Data
            }
            Config.Data := Config.Merge(factory, user)
            Config.Migrate()
        }
        Config.LoadDetected()
        Config.NormalizeHotkeys()
        return Config.Data
    }

    static LoadDetected() {
        path := Defaults.DetectedPath()
        Config.Detected := []
        if !FileExist(path)
            return
        try {
            data := Json.Parse(FileRead(path, "UTF-8"))
            if data is Map && data.Has("items") && data["items"] is Array
                Config.Detected := data["items"]
            else if data is Array
                Config.Detected := data
        }
    }

    static Save() {
        DirCreate(Defaults.ConfigDir())
        text := Json.Stringify(Config.Data, true)
        Config._AtomicWrite(Defaults.ConfigPath(), text)
    }

    static SaveDetected() {
        DirCreate(Defaults.ConfigDir())
        payload := Map("version", 1, "items", Config.Detected, "updatedAt", Config.NowText())
        Config._AtomicWrite(Defaults.DetectedPath(), Json.Stringify(payload, true))
    }

    static _AtomicWrite(path, text) {
        tmp := path ".tmp"
        f := FileOpen(tmp, "w", "UTF-8")
        if !f
            throw Error("无法写入: " path)
        f.Write(text)
        f.Close()
        FileMove(tmp, path, 1)
    }

    static NowText() {
        return FormatTime(, "yyyy-MM-dd HH:mm:ss")
    }

    static Merge(factory, user) {
        if !(user is Map)
            return factory
        out := Config._DeepCopy(factory)
        skipRules := false
        for k, v in user {
            if k = "rules" && v is Array {
                out["rules"] := v
                skipRules := true
            } else if k = "version" {
                out["version"] := factory["version"]
            } else if out.Has(k) && out[k] is Map && v is Map {
                for k2, v2 in v
                    out[k][k2] := v2
            } else {
                out[k] := v
            }
        }
        if !out.Has("rules") || !(out["rules"] is Array)
            out["rules"] := factory["rules"]
        return out
    }

    /**
     * 把旧版用户配置迁到当前结构。
     * 1.0 没有 defaultHotkeyPolicy，升级后若只合并、不回写，
     * AppData 里看起来仍像「只在有规则的软件里拦截」。
     * 缺字段时补上出厂默认（任意前台都拦截），并写回 configVersion。
     */
    static Migrate() {
        d := Config.Data
        if !(d is Map)
            return
        changed := false
        oldVer := 1
        try oldVer := Integer(d.Get("configVersion", d.Get("version", 1)))
        catch
            oldVer := 1

        policy := ""
        if d.Has("defaultHotkeyPolicy")
            policy := Trim(String(d["defaultHotkeyPolicy"]))
        if policy = "" || policy = "null" {
            d["defaultHotkeyPolicy"] := Defaults.DefaultHotkeyPolicy
            changed := true
        }

        if !d.Has("defaultUseHook") || Type(d["defaultUseHook"]) = "String" && d["defaultUseHook"] = "" {
            d["defaultUseHook"] := true
            changed := true
        }

        if !d.Has("softwareAllowlist") || !(d["softwareAllowlist"] is Array) {
            d["softwareAllowlist"] := []
            changed := true
        }

        if !d.Has("configVersion") || oldVer < Defaults.ConfigSchemaVersion {
            d["configVersion"] := Defaults.ConfigSchemaVersion
            d["version"] := Defaults.ConfigSchemaVersion
            changed := true
        }

        if changed
            Config.Save()
    }

    static _DeepCopy(val) {
        if val is Array {
            a := []
            for item in val
                a.Push(Config._DeepCopy(item))
            return a
        }
        if val is Map {
            m := Map()
            m.CaseSense := 1
            for k, v in val
                m[k] := Config._DeepCopy(v)
            return m
        }
        return val
    }

    static NormalizeHotkeys() {
        d := Config.Data
        for key in ["masterToggleHotkey"] {
            try d[key] := HotkeyFormat.Normalize(d[key])
        }
        try d["imeOverride"]["hotkey"] := HotkeyFormat.Normalize(d["imeOverride"]["hotkey"])
        d["defaultAllowlist"] := Config._NormList(d.Get("defaultAllowlist", []))
        d["defaultBlocklist"] := Config._NormList(d.Get("defaultBlocklist", []))
        if !(d["userHotkeys"] is Array)
            d["userHotkeys"] := []
        for item in d["userHotkeys"] {
            if item is Map && item.Has("combo") {
                try item["combo"] := HotkeyFormat.Normalize(item["combo"])
            }
        }
        if d.Has("softwareAllowlist") && d["softwareAllowlist"] is Array {
            for item in d["softwareAllowlist"] {
                if !(item is Map)
                    continue
                item["exe"] := Profiles.NormExe(item.Get("exe", ""))
                item["hotkeys"] := Config._NormList(item.Get("hotkeys", []))
                if !item.Has("id") || item["id"] = ""
                    item["id"] := "sw-" A_Now "-" Random(1000, 9999)
            }
        }
        if !(d["rules"] is Array)
            return
        for rule in d["rules"] {
            if !(rule is Map)
                continue
            rule["allowlist"] := Config._NormList(rule.Get("allowlist", []))
            rule["blocklist"] := Config._NormList(rule.Get("blocklist", []))
        }
    }

    static _NormList(list) {
        out := []
        seen := Map()
        seen.CaseSense := false
        if !(list is Array)
            return out
        for item in list {
            try {
                n := HotkeyFormat.Normalize(item)
                if seen.Has(n)
                    continue
                seen[n] := true
                out.Push(n)
            }
        }
        return out
    }

    static Get(path, fallback := "") {
        cur := Config.Data
        for key in StrSplit(path, ".") {
            if !(cur is Map) || !cur.Has(key)
                return fallback
            cur := cur[key]
        }
        return cur
    }

    static Set(key, value) {
        Config.Data[key] := value
    }
}
