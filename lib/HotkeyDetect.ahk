#Requires AutoHotkey v2.0
/**
 * 全局热键探测。
 *
 * Windows 没有公开的 EnumHotKey。本模块只使用文档化接口：
 * - RegisterHotKey / UnregisterHotKey：若返回 ERROR_HOTKEY_ALREADY_REGISTERED (1409)，说明该组合已被注册
 * - ImmGetHotKey：读取系统登记的 IME 热键
 * - WM_GETHOTKEY：读取窗口通过 WM_SETHOTKEY 设置的激活热键（很少见）
 * - 本地目录：Windows 系统快捷键与常见软件组合，仅供对照
 *
 * 无法得知 RegisterHotKey 的持有进程；无法探测用低级键盘钩实现的快捷键。
 */
class HotkeyDetect {
    static ERROR_HOTKEY_ALREADY_REGISTERED := 1409
    static WM_GETHOTKEY := 0x0033
    static Cancelled := false
    static Scanning := false
    static ProgressCb := ""

    static Scan(mode := "standard", progressCb := "") {
        HotkeyDetect.Cancelled := false
        HotkeyDetect.Scanning := true
        HotkeyDetect.ProgressCb := progressCb
        items := []
        seen := Map()
        seen.CaseSense := false

        add := (item) => HotkeyDetect._Add(items, seen, item)

        ; 本程序自己占用的热键，避免误报
        own := Map()
        own.CaseSense := false
        try own[HotkeyFormat.Normalize(Config.Data["masterToggleHotkey"])] := true
        try own[HotkeyFormat.Normalize(Config.Data["imeOverride"]["hotkey"])] := true

        for item in HotkeyDetect.ScanIme()
            add(item)
        for item in HotkeyDetect.ScanWindowHotkeys()
            add(item)
        for item in HotkeyDetect.Probe(mode, own)
            add(item)
        for item in HotkeyDetect.FromCatalog()
            add(item)
        for item in Config.Data.Get("userHotkeys", []) {
            if item is Map
                add(HotkeyDetect._CopyUser(item))
        }

        HotkeyDetect.Scanning := false
        return items
    }

    static _Add(items, seen, item) {
        if !(item is Map) || !item.Has("combo")
            return
        try item["combo"] := HotkeyFormat.Normalize(item["combo"])
        catch
            return
        try item["display"] := HotkeyFormat.Display(item["combo"])
        key := item["combo"]
        if seen.Has(key) {
            ; 探测结果优先于目录；输入法优先于探测注释
            existing := seen[key]
            existing["sources"] := existing.Get("sources", existing["source"])
            src := item["source"]
            if !InStr(existing.Get("sources", ""), src)
                existing["sources"] := existing.Get("sources", existing["source"]) "," src
            if existing["source"] = "catalog-system" || existing["source"] = "catalog-software" {
                if item["source"] = "probe" || item["source"] = "ime" || item["source"] = "window" {
                    existing["source"] := item["source"]
                    existing["status"] := item.Get("status", existing.Get("status", ""))
                    if item.Get("hint", "") != ""
                        existing["hint"] := item["hint"]
                }
            } else if item.Get("hint", "") != "" && existing.Get("hint", "") = "" {
                existing["hint"] := item["hint"]
            }
            return
        }
        seen[key] := item
        if !item.Has("sources")
            item["sources"] := item["source"]
        items.Push(item)
    }

    static _CopyUser(item) {
        m := Map()
        for k, v in item
            m[k] := v
        m["source"] := "user"
        if !m.Has("status")
            m["status"] := "user"
        if !m.Has("hint")
            m["hint"] := "你手动添加的热键"
        if !m.Has("blockByDefault")
            m["blockByDefault"] := true
        return m
    }

    static Probe(mode, own) {
        items := []
        combos := HotkeyDetect.ProbeSpace(mode)
        total := combos.Length
        hwnd := A_ScriptHwnd
        id := 0x7100
        for i, spec in combos {
            if HotkeyDetect.Cancelled
                break
            if Mod(i, 25) = 0 {
                if HotkeyDetect.ProgressCb
                    HotkeyDetect.ProgressCb.Call(i, total, HotkeyFormat.FromModsVk(spec[1], spec[2]))
                Sleep 0
            }
            mods := spec[1]
            vk := spec[2]
            ahk := HotkeyFormat.ToAhkFromModsVk(mods, vk)
            if own.Has(ahk)
                continue
            if HotkeyFormat.IsSecureAttention(mods, vk)
                continue
            DllCall("UnregisterHotKey", "Ptr", hwnd, "Int", id)
            ok := DllCall("RegisterHotKey", "Ptr", hwnd, "Int", id, "UInt", mods, "UInt", vk, "Int")
            if ok {
                DllCall("UnregisterHotKey", "Ptr", hwnd, "Int", id)
                continue
            }
            err := A_LastError
            if err = HotkeyDetect.ERROR_HOTKEY_ALREADY_REGISTERED {
                items.Push(Map(
                    "combo", ahk,
                    "display", HotkeyFormat.FromModsVk(mods, vk),
                    "source", "probe",
                    "status", "registered",
                    "hint", "已被某个程序通过 RegisterHotKey 注册。系统不提供持有者信息，无法知道是哪个进程。",
                    "blockByDefault", true
                ))
            }
        }
        if HotkeyDetect.ProgressCb
            HotkeyDetect.ProgressCb.Call(total, total, "完成")
        return items
    }

