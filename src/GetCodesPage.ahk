ShowGetCodesPage() {
    global app, ui, aot
    if app.busy
        return
    dialog := Gui("+Owner" ui.Hwnd, "取得兌換碼")
    if aot.Value
        dialog.Opt("+AlwaysOnTop")
    dialog.SetFont("s10", "Microsoft JhengHei")
    dialog.AddButton("xm w520 h36", "開啟兌換碼網站 (codes.yar.gg)").OnEvent("Click", (*) => Run("https://codes.yar.gg/"))
    dialog.SetFont("s12", "Microsoft JhengHei")
    dialog.AddText("xm y+16 w520", "建議操作流程：")
    dialog.AddText("xm w520", "1. 點擊網站右上角的「...」。`n2. 選擇「複製未使用的兌換碼」。`n3. 到主頁輸入框貼上，執行批量兌換。`n4. 確認全部兌換完成後，記得回到網站點擊「所有標為已使用」。")
    dialog.SetFont("s10", "Microsoft JhengHei")
    dialog.AddButton("xm y+16 w520 h32", "關閉").OnEvent("Click", (*) => CloseGetCodesPage(dialog))
    dialog.OnEvent("Close", (*) => CloseGetCodesPage(dialog))
    dialog.OnEvent("Escape", (*) => CloseGetCodesPage(dialog))
    ui.Opt("+Disabled")
    dialog.Show()
}

CloseGetCodesPage(dialog) {
    global ui
    ui.Opt("-Disabled")
    dialog.Destroy()
    ui.Show()
}
