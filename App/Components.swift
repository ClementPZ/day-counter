import SwiftUI

/// Header row: 44pt side slots, centered caption.
struct TopBar<Leading: View, Trailing: View>: View {
    let title: String
    var size: CGFloat = 12
    var tracking: CGFloat = 0.3
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading.frame(width: 44, height: 44)
            Caption(title, size: size, tracking: tracking)
                .frame(maxWidth: .infinity)
            trailing.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }
}

struct IconButton: View {
    let systemName: String
    var bordered = false
    var color: Color = Theme.muted
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: bordered ? 18 : 17, weight: .light))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background {
                    if bordered {
                        Circle().fill(Theme.surface)
                            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryButton: View {
    let title: LocalizedStringResource
    var width: CGFloat? = nil
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: width ?? .infinity)
                .frame(width: width, height: 52)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// The field look used across the sheet: dark fill, hairline, 14 radius.
struct FieldBackground: ViewModifier {
    var radius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background(Theme.background, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

extension View {
    func fieldBackground(radius: CGFloat = 14) -> some View {
        modifier(FieldBackground(radius: radius))
    }
}

/// Switch with the accent gradient when on.
struct AccentToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 12)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.white.opacity(0.16)))
                        .frame(width: 51, height: 31)
                    Circle()
                        .fill(.white)
                        .frame(width: 27, height: 27)
                        .padding(2)
                        .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? String(localized: "On") : String(localized: "Off"))
        .accessibilityAddTraits(.isToggle)
    }
}

struct ToggleRow: View {
    let label: LocalizedStringResource
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(label).font(.system(size: 17)).foregroundStyle(.white)
        }
        .toggleStyle(AccentToggleStyle())
        .padding(.horizontal, 16)
        .frame(height: 56)
        .fieldBackground()
    }
}

/// A choice the switcher can show.
protocol SwitcherOption: Hashable, CaseIterable where AllCases: RandomAccessCollection {
    var label: String { get }
}

extension CounterMode: SwitcherOption {}
extension NotesMode: SwitcherOption {}

/// Two option switcher, as in the design.
struct ModeSwitcher<Option: SwitcherOption>: View {
    @Binding var mode: Option

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(Option.allCases), id: \.self) { option in
                let selected = option == mode
                Button {
                    withAnimation(.snappy(duration: 0.2)) { mode = option }
                } label: {
                    Text(option.label)
                        .font(.system(size: 15, weight: selected ? .medium : .regular))
                        .foregroundStyle(selected ? .white : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Theme.raised)
                                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(Theme.hairlineStrong, lineWidth: 1))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(height: 44)
        .fieldBackground()
    }
}
