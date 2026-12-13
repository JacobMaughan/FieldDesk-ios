import UIKit

func makePDF(_ job: Job, _ business: BusinessProfile, estimateHours: Double? = nil) -> URL? {
    let isEstimate = estimateHours != nil
    let number = (isEstimate ? "EST-" : "INV-") + job.id.uuidString.prefix(6)
    let hours = ((estimateHours ?? job.hours) * 100).rounded() / 100
    let labor = hours * job.rate
    let materials = job.materials ?? []
    let parts = materials.reduce(0) { $0 + $1.total }
    let taxable = (business.taxLabor ? labor : 0) + (business.taxMaterials ? parts : 0)
    let tax = (taxable * business.taxRate).rounded() / 100

    let page = CGRect(x: 0, y: 0, width: 612, height: 792)
    let url = FileManager.default.temporaryDirectory.appending(path: "\(number).pdf")
    do {
        try UIGraphicsPDFRenderer(bounds: page).writePDF(to: url) { context in
            context.beginPage()
            var y: CGFloat = 40

            func line(_ left: String, _ right: String = "", bold: Bool = false) {
                if y > 700 { context.beginPage(); y = 40 }
                let font = bold ? UIFont.boldSystemFont(ofSize: 14) : .systemFont(ofSize: 12)
                let attributes: [NSAttributedString.Key: Any] =
                    [.font: font, .foregroundColor: UIColor.black]
                let box = CGRect(x: 40, y: y, width: 420, height: 100)
                let height = (left as NSString).boundingRect(
                    with: box.size, options: .usesLineFragmentOrigin,
                    attributes: attributes, context: nil).height
                (left as NSString).draw(in: box, withAttributes: attributes)
                let width = (right as NSString).size(withAttributes: attributes).width
                (right as NSString).draw(at: CGPoint(x: 572 - width, y: y),
                                         withAttributes: attributes)
                y += max(20, ceil(height) + 6)
            }

            if let data = business.logo, let logo = UIImage(data: data),
               logo.size.width > 0, logo.size.height > 0 {
                let scale = min(150 / logo.size.width, 80 / logo.size.height)
                logo.draw(in: CGRect(x: 40, y: y, width: logo.size.width * scale,
                                     height: logo.size.height * scale))
                y += 95
            }
            for text in [business.name, business.address, business.phone, business.email]
            where !text.isEmpty {
                line(text)
            }
            y += 20
            line("\(isEstimate ? "Estimate" : "Invoice") \(number)",
                 Date().formatted(date: .abbreviated, time: .omitted), bold: true)
            line("For: \(job.client)")
            if let address = job.address, !address.isEmpty { line(address) }
            line("Job: \(job.title)")
            y += 20
            line("Labor: \(String(format: "%.2f", hours)) hours at \(money(job.rate))", money(labor))
            for item in materials {
                line("\(item.name) x \(item.quantity.formatted())", money(item.total))
            }
            y += 10
            line("Subtotal", money(labor + parts))
            line("Tax", money(tax))
            line("Total", money(labor + parts + tax), bold: true)
            if !isEstimate && job.paid == true { line("PAID", bold: true) }
        }
        return url
    } catch {
        return nil
    }
}
