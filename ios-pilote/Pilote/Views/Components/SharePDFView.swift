import PDFKit
import SwiftUI
import UIKit

/// Native PDF preview backed by PDFKit.
struct PDFPreviewView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.backgroundColor = UIColor(hex: 0xF7F5F0)
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.dataRepresentation() != data {
            uiView.document = PDFDocument(data: data)
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Full document preview with share / save actions.
struct DocumentPDFScreen: View {
    let title: String
    let fileName: String
    let pdfData: Data
    @Environment(\.dismiss) private var dismiss
    @State private var isSharing = false

    var body: some View {
        NavigationStack {
            PDFPreviewView(data: pdfData)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fermer") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            isSharing = true
                        } label: {
                            Label("Partager", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                .sheet(isPresented: $isSharing) {
                    if let url = PDFService.writeToTemporaryFile(pdfData, fileName: fileName) {
                        ShareSheet(items: [url])
                    } else {
                        ShareSheet(items: [pdfData])
                    }
                }
        }
    }
}
