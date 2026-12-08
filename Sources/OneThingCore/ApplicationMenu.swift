import AppKit

@MainActor
enum ApplicationMenu {
    static func make()->NSMenu {
        let menu=NSMenu()
        let app=NSMenuItem();menu.addItem(app)
        let appMenu=NSMenu(title:"OneIsle");app.submenu=appMenu
        appMenu.addItem(withTitle:L("退出 OneIsle"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit=NSMenuItem();menu.addItem(edit)
        let editMenu=NSMenu(title:L("编辑"));edit.submenu=editMenu
        editMenu.addItem(withTitle:L("撤销"),action:Selector(("undo:")),keyEquivalent:"z")
        let redo=editMenu.addItem(withTitle:L("重做"),action:Selector(("redo:")),keyEquivalent:"z")
        redo.keyEquivalentModifierMask=[.command,.shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle:L("剪切"),action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        editMenu.addItem(withTitle:L("复制"),action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        editMenu.addItem(withTitle:L("粘贴"),action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        editMenu.addItem(withTitle:L("全选"),action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        // Nil targets route commands to the active native field editor, including SwiftUI inputs.
        return menu
    }
}
