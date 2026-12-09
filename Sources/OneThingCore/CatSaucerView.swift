import SwiftUI

/// 兼容旧调用点的适配器；实际渲染由 GlassDomeCatUFOView 承担。
struct CatSaucerView: View {
    let state: FocusAppState
    var night = false
    var fixedTime: Double?
    var renderScale: Double = 1
    var body: some View {
        GlassDomeCatUFOView(state: CatUFOState(state), isNight: night, fixedTime: fixedTime)
            .frame(width: 47 * renderScale, height: 51 * renderScale)
    }
}
