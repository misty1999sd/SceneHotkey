#Requires AutoHotkey v2.0
/**
 * 枚举本机已安装 / 开始菜单 / 正在运行的软件，供设置页挑选。
 * 只使用公开的注册表、开始菜单快捷方式和进程查询。
 * 在非 Windows 或权限不足时返回空列表，不抛给调用方。
 */
class SoftwareInventory {
    static Items := []
    static LastError := ""
    static LastScanAt := ""
    static HideNoise := true

    static Scan(includeRunning := true, hideNoise := true) {
        SoftwareInventory.HideNoise := hideNoise
        SoftwareInventory.LastError := ""
        SoftwareInventory.Items := []
        byExe := Map()
        byExe.CaseSense := false
        noExe := []

        try SoftwareInventory._ScanUninstall(byExe, noExe)
        catch as err
            SoftwareInventory._Note("注册表卸载信息：" err.Message)

        try SoftwareInventory._ScanStartMenu(byExe, noExe)
        catch as err
            SoftwareInventory._Note("开始菜单：" err.Message)

        if includeRunning {
            try SoftwareInventory._ScanRunning(byExe)
            catch as err
                SoftwareInventory._Note("正在运行的进程：" err.Message)
        }

        items := []
        for , item in byExe
            items.Push(item)
        for item in noExe
            items.Push(item)
        SoftwareInventory._SortByName(items)
        SoftwareInventory.Items := items
        SoftwareInventory.LastScanAt := Config.NowText()
        if items.Length = 0 && SoftwareInventory.LastError = ""
            SoftwareInventory.LastError := "没有枚举到已安装软件。当前可能不是 Windows，或没有读取注册表 / 开始菜单的权限。仍可手动添加或捕获前台窗口。"
        return items
    }

    static Filter(query, includeRunning := true, hideNoise := true) {
        query := Trim(String(query))
        out := []
        for item in SoftwareInventory.Items {
            if hideNoise && item.Get("noise", false)
                continue
            if !includeRunning && item.Get("sources", "") = "正在运行"
                continue
            if query != "" && !SoftwareInventory._MatchQuery(item, query)
                continue
            out.Push(item)
        }
        return out
    }

    static _MatchQuery(item, query) {
        hay := item.Get("name", "") " " item.Get("exe", "") " " item.Get("publisher", "") " " item.Get("path", "")
        return InStr(hay, query, false)
    }

    static _Note(msg) {
        if SoftwareInventory.LastError != ""
            SoftwareInventory.LastError .= "`n"
        SoftwareInventory.LastError .= msg
    }

    static _ScanUninstall(byExe, noExe) {
        roots := [
            "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
            "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
            "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
            "HKCU\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
        ]
        for root in roots {
            try SoftwareInventory._ScanUninstallRoot(root, byExe, noExe)
        }
    }

    static _ScanUninstallRoot(root, byExe, noExe) {
        Loop Reg root, "K" {
            sub := A_LoopRegKey "\" A_LoopRegName
            name := SoftwareInventory._RegStr(sub, "DisplayName")
            if name = ""
                continue
            system := SoftwareInventory._RegInt(sub, "SystemComponent")
            release := SoftwareInventory._RegStr(sub, "ReleaseType")
            parent := SoftwareInventory._RegStr(sub, "ParentKeyName")
            pub := SoftwareInventory._RegStr(sub, "Publisher")
            icon := SoftwareInventory._RegStr(sub, "DisplayIcon")
            loc := SoftwareInventory._RegStr(sub, "InstallLocation")
            uninst := SoftwareInventory._RegStr(sub, "UninstallString")
            exe := SoftwareInventory.ExeFromIcon(icon)
            if exe = ""
                exe := SoftwareInventory.ExeFromPath(loc, name)
            noise := (system = 1) || (parent != "") || SoftwareInventory.LooksLikeNoise(name, release, pub, exe)
            rec := SoftwareInventory._Ensure(byExe, noExe, exe, name, loc)
            SoftwareInventory._AddSource(rec, "卸载信息")
            if rec.Get("publisher", "") = "" && pub != ""
                rec["publisher"] := pub
            if rec.Get("path", "") = "" && loc != ""
                rec["path"] := loc
            if noise
                rec["noise"] := true
        }
    }

    static _ScanStartMenu(byExe, noExe) {
        dirs := []
        try dirs.Push(A_Programs)
        try dirs.Push(A_ProgramsCommon)
        ; 开始菜单根目录里也可能有快捷方式
        try dirs.Push(A_StartMenu)
        try dirs.Push(A_StartMenuCommon)
        seenDir := Map()
        seenDir.CaseSense := false
        for dir in dirs {
            if dir = "" || !DirExist(dir) || seenDir.Has(dir)
                continue
            seenDir[dir] := true
            Loop Files dir "\*.lnk", "R" {
                target := ""
                desc := ""
                try FileGetShortcut(A_LoopFileFullPath, &target, , , &desc)
                catch
                    continue
                exe := SoftwareInventory.ExeFromPath(target)
                if exe = ""
                    continue
                if SoftwareInventory.LooksLikeUninstaller(exe)
                    continue
                name := desc != "" ? desc : SoftwareInventory._LnName(A_LoopFileName)
                rec := SoftwareInventory._Ensure(byExe, noExe, exe, name, target)
                SoftwareInventory._AddSource(rec, "开始菜单")
                if rec.Get("path", "") = "" && target != ""
                    rec["path"] := target
                if SoftwareInventory.LooksLikeNoise(name, "", "", exe)
                    rec["noise"] := true
            }
        }
    }

