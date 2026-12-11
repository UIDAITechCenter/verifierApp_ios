//
//  VerificationScreenViewController.swift
//  test_jwt
//
//  Consent screen with two flows:
//  - Legacy:  getJWT → pehchaan://…?request=<jwt>&callback=verifierApp → ?response=<sd-jwt>
//  - OpenID4VP app-to-app: create-request → app_link → https://…/openid/app/return?response_code=… (universal link)
//
//  UI follows the Pehchaan app (see Theme): review card + consent card with
//  Reject / Approve, then a status banner and a details card for the result.
//

import UIKit

final class VerificationScreenViewController: UIViewController {

    // MARK: - Input

    var binaryString: String = ""
    var selectedFieldsForVerification: [String] = []
    /// Selected fields requested as optional (OpenID flow only).
    var optionalFieldsForVerification: Set<String> = []
    var isOpenIDFlow = false

    // MARK: - Result model

    private enum ResultStatus {
        case success(title: String, subtitle: String?)
        case failure(title: String, reason: String, code: String?)
    }

    private static let consentText = """
    I hereby provide my voluntary consent to register for the One Card App using my Aadhaar demographic information. This information shall be utilized solely for the purpose of identification during the registration process to demonstrate the app’s capabilities.

    I understand that my information will not be shared with any third party without my explicit consent. By providing this consent, I confirm that I have been duly informed about the intended use of my information.

    Furthermore, I acknowledge that the purpose of data collection is in accordance with the Aadhaar Act, 2016 and all applicable regulations.
    """

    // MARK: - UI

