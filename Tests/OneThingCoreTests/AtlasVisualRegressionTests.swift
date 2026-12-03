import AppKit
import SwiftUI
import XCTest
@testable import OneThingCore

final class AtlasVisualRegressionTests:XCTestCase {
    @MainActor func testTerrainNeverPaintsPaperAcrossEmptyOcean() throws {
        for night in [false,true] {
            let empty=try terrain(shores:[],night:night)
            XCTAssertTrue((0..<empty.pixelsHigh).allSatisfy{y in
                stride(from:0,to:empty.pixelsWide,by:7).allSatisfy{x in (empty.colorAt(x:x,y:y)?.alphaComponent ?? 1)<0.01}
            })
            let land=try terrain(shores:[0],night:night)
            XCTAssertTrue((0..<land.pixelsHigh).contains{y in
                stride(from:0,to:land.pixelsWide,by:7).contains{x in (land.colorAt(x:x,y:y)?.alphaComponent ?? 0)>0.8}
            })
        }
    }
    @MainActor func testMenuPanelCornersStayTransparentInBothThemes() throws {
        _ = NSApplication.shared
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("panel-corners-\(UUID()).json")
        defer{try? FileManager.default.removeItem(at:url)}
        let store=try FocusStore(persistence:PersistenceManager(fileURL:url),automaticallyTick:false)
        for theme:AtlasThemeMode in [.day,.night] {
            var preferences=store.atlas;preferences.theme=theme;try store.saveAtlasPreferences(preferences)
            let renderer=ImageRenderer(content:MenuBarPopoverContent(store:store,onSizeChange:{_ in}).padding(8))
            let bitmap=NSBitmapImageRep(cgImage:try XCTUnwrap(renderer.cgImage))
            for x in [8,bitmap.pixelsWide-9] {
                XCTAssertLessThan(try XCTUnwrap(bitmap.colorAt(x:x,y:8)).alphaComponent,0.6)
                XCTAssertLessThan(try XCTUnwrap(bitmap.colorAt(x:x,y:bitmap.pixelsHigh-9)).alphaComponent,0.6)
            }
        }
    }
    @MainActor func testActionSymbolsExistOnSupportedSystem() {
        for symbol in ["trophy","flag","map","xmark","minus","plus","rotate.right","mappin.and.ellipse","pencil","trash","checkmark","arrow.triangle.2.circlepath","arrow.uturn.backward","forward.end","arrow.up.left.and.arrow.down.right"] {
            XCTAssertNotNil(NSImage(systemSymbolName:symbol,accessibilityDescription:nil),symbol)
        }
    }
    @MainActor private func terrain(shores:Set<Int>,night:Bool) throws -> NSBitmapImageRep {
        let view=Canvas {context,size in
            context.scaleBy(x:0.5,y:0.5)
            AtlasTerrainDrawing.draw(context:&context,palette:AtlasPalette(night:night),drawWater:false,drawBuildings:false,visibleShores:shores,drawBridges:false)
        }.frame(width:480,height:300)
        return NSBitmapImageRep(cgImage:try XCTUnwrap(ImageRenderer(content:view).cgImage))
    }
}