    static _ScanRunning(byExe) {
        usedWmi := false
        try {
            wmi := ComObjGet("winmgmts:\\.\root\cimv2")
            for proc in wmi.ExecQuery("SELECT Name, ExecutablePath FROM Win32_Process") {
                try {
                    exeName := String(proc.Name)
                    path := ""
                    try path := String(proc.ExecutablePath)
                    exe := SoftwareInventory.ExeFromPath(path != "" ? path : exeName)
                    if exe = "" || SoftwareInventory.LooksLikeSystemProcess(exe)
                        continue
                    rec := SoftwareInventory._Ensure(byExe, [], exe, exe, path)
                    SoftwareInventory._AddSource(rec, "正在运行")
                    if rec.Get("path", "") = "" && path != ""
                        rec["path"] := path
                }
            }
            usedWmi := true
        }
        ; 有窗口的进程作为补充（WMI 失败时的退路）
        try {
            for hwnd in WinGetList() {
                exe := ""
                title := ""
                try exe := WinGetProcessName("ahk_id " hwnd)
                try title := WinGetTitle("ahk_id " hwnd)
                exe := SoftwareInventory.ExeFromPath(exe)
                if exe = "" || SoftwareInventory.LooksLikeSystemProcess(exe)
                    continue
                name := title != "" ? title : exe
                rec := SoftwareInventory._Ensure(byExe, [], exe, SoftwareInventory._CleanTitle(name, exe), "")
                SoftwareInventory._AddSource(rec, "正在运行")
            }
        }
        if !usedWmi && SoftwareInventory.LastError = ""
        {
            ; WMI 失败不算致命，窗口进程列表仍可能有结果
        }
    }

    static _Ensure(byExe, noExe, exe, name, path) {
        exe := Profiles.NormExe(exe)
        if exe != "" && byExe.Has(exe) {
            rec := byExe[exe]
            if rec["name"] = rec["exe"] && name != "" && name != exe
                rec["name"] := name
            return rec
        }
        rec := Map(
            "name", name != "" ? name : exe,
            "exe", exe,
            "path", path,
            "publisher", "",
            "sources", "",
            "noise", false
        )
        if exe != ""
            byExe[exe] := rec
        else
            noExe.Push(rec)
        return rec
    }

    static _AddSource(rec, src) {
        cur := rec.Get("sources", "")
        if cur = ""
            rec["sources"] := src
        else if !InStr(cur, src)
            rec["sources"] := cur "、" src
    }

    static _RegStr(sub, value) {
        try
            return Trim(String(RegRead(sub, value)))
        return ""
    }

    static _RegInt(sub, value) {
        try
            return Integer(RegRead(sub, value))
        return 0
    }

    static ExeFromIcon(icon) {
        icon := Trim(String(icon), ' "')
        if icon = ""
            return ""
        ; C:\Path\app.exe,0
        if RegExMatch(icon, "i)(.{0,512}?\.exe)", &m) {
            path := Trim(m[1], ' "')
            if SoftwareInventory.LooksLikeUninstaller(path)
                return ""
            return Profiles.NormExe(path)
        }
        return ""
    }

    static ExeFromPath(path, fallbackName := "") {
        path := Trim(String(path), ' "')
        if path = ""
            return ""
        if RegExMatch(path, "i)([^\\/]+?\.exe)(?:\s|$|,|`")", &m)
            return Profiles.NormExe(m[1])
        if InStr(path, ".exe")
            return Profiles.NormExe(path)
        return ""
    }

    static LooksLikeUninstaller(exe) {
        n := StrLower(Profiles.NormExe(exe))
        return n ~= "i)^(unins|uninstall|uninst|setup|installer)" || InStr(n, "uninstall")
    }

    static LooksLikeNoise(name, release, publisher, exe) {
        hay := name " " release " " exe
        if release != "" && release ~= "i)(Update|Hotfix|Security Update)"
            return true
        if hay ~= "i)(Hotfix|Security Update|Update for |KB\d{6,}|累加更新|安全更新)"
            return true
        if hay ~= "i)(Visual C\+\+ 20\d{2}|Microsoft Visual C\+\+|VC\+\+ Redistributable|\.NET Runtime|\.NET Framework|DirectX|Packaging Language)"
            return true
        return false
    }