    private let titleLabel = Theme.makeLabel(font: Theme.Font.bold(20), lines: 1)
    private let scrollView = UIScrollView()
    private let contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }()
    /// Review + consent cards (hidden once a result is shown).
    private let consentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }()
    /// Status banner + details card.
    private let resultStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.isHidden = true
        return stack
    }()
    private let bottomBar = UIView()
    private let rejectButton = Theme.makeSecondaryButton("Reject")
    private let approveButton = Theme.makePrimaryButton("Approve")
    private let loaderOverlay: UIView = {
        let overlay = UIView()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        overlay.isHidden = true
        return overlay
    }()
    private let loader = UIActivityIndicatorView(style: .large)

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.background
        setupLayout()
        buildConsent()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    // MARK: - Layout

    private func setupLayout() {
        let header = makeHeader()
        setupBottomBar()

        [header, scrollView, bottomBar, loaderOverlay].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)
        contentStack.addArrangedSubview(consentStack)
        contentStack.addArrangedSubview(resultStack)

        loader.color = Theme.Color.primary
        loader.translatesAutoresizingMaskIntoConstraints = false
        loaderOverlay.addSubview(loader)

        let inset = Theme.Metric.screenInset
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -inset),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: inset),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -inset),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            loaderOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            loaderOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            loaderOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            loaderOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            loader.centerXAnchor.constraint(equalTo: loaderOverlay.centerXAnchor),
            loader.centerYAnchor.constraint(equalTo: loaderOverlay.centerYAnchor)
        ])

        approveButton.addTarget(self, action: #selector(approveButtonTapped), for: .touchUpInside)
        rejectButton.addTarget(self, action: #selector(rejectButtonTapped), for: .touchUpInside)
    }

    private func makeHeader() -> UIView {
        let backButton = UIButton(type: .system)
        backButton.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)), for: .normal)
        backButton.tintColor = Theme.Color.ink
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            backButton.widthAnchor.constraint(equalToConstant: 44),
            backButton.heightAnchor.constraint(equalToConstant: 44)
        ])

        titleLabel.text = "Review request"
        let header = UIStackView(arrangedSubviews: [backButton, titleLabel])
        header.spacing = 4
        header.alignment = .center
        return header
    }

    private func setupBottomBar() {
        bottomBar.backgroundColor = Theme.Color.background
        let divider = Theme.makeDivider()
        let buttons = UIStackView(arrangedSubviews: [rejectButton, approveButton])
        buttons.spacing = 12
        buttons.distribution = .fillEqually
        [divider, buttons].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            bottomBar.addSubview($0)
        }
        let inset = Theme.Metric.screenInset
        NSLayoutConstraint.activate([
            divider.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            divider.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            buttons.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 16),
            buttons.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: inset),
            buttons.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -inset),
            buttons.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }

    // MARK: - Consent

    private func buildConsent() {
        // Verifier + flow summary
        let logo = UIImageView(image: UIImage(named: "VerifierLogo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logo.widthAnchor.constraint(equalToConstant: 48),
            logo.heightAnchor.constraint(equalToConstant: 48)
        ])
        let verifierText = UIStackView(arrangedSubviews: [
            Theme.makeLabel("Your Company", font: Theme.Font.bold(17)),
            Theme.makeLabel(isOpenIDFlow ? "OpenID4VP · app-to-app via Aadhaar App" : "Legacy flow · via Aadhaar App",
                            font: Theme.Font.medium(13), color: Theme.Color.inkSecondary)
        ])
        verifierText.axis = .vertical
        verifierText.spacing = 2
        let verifierRow = UIStackView(arrangedSubviews: [logo, verifierText])
        verifierRow.spacing = 12
        verifierRow.alignment = .center
        consentStack.addArrangedSubview(verifierRow)

        // Requested fields
        consentStack.addArrangedSubview(Theme.makeLabel("Requesting these details", font: Theme.Font.semibold(16)))
        consentStack.addArrangedSubview(makeRequestedFieldsCard())

        // Consent text
        consentStack.addArrangedSubview(Theme.makeLabel("Consent", font: Theme.Font.semibold(16)))
        let consentLabel = Theme.makeLabel(Self.consentText, font: Theme.Font.regular(13), color: Theme.Color.inkSecondary)
        consentStack.addArrangedSubview(wrapInCard(consentLabel, padding: 16))
    }

    private func makeRequestedFieldsCard() -> UIView {
        var rows: [UIView] = []

        if isOpenIDFlow {
            let (supported, skipped) = OpenIDVerifierService.shared.partition(fields: selectedFieldsForVerification)
            if selectedFieldsForVerification.isEmpty {
                rows.append(makeInfoRow(icon: "list.bullet", text: "Default details set by the verifier backend"))
            }
            rows += supported.map {
                makeFieldRow($0, note: optionalFieldsForVerification.contains($0) ? "Optional · user may skip" : nil)
            }
            rows += skipped.map { makeFieldRow($0, note: "Not requested · legacy only") }
            if supported.contains(where: optionalFieldsForVerification.contains) {
                rows.append(makeInfoRow(icon: "info.circle",
                                        text: "Optional details: the user can share any of them, individually or together."))
            }
        } else {
            rows += selectedFieldsForVerification.map { makeFieldRow($0, note: nil) }
        }
        return makeListCard(rows)
    }

    private func makeFieldRow(_ field: String, note: String?) -> UIView {
        let name = Theme.makeLabel(VerifierField.displayName(field), font: Theme.Font.semibold(15),
                                   color: note == nil ? Theme.Color.ink : Theme.Color.inkSecondary)
        let texts = UIStackView(arrangedSubviews: [name])
        texts.axis = .vertical
        texts.spacing = 2
        if let note {
            texts.addArrangedSubview(Theme.makeLabel(note, font: Theme.Font.regular(12), color: Theme.Color.inkSecondary))
        }
        let row = UIStackView(arrangedSubviews: [Theme.makeIconBadge(VerifierField.iconName(field)), texts])
        row.spacing = 14
        row.alignment = .center
        row.alpha = note == nil ? 1 : 0.7
        return row
    }

    private func makeInfoRow(icon: String, text: String) -> UIView {
        let row = UIStackView(arrangedSubviews: [
            Theme.makeIconBadge(icon),
            Theme.makeLabel(text, font: Theme.Font.medium(14))
        ])
        row.spacing = 14
        row.alignment = .center
        return row
    }

    // MARK: - Actions

    @objc private func backTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func rejectButtonTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func approveButtonTapped() {
        if isOpenIDFlow {
            handleOpenIDFlow()
        } else {
            handleContinueFlow()
        }
    }

    /// Entry point for URLs opened in this app (see SceneDelegate).
    func handleURL(_ url: URL) {
        if OpenIDVerifierService.isReturnURL(url) {
            handleOpenIDReturn(url)
        } else {
            handleLegacyReturn(url)
        }
    }

    // MARK: - Result rendering (shared)

    /// Switches from consent to the result layout.
    private func hideConsent() {
        consentStack.isHidden = true
        bottomBar.isHidden = true
        titleLabel.text = "Verification result"
    }

    /// Status banner, then a details card: photo first (if any), then one row
    /// per (field key, value). Field keys are shown with readable names.
    private func showResult(_ status: ResultStatus, rows: [(title: String, value: String)]) {
        hideConsent()
        resultStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resultStack.isHidden = false

        resultStack.addArrangedSubview(makeStatusBanner(status))

        var detailRows: [UIView] = []
        for row in rows where VerifierField.isImage(row.title) {
            if let image = decodeBase64ToImage(row.value) {
                detailRows.append(makePhotoRow(image))
            }
        }
        for row in rows where !VerifierField.isImage(row.title) {
            detailRows.append(makeDetailRow(title: VerifierField.displayName(row.title), value: row.value))
        }
        if !detailRows.isEmpty {
            resultStack.addArrangedSubview(Theme.makeLabel("Details", font: Theme.Font.semibold(16)))
            resultStack.addArrangedSubview(makeListCard(detailRows))
        }

        let newVerification = Theme.makeSecondaryButton("New verification")
        newVerification.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        resultStack.addArrangedSubview(newVerification)
        scrollView.setContentOffset(.zero, animated: false)
    }

    private func makeStatusBanner(_ status: ResultStatus) -> UIView {
        let isSuccess: Bool
        let title: String
        var lines: [String] = []
        switch status {
        case .success(let text, let subtitle):
            isSuccess = true
            title = text
            if let subtitle { lines.append(subtitle) }
        case .failure(let text, let reason, let code):
            isSuccess = false
            title = text
            lines.append(reason)
            if let code, !code.isEmpty { lines.append("Error code \(code)") }
        }

        let tint = isSuccess ? Theme.Color.success : Theme.Color.error
        let icon = UIImageView(image: UIImage(systemName: isSuccess ? "checkmark.circle.fill" : "xmark.octagon.fill",
                                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)))
        icon.tintColor = tint
        icon.setContentHuggingPriority(.required, for: .horizontal)

        let texts = UIStackView(arrangedSubviews: [Theme.makeLabel(title, font: Theme.Font.bold(17), color: tint)])
        texts.axis = .vertical
        texts.spacing = 4
        lines.forEach {
            texts.addArrangedSubview(Theme.makeLabel($0, font: Theme.Font.medium(14), color: Theme.Color.ink))
        }

        let row = UIStackView(arrangedSubviews: [icon, texts])
        row.spacing = 12
        row.alignment = .top

        let banner = wrapInCard(row, padding: 16)
        banner.backgroundColor = isSuccess ? Theme.Color.successBackground : Theme.Color.errorBackground
        banner.layer.shadowOpacity = 0
        banner.layer.borderWidth = 1
        banner.layer.borderColor = tint.withAlphaComponent(0.25).cgColor
        return banner
    }

    private func makeDetailRow(title: String, value: String) -> UIView {
        let stack = UIStackView(arrangedSubviews: [
            Theme.makeLabel(title, font: Theme.Font.medium(12), color: Theme.Color.inkSecondary),
            Theme.makeLabel(value, font: Theme.Font.semibold(15))
        ])
        stack.axis = .vertical
        stack.spacing = 2
        return stack
    }

    private func makePhotoRow(_ imageView: UIImageView) -> UIView {
        imageView.contentMode = .scaleAspectFill
        imageView.layer.cornerRadius = 10
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 96),
            imageView.heightAnchor.constraint(equalToConstant: 120)
        ])
        let row = UIStackView(arrangedSubviews: [
            imageView,
            makeDetailRow(title: "Photo", value: "Shared from Aadhaar")
        ])
        row.spacing = 16
        row.alignment = .center
        return row
    }

    // MARK: - Card helpers

    /// Card with the given rows separated by dividers.
    private func makeListCard(_ rows: [UIView]) -> UIView {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        for (index, row) in rows.enumerated() {
            stack.addArrangedSubview(row)
            if index < rows.count - 1 {
                stack.addArrangedSubview(Theme.makeDivider())
            }
        }
        return wrapInCard(stack, padding: 16)
    }

    private func wrapInCard(_ content: UIView, padding: CGFloat) -> UIView {
        let card = Theme.makeCard()
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: padding),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -padding),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: padding),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -padding)
        ])
        return card
    }

    private func decodeBase64ToImage(_ base64String: String) -> UIImageView? {
        guard let imageData = Data(base64Encoded: base64String, options: .ignoreUnknownCharacters),
              let image = UIImage(data: imageData) else {
            return nil
        }
        return UIImageView(image: image)
    }

    // MARK: - Loader / alerts

    /// Call on the main queue.
    private func showLoader() {
        loaderOverlay.isHidden = false
        loader.startAnimating()
        view.isUserInteractionEnabled = false
    }

    /// Call on the main queue.
    private func hideLoader() {
        loader.stopAnimating()
        loaderOverlay.isHidden = true
        view.isUserInteractionEnabled = true
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - Legacy flow

private enum LegacyConfig {
    static let callback = "verifierApp"
    /// Testing only: when set, sent to Pehchaan instead of the token from getJWT.
    static let tokenOverride: String? = nil
}

extension VerificationScreenViewController {

    private func handleContinueFlow() {
        showLoader()

        NetworkManager.shared.getJWT(binaryString: binaryString) { result in
            DispatchQueue.main.async {
                self.hideLoader()
            }

            switch result {
            case .success(let response):
                print("[ContinueFlow] JWT success - token: \(response.token)")
                self.openPehchaanURL(token: response.token)
            case .failure(let error):
                DispatchQueue.main.async {
                    self.showError("Failed to send data: \(error.localizedDescription)")
                }
            }
        }
    }

    private func openPehchaanURL(token: String) {
        let token = LegacyConfig.tokenOverride ?? token
        let customUrl = "pehchaan://in.gov.uidai.pehchaan?request=\(token)&callback=\(LegacyConfig.callback)"

        guard let url = URL(string: customUrl) else {
            print("Invalid URL: \(customUrl)")
            return
        }

        print("customUrl", customUrl)
        DispatchQueue.main.async {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            } else {
                print("canOpenURL false — check LSApplicationQueriesSchemes in Info.plist")
                self.showError("Unable to open the URL.")
            }
        }
    }

    /// Legacy custom-scheme return: verifierApp://…?response=<sd-jwt>
    private func handleLegacyReturn(_ url: URL) {
        guard let selectiveJwt = url.queryParameters["response"] else { return }

        // TODO: Verify the JWT signature before decoding disclosures.
        showDisclosures(of: selectiveJwt)
    }

    /// Universal-link return: https://…?response=<sd-jwt>&status=…
    func handleUniversalLink(_ url: URL) {
        let params = url.queryParameters
        guard let selectiveJwt = params["response"] else {
            print("No token/response found")
            return
        }
        print("Status:", params["status"] ?? "nil")

        // TODO: Verify the JWT signature before decoding disclosures.
        showDisclosures(of: selectiveJwt)
    }

    private func showDisclosures(of sdJWT: String) {
        let rows: [(title: String, value: String)] = SDJWTDecoder.disclosures(from: sdJWT).compactMap { disclosure in
            guard disclosure.count >= 3 else { return nil }
            return (disclosure[1] as? String ?? "Unknown", disclosure[2] as? String ?? "Unknown")
        }
        showResult(.success(title: "Details received", subtitle: "Shared by the customer via Aadhaar App (legacy)"), rows: rows)
    }
}

