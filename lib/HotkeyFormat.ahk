#Requires AutoHotkey v2.0
/**
 * 热键字符串在「AHK 语法」「显示名」「修饰键+VK」之间转换。
 */
class HotkeyFormat {
    static Ready := false
    static VkToName := Map()
    static NameToVk := Map()

    static Init() {
        if HotkeyFormat.Ready
            return
        HotkeyFormat.VkToName.CaseSense := false
        HotkeyFormat.NameToVk.CaseSense := false
        add := (vk, name) => (
            HotkeyFormat.VkToName[vk] := name,
            HotkeyFormat.NameToVk[StrLower(name)] := vk
        )
        loop 26
            add(0x40 + A_Index, Chr(0x40 + A_Index))
        loop 10
            add(0x30 + A_Index - 1, String(A_Index - 1))
        loop 24
            add(0x6F + A_Index, "F" A_Index)
        add(0x08, "Backspace")
        add(0x09, "Tab")
        add(0x0D, "Enter")
        add(0x1B, "Esc")
        add(0x20, "Space")
        add(0x21, "PgUp")
        add(0x22, "PgDn")
        add(0x23, "End")
        add(0x24, "Home")
        add(0x25, "Left")
        add(0x26, "Up")
        add(0x27, "Right")
        add(0x28, "Down")
        add(0x2C, "PrintScreen")
        add(0x2D, "Insert")
        add(0x2E, "Delete")
        add(0x13, "Pause")
        add(0x91, "ScrollLock")
        add(0x90, "NumLock")
        add(0x5D, "AppsKey")
        add(0x2A, "PrintScreen")  ; 有些环境用 VK_SNAPSHOT only
        loop 10
            add(0x60 + A_Index - 1, "Numpad" (A_Index - 1))
        add(0x6A, "NumpadMult")
        add(0x6B, "NumpadAdd")
        add(0x6D, "NumpadSub")
        add(0x6E, "NumpadDot")
        add(0x6F, "NumpadDiv")
        add(0xBA, ";")
        add(0xBB, "=")
        add(0xBC, ",")
        add(0xBD, "-")
        add(0xBE, ".")
        add(0xBF, "/")
        add(0xC0, "`")
        add(0xDB, "[")
        add(0xDC, "\")
        add(0xDD, "]")
        add(0xDE, "'")
        ; 别名
        HotkeyFormat.NameToVk["escape"] := 0x1B
        HotkeyFormat.NameToVk["esc"] := 0x1B
        HotkeyFormat.NameToVk["return"] := 0x0D
        HotkeyFormat.NameToVk["bs"] := 0x08
        HotkeyFormat.NameToVk["del"] := 0x2E
        HotkeyFormat.NameToVk["ins"] := 0x2D
        HotkeyFormat.NameToVk["pgup"] := 0x21
        HotkeyFormat.NameToVk["pgdn"] := 0x22
        HotkeyFormat.NameToVk["printscreen"] := 0x2C
        HotkeyFormat.NameToVk["prtsc"] := 0x2C
        HotkeyFormat.NameToVk["break"] := 0x13
        HotkeyFormat.NameToVk["capslock"] := 0x14
        HotkeyFormat.VkToName[0x14] := "CapsLock"
        HotkeyFormat.NameToVk["spacebar"] := 0x20
        HotkeyFormat.Ready := true
    }

    ; MOD_ALT=1, MOD_CONTROL=2, MOD_SHIFT=4, MOD_WIN=8
    static FromModsVk(mods, vk) {
        HotkeyFormat.Init()
        mods := Integer(mods) & 0xF
        name := HotkeyFormat.VkToName.Get(Integer(vk), "")
        if name = ""
            name := Format("Vk{:02X}", Integer(vk))
        parts := []
        if mods & 2
            parts.Push("Ctrl")
        if mods & 1
            parts.Push("Alt")
        if mods & 4
            parts.Push("Shift")
        if mods & 8
            parts.Push("Win")
        parts.Push(name)
        return JoinCsv(parts, "+")
    }

    static ToAhkFromModsVk(mods, vk) {
        HotkeyFormat.Init()
        mods := Integer(mods) & 0xF
        name := HotkeyFormat.VkToName.Get(Integer(vk), "")
        if name = ""
            name := Format("vk{:02X}", Integer(vk))
        prefix := ""
        if mods & 2
            prefix .= "^"
        if mods & 1
            prefix .= "!"
        if mods & 4
            prefix .= "+"
        if mods & 8
            prefix .= "#"
        if StrLen(name) = 1 && name ~= "^[A-Za-z]$"
            name := StrLower(name)
        return prefix name
    }

    static ParseAhk(ahk) {
        HotkeyFormat.Init()
        raw := Trim(String(ahk))
        if raw = ""
            throw Error("热键为空")
        raw := StrReplace(raw, " ", "")
        ; 去掉可选的 $ ~ * 前缀
        while raw != "" && InStr("$~*", SubStr(raw, 1, 1))
            raw := SubStr(raw, 2)
        mods := 0
        loop {
            if raw = ""
                break
            ch := SubStr(raw, 1, 1)
            if ch = "^"
                mods |= 2
            else if ch = "!"
                mods |= 1
            else if ch = "+"
                mods |= 4
            else if ch = "#"
                mods |= 8
            else
                break
            raw := SubStr(raw, 2)
        }
        key := raw
        ; 允许 Ctrl+Alt+F12 这种显示名混进来
        if InStr(key, "+") && !HotkeyFormat.NameToVk.Has(StrLower(key)) {
            return HotkeyFormat.ParseDisplay(ahk)
        }
        vk := HotkeyFormat.LookupVk(key)
        return Map(
            "mods", mods,
            "vk", vk,
            "ahk", HotkeyFormat.ToAhkFromModsVk(mods, vk),
            "display", HotkeyFormat.FromModsVk(mods, vk)
        )
    }

    static ParseDisplay(text) {
        HotkeyFormat.Init()
        s := StrReplace(Trim(text), " ", "")
        s := StrReplace(s, "＋", "+")
        parts := StrSplit(s, "+")
        mods := 0
        key := ""
        for p in parts {
            n := StrLower(p)
            if n = "ctrl" || n = "control" || n = "lctrl" || n = "rctrl" || n = "ctl"
                mods |= 2
            else if n = "alt" || n = "lalt" || n = "ralt"
                mods |= 1
            else if n = "shift" || n = "lshift" || n = "rshift"
                mods |= 4
            else if n = "win" || n = "lwin" || n = "rwin" || n = "windows"
                mods |= 8
            else
                key := p
        }
        if key = ""
            throw Error("热键缺少主键: " text)
        vk := HotkeyFormat.LookupVk(key)
        return Map(
            "mods", mods,
            "vk", vk,
            "ahk", HotkeyFormat.ToAhkFromModsVk(mods, vk),
            "display", HotkeyFormat.FromModsVk(mods, vk)
        )
    }

    static Parse(text) {
        t := Trim(String(text))
        if t = ""
            throw Error("热键为空")
        if InStr(t, "+") && RegExMatch(t, "i)(Ctrl|Alt|Shift|Win)\+")
            return HotkeyFormat.ParseDisplay(t)
        return HotkeyFormat.ParseAhk(t)
    }

    static Normalize(text) {
        return HotkeyFormat.Parse(text)["ahk"]
    }

    static Display(text) {
        return HotkeyFormat.Parse(text)["display"]
    }

    static LookupVk(name) {
        HotkeyFormat.Init()
        n := Trim(name)
        if n = ""
            throw Error("热键主键为空")
        if RegExMatch(n, "i)^vk([0-9A-F]{2,4})$", &m)
            return Integer("0x" m[1])
        if StrLen(n) = 1 {
            o := Ord(StrUpper(n))
            if (o >= 0x30 && o <= 0x39) || (o >= 0x41 && o <= 0x5A)
                return o
        }
        if HotkeyFormat.NameToVk.Has(StrLower(n))
            return HotkeyFormat.NameToVk[StrLower(n)]
        ; 让 AHK 自己认一次
        try {
            vk := GetKeyVK(n)
            if vk
                return Integer(vk)
        }
        throw Error("无法识别的按键: " name)
    }

    static IsSecureAttention(mods, vk) {
        mods := Integer(mods) & 0xF
        vk := Integer(vk)
        ; Ctrl+Alt+Del（通常无法拦截）
        if (mods & 3) = 3 && vk = 0x2E
            return true
        ; Win+L 锁屏
        if (mods & 8) && vk = 0x4C && (mods & ~8) = 0
            return true
        return false
    }

    static ReservedNote(mods, vk) {
        if HotkeyFormat.IsSecureAttention(mods, vk)
            return "系统保留（通常无法拦截，例如锁屏或安全桌面）"
        return ""
    }
}
