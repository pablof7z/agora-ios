import SwiftUI

struct FloatingTabBar<T: Hashable & CaseIterable & Identifiable>: View where T.AllCases: RandomAccessCollection {
    @Binding var selection: T
    let label: (T) -> String

    @Namespace private var namespace

    var body: some View {
        GlassContainer {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(T.allCases)) { item in
                        tabButton(for: item)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private func tabButton(for item: T) -> some View {
        let isSelected = selection == item

        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selection = item
            }
        } label: {
            Text(label(item))
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background {
                    if isSelected {
                        selectedBackground
                    }
                }
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var selectedBackground: some View {
        if #available(iOS 26.0, *) {
            Capsule()
                .fill(Color.accentColor)
                .glassEffect(.regular.interactive())
                .matchedGeometryEffect(id: "tab", in: namespace)
        } else {
            Capsule()
                .fill(Color.accentColor)
                .matchedGeometryEffect(id: "tab", in: namespace)
        }
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var selection: FeedContentType = .notes

        var body: some View {
            VStack {
                FloatingTabBar(selection: $selection) { type in
                    type.rawValue
                }
                Spacer()
            }
        }
    }

    return PreviewWrapper()
}