// MARK: - OpenID4VP app-to-app flow
//
// Approve → create-request → open app_link in Pehchaan → Pehchaan returns to
// https://verifier-server-iota.vercel.app/openid/app/return?response_code=… (universal
// link, no URL scheme) → fetch result → show fields.
// Networking lives in OpenIDVerifierService; this extension only drives the UI.

extension VerificationScreenViewController {

    private func handleOpenIDFlow() {
        let (fields, skipped) = OpenIDVerifierService.shared.partition(fields: selectedFieldsForVerification)
        if !skipped.isEmpty {
            print("[OpenIDFlow] Not supported in OpenID, skipped: \(skipped)")
        }
        // Nothing selected → backend default claims. Only unsupported ones selected → stop.
        if !selectedFieldsForVerification.isEmpty && fields.isEmpty {
            let supported = OpenIDVerifierConfig.supportedFields.sorted().joined(separator: ", ")
            showError("Select at least one of: \(supported)")
            return
        }

        let required = fields.filter { !optionalFieldsForVerification.contains($0) }
        let optional = fields.filter { optionalFieldsForVerification.contains($0) }
        // Optional details sit beside required ones (the required query is mandatory).
        if required.isEmpty && !optional.isEmpty {
            showError("Set at least one detail to Required.")
            return
        }

        print("[OpenIDFlow] create-request fields: \(required.isEmpty ? "backend default" : required.joined(separator: ", ")) optional: \(optional.joined(separator: ", "))")
        showLoader()
        OpenIDVerifierService.shared.createRequest(fields: required, optionalFields: optional) { result in
            DispatchQueue.main.async {
                self.hideLoader()

                switch result {
                case .success(let links):
                    self.openPehchaan(links)
                case .failure(let error):
                    print("[OpenIDFlow] create-request failed: \(error.message)")
                    self.showError("create-request failed: \(error.message)")
                }
            }
        }
    }

