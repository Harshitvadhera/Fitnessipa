import SwiftUI

@main
struct AestheticModeONApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    var body: some View {
        ZStack {
            Color(red: 11/255, green: 13/255, blue: 18/255)
                .ignoresSafeArea()
            WebViewContainer()
                .ignoresSafeArea(.all, edges: .bottom)
        }
    }
}
