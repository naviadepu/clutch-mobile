import SwiftUI

/// The bar after a period edit: what changed, and Undo.
struct UndoToast: View {
    @ObservedObject private var center = UndoCenter.shared

    var body: some View {
        Group {
            if let item = center.item {
                HStack(spacing: 12) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(CycleEngine.Phase.period.tint)
                    Text(item.message)
                        .font(.custom("DMSans-Regular", size: 14))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Spacer(minLength: 6)
                    Button("Undo") {
                        withAnimation(.easeInOut(duration: 0.2)) { center.undo() }
                    }
                    .font(.custom("DMSans-Regular", size: 14).weight(.semibold))
                    .foregroundStyle(Color.strawberry)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
                .background(Color.cardInk.opacity(0.94), in: Capsule())
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                .padding(.horizontal, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(item.id)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: center.item?.id)
    }
}