    /// Pehchaan opened our redirect_uri.
    private func handleOpenIDReturn(_ url: URL) {
        let params = url.queryParameters
        print("[OpenIDFlow] Returned from Pehchaan: \(url.absoluteString) params: \(params)")

        // Error returned directly on the redirect (no response_code to look up).
        if let error = params["error"], params["response_code"] == nil {
            showOpenIDResult(OpenIDVerificationResult(
                fields: [:],
                transactionId: nil,
                failure: .init(error: error, description: params["error_description"], code: params["error_code"])
            ))
            return
        }
        guard let responseCode = params["response_code"] else {
            showError("Returned without response_code")
            return
        }

        showLoader()
        OpenIDVerifierService.shared.fetchResult(responseCode: responseCode) { result in
            DispatchQueue.main.async {
                self.hideLoader()

                switch result {
                case .success(let result):
                    print("[OpenIDFlow] Result txn=\(result.transactionId ?? "-") keys: \(result.fields.keys.sorted())")
                    self.showOpenIDResult(result)
                case .failure(let error):
                    print("[OpenIDFlow] result failed: \(error.message)")
                    self.showError("Verification failed: \(error.message)")
                }
            }
        }
    }

    /// Universal link first (only the Aadhaar App can open it), then the
    /// standard `openid4vp://` link.
    private func openPehchaan(_ links: OpenIDVerifierService.AppLinks) {
        guard let universal = links.universal else {
            openPehchaanScheme(links.openID4VP)
            return
        }
        print("[OpenIDFlow] Opening Pehchaan (universal link): \(universal.absoluteString)")
        UIApplication.shared.open(universal, options: [.universalLinksOnly: true]) { [weak self] opened in
            guard !opened else { return }
            print("[OpenIDFlow] Universal link not handled by an installed app — falling back to openid4vp://")
            self?.openPehchaanScheme(links.openID4VP)
        }
    }

