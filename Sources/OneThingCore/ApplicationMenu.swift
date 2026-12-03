import AppKit

@MainActor
enum ApplicationMenu {
    static func make()->NSMenu {
        let menu=NSMenu()
        let app=NSMenuItem();menu.addItem(app)
        let appMenu=NSMenu(title:"One Thing");app.submenu=appMenu
        appMenu.addItem(withTitle:"退出 One Thing",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit=NSMenuItem();menu.addItem(edit)
        let editMenu=NSMenu(title:"编辑");edit.submenu=editMenu
        editMenu.addItem(withTitle:"撤销",action:Selector(("undo:")),keyEquivalent:"z")
        let redo=editMenu.addItem(withTitle:"重做",action:Selector(("redo:")),keyEquivalent:"z")
        redo.keyEquivalentModifierMask=[.command,.shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle:"剪切",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        editMenu.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        editMenu.addItem(withTitle:"粘贴",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        editMenu.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        // Nil targets route commands to the active native field editor, including SwiftUI inputs.
        return menu
    }
}
