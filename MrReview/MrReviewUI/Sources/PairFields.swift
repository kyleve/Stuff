import SwiftUI

struct PairFields: View {
    @Binding var address: String
    @Binding var device: String
    @Binding var code: String

    var body: some View {
        Group {
            VStack(alignment: .leading) {
                Text("Server address").accessibilityHidden(true)
                TextField(
                    "Server address",
                    text: $address,
                    prompt: Text("From the terminal"),
                    axis: .vertical,
                )
                .textInputAutocapitalization(.never)
            }
            VStack(alignment: .leading) {
                Text("Name this device").accessibilityHidden(true)
                TextField("Device name", text: $device, prompt: Text("Work laptop"))
            }
            VStack(alignment: .leading) {
                Text("Six-digit code").accessibilityHidden(true)
                SecureField("Six-digit code", text: $code, prompt: Text("Valid for five minutes"))
                    .textContentType(.oneTimeCode)
                    .keyboardType(.numberPad)
            }
        }
        .textFieldStyle(.roundedBorder)
        .autocorrectionDisabled()
    }
}