    private func openPehchaanScheme(_ url: URL) {
        print("[OpenIDFlow] Opening Pehchaan: \(url.absoluteString)")
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            showError("Unable to open the Aadhaar App.")
        }
    }

    /// Transaction ID, then only the fields the user selected (in selection
    /// order); empty values are skipped. Nothing selected (backend default)
    /// → every non-empty field.
    private func showOpenIDResult(_ result: OpenIDVerificationResult) {
        var rows: [(title: String, value: String)] = []

        if let transactionId = result.transactionId, !transactionId.isEmpty {
            rows.append(("Transaction ID", transactionId))
        }

        if let failure = result.failure {
            print("[OpenIDFlow] Verification failed: \(failure.error) \(failure.code ?? "-") \(failure.description ?? "")")
            showResult(.failure(title: "Verification failed",
                                reason: failure.description ?? failure.error,
                                code: failure.code),
                       rows: rows)
            return
        }

        let requested = OpenIDVerifierService.shared.partition(fields: selectedFieldsForVerification).supported
        if requested.isEmpty {
            rows += result.fields.keys.sorted().compactMap { key in
                guard key != "transaction_id", let text = Self.displayText(result.fields[key]) else { return nil }
                return (key, text)
            }
        } else {
            rows += requested.compactMap { field in
                guard let text = Self.displayText(OpenIDVerifierService.value(for: field, in: result.fields)) else {
                    // Optional details the user chose not to share.
                    if optionalFieldsForVerification.contains(field) { return (field, "Not shared") }
                    print("[OpenIDFlow] Selected field \(field) missing or empty in result")
                    return nil
                }
                return (field, text)
            }
        }

        showResult(.success(title: "Verified by Aadhaar App", subtitle: "Aadhaar details shared with your consent"), rows: rows)
    }

    private static func displayText(_ value: Any?) -> String? {
        switch value {
        // Age flags (e.g. AgeAbove18) come as booleans: show Yes / No.
        case let number as NSNumber where CFGetTypeID(number) == CFBooleanGetTypeID():
            return number.boolValue ? "Yes" : "No"
        case let string as String where ["true", "false"].contains(string.lowercased()):
            return string.lowercased() == "true" ? "Yes" : "No"
        case let string as String: return string.isEmpty ? nil : string
        case let number as NSNumber: return number.stringValue
        case nil, is NSNull: return nil
        case let other?: return "\(other)"
        }
    }
}