    static LooksLikeSystemProcess(exe) {
        n := StrLower(Profiles.NormExe(exe))
        static sys := "system,registry,smss.exe,csrss.exe,wininit.exe,services.exe,lsass.exe,svchost.exe,dwm.exe,explorer.exe,conhost.exe,dllhost.exe,runtimebroker.exe,searchhost.exe,shellexperiencehost.exe,textinputhost.exe,startmenuexperiencehost.exe,applicationframehost.exe,sihost.exe,taskhostw.exe,fontdrvhost.exe,idle,secure system"
        return InStr("," sys ",", "," n ",")
    }

    static _LnName(fileName) {
        n := String(fileName)
        if SubStr(n, -4) = ".lnk"
            n := SubStr(n, 1, StrLen(n) - 4)
        return n
    }

    static _CleanTitle(title, exe) {
        title := Trim(title)
        if title = "" || title = exe
            return exe
        ; 去掉浏览器标题里过长的页面名，只作兜底显示
        if StrLen(title) > 48
            return exe
        return title
    }

    static _SortByName(items) {
        if items.Length < 2
            return
        ; 简单插入排序，名单通常几百项
        i := 2
        while i <= items.Length {
            cur := items[i]
            j := i - 1
            while j >= 1 && StrCompare(items[j]["name"], cur["name"], 1) > 0 {
                items[j + 1] := items[j]
                j -= 1
            }
            items[j + 1] := cur
            i += 1
        }
    }

    static SuggestHotkeys(name, exe) {
        exe := Profiles.NormExe(exe)
        name := Trim(String(name))
        out := []
        seen := Map()
        seen.CaseSense := false
        for item in Defaults.LoadCatalog() {
            if !(item is Map)
                continue
            if SoftwareInventory._CatalogHits(item, name, exe)
                SoftwareInventory._AddUnique(out, seen, item.Get("combo", ""))
        }
        for item in Config.Detected {
            if !(item is Map)
                continue
            hint := item.Get("hint", "") " " item.Get("display", "")
            if (exe != "" && InStr(hint, exe, false)) || (name != "" && InStr(hint, name, false))
                SoftwareInventory._AddUnique(out, seen, item.Get("combo", ""))
        }
        return out
    }

    static _AddUnique(out, seen, combo) {
        combo := Trim(String(combo))
        if combo = ""
            return
        try {
            n := HotkeyFormat.Normalize(combo)
            if n = "" || seen.Has(n)
                return
            seen[n] := true
            out.Push(n)
        }
    }

    static _CatalogHits(item, name, exe) {
        if exe != "" {
            if item.Has("exe") {
                exes := item["exe"]
                if exes is Array {
                    for e in exes
                        if Profiles.NormExe(e) = exe
                            return true
                } else if Profiles.NormExe(exes) = exe
                    return true
            }
        }
        keys := item.Get("keywords", "")
        hay := item.Get("hint", "") " " item.Get("display", "") " " keys
        if exe != "" && InStr(hay, exe, false)
            return true
        if name != "" && StrLen(name) >= 2 && InStr(hay, name, false)
            return true
        return false
    }
}

class SoftwareAllow {
    static List() {
        if !(Config.Data is Map)
            return []
        list := Config.Data.Get("softwareAllowlist", "")
        if !(list is Array) {
            Config.Data["softwareAllowlist"] := []
            return Config.Data["softwareAllowlist"]
        }
        return list
    }

    static AllHotkeys() {
        out := []
        for item in SoftwareAllow.List() {
            if !(item is Map)
                continue
            hks := item.Get("hotkeys", [])
            if hks is Array {
                for hk in hks
                    out.Push(hk)
            }
        }
        return out
    }

    static FindByExe(exe) {
        exe := Profiles.NormExe(exe)
        if exe = ""
            return ""
        for item in SoftwareAllow.List() {
            if item is Map && Profiles.NormExe(item.Get("exe", "")) = exe
                return item
        }
        return ""
    }

    static HasExe(exe) {
        return SoftwareAllow.FindByExe(exe) is Map
    }

    static Upsert(name, exe, hotkeys := "") {
        exe := Profiles.NormExe(exe)
        if !(hotkeys is Array)
            hotkeys := []
        hotkeys := Config._NormList(hotkeys)
        rec := SoftwareAllow.FindByExe(exe)
        if rec is Map {
            if name != ""
                rec["name"] := name
            rec["hotkeys"] := hotkeys
            rec["exe"] := exe
            return rec
        }
        rec := Map(
            "id", "sw-" A_Now "-" Random(1000, 9999),
            "name", name != "" ? name : exe,
            "exe", exe,
            "hotkeys", hotkeys
        )
        SoftwareAllow.List().Push(rec)
        return rec
    }

    static Remove(target) {
        list := SoftwareAllow.List()
        out := []
        for item in list {
            if item != target
                out.Push(item)
        }
        Config.Data["softwareAllowlist"] := out
    }

    static Label(item) {
        if !(item is Map)
            return ""
        hks := item.Get("hotkeys", [])
        text := ""
        if hks is Array {
            for hk in hks {
                try text .= (text = "" ? "" : "、") HotkeyFormat.Display(hk)
            }
        }
        return text
    }
}
