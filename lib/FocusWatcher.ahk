#Requires AutoHotkey v2.0

class FocusWatcher {
    static _gui := 0
    static _hookMsg := 0
    static _lastHwnd := 0
    static _onChange := ""

    static Start(callback) {
        FocusWatcher._onChange := callback
        FocusWatcher._gui := Gui()
        FocusWatcher._gui.Opt("+LastFound")
        DllCall("RegisterShellHookWindow", "Ptr", FocusWatcher._gui.Hwnd)
        FocusWatcher._hookMsg := DllCall("RegisterWindowMessage", "Str", "SHELLHOOK", "UInt")
        OnMessage(FocusWatcher._hookMsg, ObjBindMethod(FocusWatcher, "_OnShell"))
        SetTimer(ObjBindMethod(FocusWatcher, "_Poll"), 400)
        FocusWatcher._Poll()
    }

    static Stop() {
        SetTimer(ObjBindMethod(FocusWatcher, "_Poll"), 0)
        if FocusWatcher._hookMsg
            OnMessage(FocusWatcher._hookMsg, ObjBindMethod(FocusWatcher, "_OnShell"), 0)
    }

    static _OnShell(wParam, lParam, *) {
        ; HSHELL_WINDOWACTIVATED=4, HSHELL_RUDEAPPACTIVATED=0x8004
        if wParam = 4 || wParam = 0x8004
            FocusWatcher._Poll()
    }

    static _Poll(*) {
        info := Profiles.ForegroundInfo()
        hwnd := info["hwnd"]
        if hwnd = FocusWatcher._lastHwnd
            return
        FocusWatcher._lastHwnd := hwnd
        if FocusWatcher._onChange
            FocusWatcher._onChange.Call(info)
    }

    static Force() {
        FocusWatcher._lastHwnd := 0
        FocusWatcher._Poll()
    }
}
