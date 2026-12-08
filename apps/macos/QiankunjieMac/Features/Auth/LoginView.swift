import QiankunjieAuth
import QiankunjieDesignSystem
import SwiftUI

@MainActor
struct LoginView: View {
    let authModel: AuthModel
    let onAuthenticated: @MainActor () -> Void
    var onCancel: (() -> Void)?
    private let deviceProvider: MacAuthDeviceProvider

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.qiankunjiePalette) private var palette
    @State private var username = ""
    @State private var password = ""
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case username
        case password
    }

    init(
        authModel: AuthModel,
        onAuthenticated: @escaping @MainActor () -> Void,
        onCancel: (() -> Void)? = nil,
        deviceProvider: MacAuthDeviceProvider = MacAuthDeviceProvider()
    ) {
        self.authModel = authModel
        self.onAuthenticated = onAuthenticated
        self.onCancel = onCancel
        self.deviceProvider = deviceProvider
    }

    private var canSubmit: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
            && !authModel.isSubmitting
    }

    var body: some View {
        loginCard
            .padding(32)
            .frame(width: 420)
            .background {
                RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous)
                    .fill(palette.popoverSurface)
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.22), radius: 30, y: 14)
            }
            .overlay {
                RoundedRectangle(cornerRadius: QiankunjieRadius.sheet, style: .continuous)
                    .strokeBorder(palette.hairlineStrong)
            }
            .overlay(alignment: .topTrailing) {
                if let onCancel {
                    Button {
                        onCancel()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(palette.inkMuted)
                    }
                    .buttonStyle(QiankunjiePlainButtonStyle())
                    .padding(14)
                    .accessibilityLabel("关闭登录")
                }
            }
            .foregroundStyle(palette.inkPrimary)
            .preferredColorScheme(colorScheme)
    }

    private var loginCard: some View {
        VStack(alignment: .center, spacing: 24) {
            brandHeader
            fields
            errorMessage
            submitButton
        }
    }

    private var brandHeader: some View {
        VStack(spacing: 12) {
            BrandAssetName.brandLogo.image
                .resizable()
                .scaledToFit()
                .frame(width: 68, height: 68)
                .accessibilityLabel(BrandAssetName.brandLogo.accessibilityLabel)

            VStack(spacing: 5) {
                Text("欢迎回到乾坤戒")
                    .qiankunjieFont(.sectionTitle)
                    .foregroundStyle(palette.inkPrimary)

                Text("登录后继续收纳与阅读你的秘境手札")
                    .qiankunjieFont(.metaCaption)
                    .foregroundStyle(palette.inkMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var fields: some View {
        VStack(spacing: 12) {
            fieldRow(
                title: "用户名",
                systemImage: "person",
                field: Field.username
            ) {
                TextField("用户名", text: $username)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .username)
                    .autocorrectionDisabled()
                    .textContentType(.username)
                    .onSubmit { focusedField = .password }
            }

            fieldRow(
                title: "密码",
                systemImage: "lock",
                field: Field.password
            ) {
                SecureField("密码", text: $password)
                    .textFieldStyle(.plain)
                    .focused($focusedField, equals: .password)
                    .onSubmit(submit)
            }
        }
    }

    private func fieldRow<Content: View>(
        title: String,
        systemImage: String,
        field: Field,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(
                    focusedField == field ? palette.accentGold : palette.inkMuted
                )
                .frame(width: 16)

            content()
                .qiankunjieFont(.uiBody)
                .foregroundStyle(palette.inkPrimary)
        }
        .padding(.horizontal, 13)
        .frame(height: 38)
        .background(palette.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(
                    focusedField == field ? palette.accentBorder : palette.hairlineStrong,
                    lineWidth: focusedField == field ? 1.2 : 1
                )
        }
        .accessibilityLabel(title)
        .contentShape(Rectangle())
        .onTapGesture { focusedField = field }
    }

    @ViewBuilder
    private var errorMessage: some View {
        if let errorMessage = authModel.errorMessage {
            Text(errorMessage)
                .qiankunjieFont(.metaCaption)
                .foregroundStyle(palette.semanticError)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private var submitButton: some View {
        Button(action: submit) {
            HStack(spacing: 8) {
                if authModel.isSubmitting {
                    ProgressView()
                        .controlSize(.small)
                        .tint(palette.onAccentGold)
                }
                Text(authModel.isSubmitting ? "正在登录" : "登录")
                    .qiankunjieFont(.uiBody)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(palette.onAccentGold)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
                canSubmit || authModel.isSubmitting
                    ? palette.accentGold
                    : palette.accentGold.opacity(0.45),
                in: RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .disabled(!canSubmit)
        .keyboardShortcut(.defaultAction)
    }

    private func submit() {
        guard canSubmit else { return }

        Task {
            let succeeded = await authModel.login(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                device: deviceProvider.currentDevice
            )
            if succeeded {
                onAuthenticated()
            }
        }
    }
}
