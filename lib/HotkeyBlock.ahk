#Requires AutoHotkey v2.0
/**
 * 在规则开启且前台应用匹配时，用键盘钩拦截指定全局热键。
 * 只注册需要拦截的组合，不会吞掉整张键盘。
 *
 * RegisterHotKey 是独占的：别人已经注册的组合，本程序无法再 RegisterHotKey「抢过来」。
 * 因此拦截必须走 WH_KEYBOARD_LL（AHK 的 $ / UseHook 热键），在系统分发 WM_HOTKEY 之前把按键吃掉。
 *
 * 游戏规则默认不安装钩子（useHook=false）。总开关关闭时也会卸掉全部拦截热键。
 */
class HotkeyBlock {
    static Installed := []
    static HookActive := false
    static LastBlocked := ""
    static LastBlockedAt := 0

    static Clear() {
        for hk in HotkeyBlock.Installed {
            try Hotkey(hk, "Off")
        }
        HotkeyBlock.Installed := []
        HotkeyBlock.HookActive := false
    }

    static Apply(rule) {
        HotkeyBlock.Clear()
        if !(rule is Map)
            return
        if !Config.Data.Get("rulesEnabled", true)
            return
        if !rule.Get("useHook", true)
            return
        policy := rule.Get("hotkeyPolicy", "do-nothing")
        if policy = "do-nothing"
            return
        combos := HotkeyBlock.CombosToBlock(rule)
        for combo in combos {
            hookName := "$" combo
            try {
                Hotkey(hookName, ObjBindMethod(HotkeyBlock, "Swallow"), "On")
                HotkeyBlock.Installed.Push(hookName)
            } catch as err {
                ; 某些保留组合无法注册，忽略
                OutputDebug "无法拦截 " combo ": " err.Message
            }
        }
        HotkeyBlock.HookActive := HotkeyBlock.Installed.Length > 0
    }

    static Swallow(*) {
        HotkeyBlock.LastBlocked := A_ThisHotkey
        HotkeyBlock.LastBlockedAt := A_TickCount
        ; 故意不转发，使其它程序的全局热键不会触发。
    }

    static CombosToBlock(rule) {
        policy := rule.Get("hotkeyPolicy", "do-nothing")
        allow := HotkeyBlock._MergeLists(
            Config.Data.Get("defaultAllowlist", []),
            rule.Get("allowlist", [])
        )
        ; 软件白名单里登记的全局热键，总开关打开时也始终放行。
        HotkeyBlock._PutList(allow, SoftwareAllow.AllHotkeys())
        ; 总开关和临时中文键永远放行
        try allow[HotkeyFormat.Normalize(Config.Data["masterToggleHotkey"])] := true
        try allow[HotkeyFormat.Normalize(Config.Data["imeOverride"]["hotkey"])] := true

        block := Map()
        block.CaseSense := false

        if policy = "block-list-only" {
            HotkeyBlock._PutList(block, Config.Data.Get("defaultBlocklist", []))
            HotkeyBlock._PutList(block, rule.Get("blocklist", []))
        } else if policy = "block-known-except-allow" {
            for item in Config.Detected {
                if !(item is Map)
                    continue
                if HotkeyBlock._ShouldBlockKnown(item)
                    HotkeyBlock._PutOne(block, item["combo"])
            }
            for item in Config.Data.Get("userHotkeys", []) {
                if item is Map && item.Get("blockByDefault", true)
                    HotkeyBlock._PutOne(block, item.Get("combo", ""))
            }
            HotkeyBlock._PutList(block, Config.Data.Get("defaultBlocklist", []))
            HotkeyBlock._PutList(block, rule.Get("blocklist", []))
        }

        out := []
        for combo, _ in block {
            if combo = "" || allow.Has(combo)
                continue
            try {
                parsed := HotkeyFormat.Parse(combo)
                if HotkeyFormat.IsSecureAttention(parsed["mods"], parsed["vk"])
                    continue
                out.Push(parsed["ahk"])
            }
        }
        return out
    }

    static _ShouldBlockKnown(item) {
        src := item.Get("source", "")
        status := item.Get("status", "")
        if src = "probe" || status = "registered"
            return true
        if src = "user"
            return item.Get("blockByDefault", true)
        ; 目录/系统/输入法默认不拦，除非用户把它加入默认黑名单或标了 blockByDefault
        return item.Get("blockByDefault", false)
    }

    static _MergeLists(a, b) {
        m := Map()
        m.CaseSense := false
        HotkeyBlock._PutList(m, a)
        HotkeyBlock._PutList(m, b)
        return m
    }

    static _PutList(m, list) {
        if !(list is Array)
            return
        for item in list
            HotkeyBlock._PutOne(m, item)
    }

    static _PutOne(m, item) {
        if item is Map
            item := item.Get("combo", "")
        try {
            n := HotkeyFormat.Normalize(item)
            if n != ""
                m[n] := true
        }
    }

    static IsHookFree() {
        return !HotkeyBlock.HookActive
    }
}
