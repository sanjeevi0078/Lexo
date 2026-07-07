//  ActionViewController.swift
//  Lexo — LexoLookup Action extension entry point. REPLACES the Xcode
//  template's ActionViewController.swift (same class name, so the
//  template's MainInterface.storyboard keeps working unchanged).
//  Target membership: LexoLookup extension ONLY.
//
//  Extracts the selected text from the extension context (handling both
//  public.plain-text and broader public.text providers, plus the
//  attributedContentText fallback), trims it, and hosts LookupRootView.

import UIKit
import SwiftUI
import UniformTypeIdentifiers

final class ActionViewController: UIViewController {

    // The template storyboard may have connections to these; keeping them
    // as optionals prevents "not key value coding-compliant" crashes
    // whether or not you deleted the template's image view / nav bar.
    @IBOutlet weak var imageView: UIImageView?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(LexoTheme.paper)
        imageView?.isHidden = true
        view.subviews.forEach { $0.isHidden = true } // hide template chrome

        extractSelectedText { [weak self] text in
            DispatchQueue.main.async {
                self?.presentLookup(for: text ?? "")
            }
        }
    }

    // MARK: - Text extraction

    private func extractSelectedText(completion: @escaping (String?) -> Void) {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }

        // Prefer the most specific type; "public.text" covers rich-text
        // providers some apps hand over instead of plain text.
        let candidateTypes = [UTType.plainText.identifier, UTType.text.identifier]
        for type in candidateTypes {
            if let provider = providers.first(where: {
                $0.hasItemConformingToTypeIdentifier(type)
            }) {
                provider.loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                    completion(Self.string(from: item))
                }
                return
            }
        }
        // Fallback: some hosts only populate attributedContentText.
        completion(items.compactMap { $0.attributedContentText?.string }.first)
    }

    private static func string(from item: NSSecureCoding?) -> String? {
        switch item {
        case let text as String:
            return text
        case let text as NSAttributedString:
            return text.string
        case let data as Data:
            return String(data: data, encoding: .utf8)
        default:
            return nil
        }
    }

    // MARK: - Hosting

    private func presentLookup(for text: String) {
        // Guard against absurd selections before any processing.
        let bounded = String(text.prefix(200))

        let root = LookupRootView(
            store: DictionaryStore.bundled(),
            initialSelection: bounded,
            onDone: { [weak self] in self?.finish() })

        let host = UIHostingController(rootView: root)
        host.view.backgroundColor = UIColor(LexoTheme.paper)
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        host.didMove(toParent: self)
    }

    private func finish() {
        extensionContext?.completeRequest(
            returningItems: extensionContext?.inputItems, completionHandler: nil)
    }

    /// Kept for the template storyboard's Done bar button, if present.
    @IBAction func done() {
        finish()
    }
}
