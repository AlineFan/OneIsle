import AppKit
import XCTest
@testable import OneThingCore

final class RewardAssetTests:XCTestCase {
    @MainActor func testEveryAllowedChoiceHasRealTransparentLittleCityAssets() throws {
        for focus in [false,true] {
            for kind in focus ? AchievementKind.focusChoices:AchievementKind.allCases {
                for night in [false,true] {for roof in AchievementAtlas.roofs {
                    let name=AtlasRewardAssets.name(kind,focus:focus,night:night,roof:roof)
                    let image=try XCTUnwrap(AtlasRewardAssets.image(kind,focus:focus,night:night,roof:roof),name)
                    let bitmap=try XCTUnwrap(NSBitmapImageRep(data:try XCTUnwrap(image.tiffRepresentation)))
                    XCTAssertTrue(bitmap.hasAlpha,name)
                    XCTAssertEqual(bitmap.pixelsWide,192);XCTAssertEqual(bitmap.pixelsHigh,160)
                    XCTAssertLessThan(bitmap.colorAt(x:0,y:0)!.alphaComponent,0.01,name)
                }}
            }
        }
        for kind in AchievementKind.focusChoices {
            for night in [false,true] {
                let focus=try XCTUnwrap(AtlasRewardAssets.image(kind,focus:true,night:night,roof:AchievementAtlas.roofs[0]))
                let manual=try XCTUnwrap(AtlasRewardAssets.image(kind,focus:false,night:night,roof:AchievementAtlas.roofs[0]))
                XCTAssertNotEqual(focus.tiffRepresentation,manual.tiffRepresentation,"Manual \(kind) must visibly include its own ornaments")
            }
        }
    }
}
