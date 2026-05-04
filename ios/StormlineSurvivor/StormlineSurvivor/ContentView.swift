import SpriteKit
import SwiftUI

struct ContentView: View {
    @State private var scene = GameScene()

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            .ignoresSafeArea()
            .statusBarHidden(true)
            .onAppear {
                scene.scaleMode = .resizeFill
            }
    }
}

#Preview {
    ContentView()
}
