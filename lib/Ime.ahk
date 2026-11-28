#Requires AutoHotkey v2.0
/**
 * 通过公开的 TSF / IMM 接口读取和切换输入法。
 * 不调用任何输入法厂商的私有接口。
 *
 * 主要手段：
 * 1. WM_INPUTLANGCHANGEREQUEST + LoadKeyboardLayout / GetKeyboardLayout
 * 2. ImmGetDefaultIMEWnd + WM_IME_CONTROL（IMC_GET/SETCONVERSIONMODE、OPENSTATUS）
 * 3. 必要时再用 ITfInputProcessorProfileMgr::ActivateProfile（会话级）
 */
class Ime {
    static WM_INPUTLANGCHANGEREQUEST := 0x0050
    static WM_IME_CONTROL := 0x0283
    static IMC_GETCONVERSIONMODE := 0x0001
    static IMC_SETCONVERSIONMODE := 0x0002
    static IMC_GETOPENSTATUS := 0x0005
    static IMC_SETOPENSTATUS := 0x0006
    static IME_CMODE_ALPHANUMERIC := 0
    static IME_CMODE_NATIVE := 1
    static SMTO_ABORTIFHUNG := 0x0002
    static KLF_ACTIVATE := 0x00000001
    static KLF_SUBSTITUTE_OK := 0x00000002
    static LANG_CHINESE_PRIMARY := 0x04
    static LANG_ENGLISH_PRIMARY := 0x09

    static LastChinese := ""
    static LastElevatedTipAt := 0
    static _tsfMgr := 0

    static Snapshot(hwnd := 0) {
        hwnd := hwnd ? hwnd : Ime.TargetHwnd()
        hkl := Ime.GetLayout(hwnd)
        conv := Ime.GetConversionMode(hwnd)
        open := Ime.GetOpenStatus(hwnd)
        snap := Map(
            "hkl", hkl,
            "langId", Ime.LangId(hkl),
            "convMode", conv,
            "openStatus", open,
            "chineseInput", Ime.IsChineseInput(hkl, conv)
        )
        if snap["chineseInput"]
            Ime.LastChinese := snap
        return snap
    }

    static IsChineseInput(hkl := -1, conv := -1) {
        if hkl = -1 {
            snap := Ime.Snapshot()
            return snap["chineseInput"]
        }
        if Ime.IsChineseLayout(hkl) {
            ; 微软拼音等：用 NATIVE 位判断中/英模式。OPENSTATUS 常常一直是 1。
            if conv = -1
                return true
            return (Integer(conv) & Ime.IME_CMODE_NATIVE) != 0
        }
        return false
    }

    static IsEnglishLayout(hkl) {
        return Ime.PrimaryLang(hkl) = Ime.LANG_ENGLISH_PRIMARY
    }

    static IsChineseLayout(hkl) {
        return Ime.PrimaryLang(hkl) = Ime.LANG_CHINESE_PRIMARY
    }

    static LangId(hkl) {
        return Integer(hkl) & 0xFFFF
    }

    static PrimaryLang(hkl) {
        return Ime.LangId(hkl) & 0x3FF
    }

    static TargetHwnd() {
        fg := DllCall("GetForegroundWindow", "Ptr")
        if !fg
            return 0
        focus := Ime.FocusHwnd(fg)
        hwnd := focus ? focus : fg
        cls := ""
        try cls := WinGetClass("ahk_id " fg)
        if cls = "ConsoleWindowClass" || cls = "CASCADIA_HOSTING_WINDOW_CLASS" {
            imeWnd := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
            if imeWnd
                return imeWnd
        }
        if (cls = "ApplicationFrameWindow" || cls = "vguiPopupWindow" || cls = "#32770") && focus
            return focus
        return hwnd
    }

    static FocusHwnd(fg) {
        if !fg
            return 0
        tid := DllCall("GetWindowThreadProcessId", "Ptr", fg, "UInt*", 0, "UInt")
        size := 8 + 6 * A_PtrSize + 16
        info := Buffer(size, 0)
        NumPut("UInt", size, info, 0)
        if !DllCall("GetGUIThreadInfo", "UInt", tid, "Ptr", info)
            return 0
        return NumGet(info, 8 + A_PtrSize, "Ptr")  ; hwndFocus
    }

    static GetLayout(hwnd := 0) {
        hwnd := hwnd ? hwnd : Ime.TargetHwnd()
        if !hwnd
            return 0
        tid := DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", 0, "UInt")
        return DllCall("GetKeyboardLayout", "UInt", tid, "Ptr")
    }

