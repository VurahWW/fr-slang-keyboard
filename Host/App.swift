import SwiftUI

@main
struct FRSlangHostApp: App {
    @State private var test = ""
    var body: some Scene {
        WindowGroup {
            Form {
                Section("Enable the keyboard") {
                    Text("1. Settings → General → Keyboard → Keyboards")
                    Text("2. Add New Keyboard… → FR Slang")
                    Text("3. Tap FR Slang → turn on Allow Full Access (needed for Gemini)")
                    Text("4. In any text field, hold 🌐 and pick FR Slang")
                }
                Section("Try it") {
                    TextField("Type English here", text: $test, axis: .vertical)
                }
            }
        }
    }
}
