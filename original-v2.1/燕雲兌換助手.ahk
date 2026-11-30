#Requires AutoHotkey v2.0
#SingleInstance Force
InstallKeybdHook()
SendMode "Event"
SetKeyDelay 60, 60
CoordMode "Mouse", "Client"

; A single shared object owns calibration and execution state.
app := {points: Map(), hwnd: 0, width: 0, height: 0, busy: false, stop: false}
A_IconTip := "燕雲兌換助手 v2.1｜" ProcessExist()
ui := Gui(, "燕雲兌換助手 v2.1｜程式 " ProcessExist())
ui.SetFont("s10", "Microsoft JhengHei")
ui.AddText("w620", "兌換碼清單（每行一組，從最上面開始；取出後會立即刪除）")
listBox := ui.AddEdit("w620 r10")
oneButton := ui.AddButton("w200 h36", "單組兌換碼兌換")
oneButton.OnEvent("Click", (*) => Redeem(false))
allButton := ui.AddButton("x+10 w200 h36", "批量兌換碼兌換")
allButton.OnEvent("Click", (*) => Redeem(true))
ui.AddButton("x+10 w200 h36", "停止工作").OnEvent("Click", (*) => StopWork())
positionText := ui.AddText("xm w620 r5")
statusText := ui.AddText("w620 r3", "請貼上清單，再切到遊戲校準三個位置。")
ui.AddText("w620 r5", "Ctrl+Alt+1：兌換箭頭　Ctrl+Alt+2：輸入兌換碼空格`nCtrl+Alt+3：確認按鈕　Ctrl+Alt+0：停止工作`nCtrl+Alt+6：顯示助手；請用上排數字鍵。`n開始前請將遊戲留在有兌換箭頭的設定頁。按開始後自動切回遊戲。`n執行中切換到其他視窗會停止；請先單組試跑。")
ui.OnEvent("Close", ClosePanel)
A_TrayMenu.Add("顯示兌換助手 v2.1", (*) => ShowPanel())
A_TrayMenu.Default := "顯示兌換助手 v2.1"
UpdatePositions()
ui.Show()

^!1::SavePoint("arrow")
^!2::SavePoint("input")
^!3::SavePoint("confirm")
^!0::StopWork()
^!6::ShowPanel()

ClosePanel(*) {
    global app
    if app.busy
        StopWork()
    else
        ExitApp()
}

ShowPanel() {
    global ui, app
    if app.busy {
        StopWork()
        return
    }
    UpdatePositions()
    ui.Show()
}

StopWork() {
    global app, statusText
    app.stop := true
    statusText.Text := "已要求停止工作。"
}

UpdatePositions() {
    global app, positionText
    text := ""
    for pair in [["arrow", "兌換箭頭"], ["input", "輸入兌換碼空格"], ["confirm", "確認按鈕"]] {
        key := pair[1]
        text .= pair[2] ": " (app.points.Has(key) ? "已設定（" app.points[key][1] ", " app.points[key][2] "）" : "未設定") "`n"
    }
    title := app.hwnd && WinExist("ahk_id " app.hwnd) ? WinGetTitle("ahk_id " app.hwnd) : "未綁定"
    positionText.Text := text "綁定視窗：" title "`n程式編號：" ProcessExist()
}

SavePoint(key) {
    global app, statusText
    if app.busy
        return
    try {
        hwnd := WinExist("A")
        if !hwnd || WinGetPID("ahk_id " hwnd) = ProcessExist()
            throw Error("請先點遊戲取得焦點，再將滑鼠移到位置按校準鍵。")
        WinGetClientPos(, , &w, &h, "ahk_id " hwnd)
        MouseGetPos(&x, &y)
        if x < 0 || y < 0 || x >= w || y >= h
            throw Error("滑鼠不在目前遊戲視窗內容範圍內。")
        if key = "arrow" {
            if app.hwnd != hwnd || app.width != w || app.height != h
                app.points.Clear()
            app.hwnd := hwnd
            app.width := w
            app.height := h
        } else if hwnd != app.hwnd || w != app.width || h != app.height {
            throw Error("請先在同一遊戲視窗校準兌換箭頭；切換尺寸後需重設三個位置。")
        }
        app.points[key] := [x, y]
        UpdatePositions()
        statusText.Text := "校準已記錄。程式編號：" ProcessExist()
        ToolTip("v2.1 程式 " ProcessExist() "：已設定 " key "（" x ", " y "）")
        SoundBeep 1200, 100
        SetTimer(() => ToolTip(), -2000)
    } catch as err {
        statusText.Text := err.Message
        MsgBox(err.Message, "校準未完成")
    }
}

