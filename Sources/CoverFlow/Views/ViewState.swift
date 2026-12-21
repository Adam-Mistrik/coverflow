import SwiftUI

/// Wrapper over `SwiftUI.State<Value>` that works identically in Xcode and standalone
/// macOS Command Line Tools (where the `SwiftUIMacros` plugin is not bundled).
@propertyWrapper
struct ViewState<Value>: DynamicProperty {
    private var storage: SwiftUI.State<Value>

    init(wrappedValue: Value) {
        self.storage = SwiftUI.State(initialValue: wrappedValue)
    }

    var wrappedValue: Value {
        get { storage.wrappedValue }
        nonmutating set { storage.wrappedValue = newValue }
    }

    var projectedValue: Binding<Value> {
        storage.projectedValue
    }
}