    static LoadLayout(klid, activate := false) {
        flags := Ime.KLF_SUBSTITUTE_OK
        if activate
            flags |= Ime.KLF_ACTIVATE
        return DllCall("LoadKeyboardLayoutW", "WStr", klid, "UInt", flags, "Ptr")
    }

    static EnsureEnglishLayout(klid := "00000409") {
        hkl := Ime.FindLoadedByLang(0x0409)
        if hkl
            return hkl
        return Ime.LoadLayout(klid, false)
    }

    static FindLoadedByLang(langId) {
        langId := Integer(langId) & 0xFFFF
        count := DllCall("GetKeyboardLayoutList", "Int", 0, "Ptr", 0, "UInt")
        if !count
            return 0
        buf := Buffer(count * A_PtrSize, 0)
        n := DllCall("GetKeyboardLayoutList", "Int", count, "Ptr", buf, "UInt")
        loop n {
            hkl := NumGet(buf, (A_Index - 1) * A_PtrSize, "Ptr")
            if (Integer(hkl) & 0xFFFF) = langId
                return hkl
        }
        return 0
    }

    static ListLoadedLayouts() {
        list := []
        count := DllCall("GetKeyboardLayoutList", "Int", 0, "Ptr", 0, "UInt")
        if !count
            return list
        buf := Buffer(count * A_PtrSize, 0)
        n := DllCall("GetKeyboardLayoutList", "Int", count, "Ptr", buf, "UInt")
        loop n {
            hkl := NumGet(buf, (A_Index - 1) * A_PtrSize, "Ptr")
            lang := Ime.LangId(hkl)
            label := Format("{:04X}", lang)
            if Ime.IsEnglishLayout(hkl)
                label .= " 英语键盘"
            else if lang = 0x0804
                label .= " 简体中文"
            else if lang = 0x0404 || lang = 0x0C04 || lang = 0x1404
                label .= " 繁体中文"
            list.Push(Map("hkl", hkl, "langId", lang, "label", label "  (" Format("0x{:016X}", Integer(hkl)) ")"))
        }
        return list
    }

    static RequestLayout(hwnd, hkl) {
        if !hwnd || !hkl
            return false
        return DllCall("PostMessageW", "Ptr", hwnd, "UInt", Ime.WM_INPUTLANGCHANGEREQUEST, "Ptr", 0, "Ptr", hkl, "Int")
    }

    static ImeWnd(hwnd) {
        if !hwnd
            return 0
        DetectHiddenWindows true
        wnd := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
        DetectHiddenWindows false
        return wnd
    }

    static _ImeTimeout(hwnd, wParam, lParam, &result) {
        result := 0
        wnd := Ime.ImeWnd(hwnd)
        if !wnd
            return false
        ok := DllCall("SendMessageTimeoutW",
            "Ptr", wnd, "UInt", Ime.WM_IME_CONTROL,
            "Ptr", wParam, "Ptr", lParam,
            "UInt", Ime.SMTO_ABORTIFHUNG, "UInt", 80,
            "Ptr*", &result, "Int")
        return ok != 0
    }

    static GetConversionMode(hwnd := 0) {
        hwnd := hwnd ? hwnd : Ime.TargetHwnd()
        result := 0
        if !Ime._ImeTimeout(hwnd, Ime.IMC_GETCONVERSIONMODE, 0, &result)
            return 0
        return Integer(result)
    }

    static SetConversionMode(hwnd, mode) {
        result := 0
        return Ime._ImeTimeout(hwnd, Ime.IMC_SETCONVERSIONMODE, Integer(mode), &result)
    }

    static GetOpenStatus(hwnd := 0) {
        hwnd := hwnd ? hwnd : Ime.TargetHwnd()
        result := 0
        if !Ime._ImeTimeout(hwnd, Ime.IMC_GETOPENSTATUS, 0, &result)
            return 0
        return Integer(result)
    }

    static SetOpenStatus(hwnd, open) {
        result := 0
        return Ime._ImeTimeout(hwnd, Ime.IMC_SETOPENSTATUS, Integer(open), &result)
    }

    static SwitchToEnglish(strategy := "layout") {
        hwnd := Ime.TargetHwnd()
        if !hwnd
            return false
        Ime.WarnIfElevated(hwnd)
        if strategy = "mode" {
            return Ime.SetEnglishMode(hwnd)
        }
        hkl := Ime.EnsureEnglishLayout(Config.Get("ime.englishLayoutKlid", "00000409"))
        if !hkl
            return Ime.SetEnglishMode(hwnd)
        ok := Ime.RequestLayout(hwnd, hkl)
        Ime.ActivateProfileLayout(hkl)
        ; 再清一次转换模式，避免个别应用仍停在中文模式
        Ime.SetEnglishMode(hwnd)
        return ok
    }