ReadQueue() {
    global listBox
    codes := []
    for line in StrSplit(listBox.Value, "`n", "`r") {
        code := Trim(line)
        if code != ""
            codes.Push(code)
    }
    return codes
}

QueueText(codes) {
    result := ""
    for code in codes
        result .= code "`r`n"
    return RTrim(result, "`r`n")
}

CheckGame() {
    global app
    if app.stop
        throw Error("你已停止工作。")
    if !WinActive("ahk_id " app.hwnd)
        throw Error("遊戲失去焦點，工作已停止。")
    WinGetClientPos(, , &w, &h, "ahk_id " app.hwnd)
    if w != app.width || h != app.height
        throw Error("遊戲尺寸改變，工作已停止；請重新校準。")
}

WaitGame(ms) {
    deadline := A_TickCount + ms
    loop {
        CheckGame()
        if A_TickCount >= deadline
            break
        Sleep 30
    }
}

ClickSaved(key) {
    global app
    CheckGame()
    p := app.points[key]
    Click p[1], p[2]
}

Redeem(batch) {
    global app, ui, listBox, statusText, oneButton, allButton
    if app.busy
        return
    for key in ["arrow", "input", "confirm"] {
        if !app.points.Has(key) {
            UpdatePositions()
            MsgBox("請先用 Ctrl+Alt+1／2／3 完成三個位置校準。", "尚未校準")
            return
        }
    }
    codes := ReadQueue()
    if !codes.Length {
        statusText.Text := "兌換碼清單已空，已停止工作。"
        return
    }
    for code in codes {
        if !RegExMatch(code, "^[A-Za-z0-9_-]+$") {
            MsgBox("清單請每行只放一組兌換碼。此行含有其他字元：`n" code)
            return
        }
    }
    app.busy := true
    app.stop := false
    listBox.Enabled := false
    oneButton.Enabled := false
    allButton.Enabled := false
    savedClipboard := 0
    haveClipboard := false
    ownedClipboard := ""
    current := ""
    attempted := 0
    try {
        savedClipboard := ClipboardAll()
        haveClipboard := true
        if !WinExist("ahk_id " app.hwnd)
            throw Error("找不到校準的遊戲視窗，請重新校準。")
        ui.Hide()
        WinActivate "ahk_id " app.hwnd
        if !WinWaitActive("ahk_id " app.hwnd, , 3)
            throw Error("無法切回遊戲。")
        ToolTip("3 秒後開始；Ctrl+Alt+0 停止。")
        WaitGame(3000)
        while codes.Length {
            current := ""
            ; 1. Open the redemption dialog.
            ClickSaved("arrow")
            WaitGame(1000)
            ; 2. Focus the code field.
            ClickSaved("input")
            WaitGame(300)
            ; 3. Copy the first code, then delete it from the visible queue.
            CheckGame()
            A_Clipboard := ""
            A_Clipboard := codes[1]
            if !ClipWait(1)
                throw Error("複製兌換碼失敗；本組尚未從清單移除。")
            ownedClipboard := codes[1]
            CheckGame()
            current := codes.RemoveAt(1)
            listBox.Value := QueueText(codes)
            statusText.Text := "本次取出：" current "；剩餘 " codes.Length " 組。"
            ; 4. Paste one code into the focused field.
            Send "^a"
            WaitGame(150)
            Send "^v"
            WaitGame(500)
            ; 5. Click confirmation.
            ClickSaved("confirm")
            attempted += 1
            ToolTip("已嘗試 " attempted " 組；剩餘 " codes.Length " 組。Ctrl+Alt+0 停止。")
            ; 6. Wait three seconds before the next iteration.
            WaitGame(3000)
            if !batch
                break
        }
        statusText.Text := "本次已嘗試 " attempted " 組；剩餘 " codes.Length " 組。結果請以遊戲提示為準。"
    } catch as err {
        statusText.Text := err.Message
        if current != ""
            statusText.Text .= "`n最後取出的碼：" current "（已移出清單；請確認是否送出，必要時自行加回。）"
    } finally {
        ; Restore only if the clipboard still contains the last value we set.
        try {
            if haveClipboard && ownedClipboard != "" && A_Clipboard = ownedClipboard
                A_Clipboard := savedClipboard
        } catch {
            statusText.Text .= "`n剪貼簿未能還原。"
        }
        app.busy := false
        listBox.Enabled := true
        oneButton.Enabled := true
        allButton.Enabled := true
        ToolTip()
        UpdatePositions()
        ui.Show()
    }
}
