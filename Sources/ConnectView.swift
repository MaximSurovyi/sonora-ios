import SwiftUI

/// Первый экран: ввод адреса сервера Sonora.
struct ConnectView: View {
    @ObservedObject var store: ServerStore
    @State private var text = ""
    @State private var error = ""

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image("LaunchLogo")
                .resizable().scaledToFit()
                .frame(width: 110, height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 26))
            Text("Sonora").font(.system(size: 32, weight: .bold)).foregroundColor(Color.white)
            Text("Введите адрес вашего сервера Sonora")
                .foregroundColor(Color.white.opacity(0.7)).multilineTextAlignment(.center)
            TextField("https://sonora.example.com", text: $text)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .keyboardType(.URL)
                .padding(14)
                .background(Color.white.opacity(0.12))
                .cornerRadius(12)
                .foregroundColor(Color.white)
            if !error.isEmpty { Text(error).foregroundColor(Color.red).font(.footnote) }
            Button(action: connect) {
                Text("Подключиться").bold()
                    .frame(maxWidth: .infinity).padding(14)
                    .background(Color.blue).foregroundColor(Color.white).cornerRadius(12)
            }
            Text("Сервер Sonora — это ваш компьютер или сервер вашей организации. Адрес должен начинаться с https://")
                .font(.footnote).foregroundColor(Color.white.opacity(0.5)).multilineTextAlignment(.center)
            Spacer()
        }
        .padding(24)
    }

    private func connect() {
        guard let u = ServerStore.normalize(text) else {
            error = "Введите корректный адрес вида https://..."
            return
        }
        error = ""
        store.save(u)
    }
}