    static SetEnglishMode(hwnd) {
        ; 清 NATIVE 位，保留其它位可能导致部分输入法忽略设置，这里直接设为 ALPHANUMERIC
        return Ime.SetConversionMode(hwnd, Ime.IME_CMODE_ALPHANUMERIC)
    }

    static SwitchToChinese(snap := "") {
        hwnd := Ime.TargetHwnd()
        if !hwnd
            return false
        if snap is Map
            return Ime.Restore(snap)
        if Ime.LastChinese is Map
            return Ime.Restore(Ime.LastChinese)
        ; 退而求其次：加载简体中文并打开 native 模式
        hkl := Ime.FindLoadedByLang(0x0804)
        if !hkl
            hkl := Ime.FindLoadedByLang(0x0404)
        if !hkl
            hkl := Ime.LoadLayout("00000804", false)
        if hkl {
            Ime.RequestLayout(hwnd, hkl)
            Ime.ActivateProfileLayout(hkl)
        }
        Sleep 40
        return Ime.SetConversionMode(hwnd, Ime.IME_CMODE_NATIVE)
    }

    static Restore(snap) {
        if !(snap is Map)
            return false
        hwnd := Ime.TargetHwnd()
        if !hwnd
            return false
        hkl := snap.Get("hkl", 0)
        if hkl {
            Ime.RequestLayout(hwnd, hkl)
            Ime.ActivateProfileLayout(hkl)
        }
        Sleep 40
        if snap.Has("convMode")
            Ime.SetConversionMode(hwnd, snap["convMode"])
        if snap.Has("openStatus")
            Ime.SetOpenStatus(hwnd, snap["openStatus"])
        return true
    }

    /**
     * ITfInputProcessorProfileMgr::ActivateProfile，用于个别不响应 WM_INPUTLANGCHANGEREQUEST 的窗口。
     * 失败则静默忽略。
     */
    static ActivateProfileLayout(hkl) {
        if !hkl
            return false
        try {
            ; CLSID_TF_InputProcessorProfiles, IID_ITfInputProcessorProfileMgr
            mgr := ComObject("{33C53A50-F456-4884-B049-85FD643ECFED}", "{71C6E74C-0F28-11D8-A82A-00065B84435C}")
            guidNull := Buffer(16, 0)
            ; ActivateProfile = vtable index 3
            ; TF_PROFILETYPE_KEYBOARDLAYOUT = 2, TF_IPPMF_FORSESSION = 0x20000000
            hr := ComCall(3, mgr, "UInt", 2, "UShort", Ime.LangId(hkl), "Ptr", guidNull, "Ptr", guidNull, "Ptr", hkl, "UInt", 0x20000000, "Int")
            return hr = 0
        } catch {
            return false
        }
    }

    static StatusText() {
        snap := Ime.Snapshot()
        if Ime.IsEnglishLayout(snap["hkl"])
            return "英文键盘"
        if snap["chineseInput"]
            return "中文输入"
        if Ime.IsChineseLayout(snap["hkl"])
            return "中文输入法 · 英文模式"
        return "其它布局 " Format("{:04X}", snap["langId"])
    }

    static WarnIfElevated(hwnd) {
        if A_IsAdmin
            return
        if A_TickCount - Ime.LastElevatedTipAt < 60000
            return
        if !Ime.WindowLooksInaccessible(hwnd)
            return
        Ime.LastElevatedTipAt := A_TickCount
        TrayTip "目标窗口权限可能更高", "如果输入法切不过去，请以管理员身份运行「场景热键」。", 1
    }

    static WindowLooksInaccessible(hwnd) {
        pid := 0
        DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", &pid, "UInt")
        if !pid
            return false
        PROCESS_QUERY_LIMITED_INFORMATION := 0x1000
        hProc := DllCall("OpenProcess", "UInt", PROCESS_QUERY_LIMITED_INFORMATION, "Int", 0, "UInt", pid, "Ptr")
        if !hProc
            return true
        hTok := 0
        elevated := false
        if DllCall("Advapi32\OpenProcessToken", "Ptr", hProc, "UInt", 0x0008, "Ptr*", &hTok, "Int") {
            buf := Buffer(4, 0)
            needed := 0
            ; TokenElevation = 20
            if DllCall("Advapi32\GetTokenInformation", "Ptr", hTok, "Int", 20, "Ptr", buf, "UInt", 4, "UInt*", &needed, "Int") {
                if NumGet(buf, 0, "UInt") && !A_IsAdmin
                    elevated := true
            }
            DllCall("CloseHandle", "Ptr", hTok)
        }
        DllCall("CloseHandle", "Ptr", hProc)
        return elevated
    }
}