    static ProbeSpace(mode) {
        keys := HotkeyDetect.VkList(mode)
        modifiers := [
            0x3,  ; Ctrl+Alt
            0x6,  ; Ctrl+Shift
            0x5,  ; Alt+Shift
            0x7,  ; Ctrl+Alt+Shift
            0x8,  ; Win
            0xA,  ; Win+Ctrl
            0xC,  ; Win+Shift
            0x9,  ; Win+Alt
            0xE,  ; Win+Ctrl+Shift
            0xB   ; Win+Ctrl+Alt
        ]
        if mode = "full" {
            modifiers.Push(0x2)  ; Ctrl
            modifiers.Push(0x1)  ; Alt
            modifiers.Push(0xF)  ; Ctrl+Alt+Shift+Win
            ; Shift+功能键（不含字母，避免扫描时短暂抢走 Shift+字母）
        }
        out := []
        for mods in modifiers {
            for vk in keys
                out.Push([mods, vk])
        }
        if mode = "full" {
            loop 24
                out.Push([0x4, 0x6F + A_Index])  ; Shift+F1..F24
        }
        return out
    }

    static VkList(mode) {
        list := []
        loop 26
            list.Push(0x40 + A_Index)
        loop 10
            list.Push(0x30 + A_Index - 1)
        loop 24
            list.Push(0x6F + A_Index)
        extras := [
            0x08, 0x09, 0x0D, 0x1B, 0x20, 0x21, 0x22, 0x23, 0x24,
            0x25, 0x26, 0x27, 0x28, 0x2C, 0x2D, 0x2E, 0x13,
            0xBA, 0xBB, 0xBC, 0xBD, 0xBE, 0xBF, 0xC0, 0xDB, 0xDC, 0xDD, 0xDE
        ]
        if mode = "full" {
            loop 10
                extras.Push(0x60 + A_Index - 1)
            extras.Push(0x6A, 0x6B, 0x6D, 0x6E, 0x6F, 0x14)
        }
        for vk in extras
            list.Push(vk)
        return list
    }

    static ScanIme() {
        items := []
        ids := [
            [0x10, "简体中文 IME：中/英或 IME 开关"],
            [0x11, "简体中文 IME：全角/半角"],
            [0x12, "简体中文 IME：中英文标点"],
            [0x70, "繁体中文 IME：中/英或 IME 开关"],
            [0x71, "繁体中文 IME：全角/半角"],
            [0x72, "繁体中文 IME：中英文标点"],
            [0x30, "日文 IME：开/关"],
            [0x50, "韩文 IME：全角/半角"],
            [0x51, "韩文 IME：汉字转换"],
            [0x52, "韩文 IME：切到英文"],
            [0x200, "IME：重发结果字符串"],
            [0x201, "IME：上一次组合"],
            [0x202, "IME：界面样式"],
            [0x203, "IME：重新转换"]
        ]
        ; IME_HOTKEY_DSWITCH_FIRST..LAST
        loop 32
            ids.Push([0x100 + A_Index - 1, "IME 直接切换 #" (A_Index - 1)])

        for pair in ids {
            id := pair[1]
            hint := pair[2]
            mods := 0
            vk := 0
            hkl := 0
            ok := DllCall("imm32\ImmGetHotKey", "UInt", id, "UInt*", &mods, "UInt*", &vk, "Ptr*", &hkl, "Int")
            if !ok || !vk
                continue
            baseMods := Integer(mods) & 0xF
            note := hint
            if mods & 0x0800
                note .= "（抬起时触发）"
            items.Push(Map(
                "combo", HotkeyFormat.ToAhkFromModsVk(baseMods, vk),
                "display", HotkeyFormat.FromModsVk(baseMods, vk),
                "source", "ime",
                "status", "ime",
                "hint", note,
                "blockByDefault", false
            ))
        }
        return items
    }

    static ScanWindowHotkeys() {
        items := []
        for hwnd in WinGetList() {
            result := 0
            ok := DllCall("SendMessageTimeoutW",
                "Ptr", hwnd, "UInt", HotkeyDetect.WM_GETHOTKEY,
                "Ptr", 0, "Ptr", 0,
                "UInt", 0x0002, "UInt", 40,
                "Ptr*", &result, "Int")
            if !ok || !result
                continue
            vk := Integer(result) & 0xFF
            hf := (Integer(result) >> 8) & 0xFF
            if !vk
                continue
            ; HOTKEYF_SHIFT=1 CONTROL=2 ALT=4  →  MOD_* 移位
            mods := 0
            if hf & 2
                mods |= 2
            if hf & 4
                mods |= 1
            if hf & 1
                mods |= 4
            title := ""
            exe := ""
            try title := WinGetTitle("ahk_id " hwnd)
            try exe := WinGetProcessName("ahk_id " hwnd)
            items.Push(Map(
                "combo", HotkeyFormat.ToAhkFromModsVk(mods, vk),
                "display", HotkeyFormat.FromModsVk(mods, vk),
                "source", "window",
                "status", "window",
                "hint", "窗口激活热键（WM_SETHOTKEY）。来自 " (exe != "" ? exe : "未知进程") (title != "" ? " / " title : ""),
                "blockByDefault", false
            ))
        }
        return items
    }

    static FromCatalog() {
        items := []
        for raw in Defaults.LoadCatalog() {
            if !(raw is Map)
                continue
            item := Map()
            for k, v in raw
                item[k] := v
            if !item.Has("status")
                item["status"] := "catalog"
            items.Push(item)
        }
        return items
    }
}
