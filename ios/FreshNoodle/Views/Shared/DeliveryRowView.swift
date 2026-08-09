import SwiftUI

struct DeliveryRowView: View {
    let delivery: Delivery

    private var totalPaid: Double {
        delivery.payments?.reduce(0) { $0 + $1.amount } ?? 0
    }

    var body: some View {
        HStack(spacing: 12) {
            RemotePhotoView(photoUrl: delivery.photoUrl)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(delivery.customer?.name ?? delivery.nameHint ?? "Pending review")
                    .font(.headline)
                    .foregroundStyle(delivery.customer == nil ? .orange : .primary)
                if let locationLabel {
                    Text(locationLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(delivery.capturedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(String(format: "%.1f kg", delivery.weightKg))
                    .font(.subheadline.weight(.medium))
                if totalPaid > 0 {
                    Text(totalPaid.formatted(.number.precision(.fractionLength(0))))
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var locationLabel: String? {
        delivery.location?.name ?? delivery.location?.address ?? delivery.shipper?.name
    }
}
