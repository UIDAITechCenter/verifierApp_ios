//
//  VerificationScreenViewController.swift
//  test_jwt
//
//  Consent screen with two flows:
//  - Legacy:  getJWT → pehchaan://…?request=<jwt>&callback=verifierApp → ?response=<sd-jwt>
//  - OpenID4VP app-to-app: create-request → app_link → verifierApp://openid/return?response_code=…
//

import UIKit

final class VerificationScreenViewController: UIViewController {

    // MARK: - Input

    var binaryString: String = ""
    var selectedFieldsForVerification: [String] = []
    var isOpenIDFlow = false

    // MARK: - UI

    private let titleLabel: UILabel = {
        let label = UILabel()
        label.attributedText = "AAI".attributed(by: .manropeSemibold20(color: .CustomColors.darkCyan))
        return label
    }()

    private let separatorLine: UIView = {
        let line = UIView()
        line.backgroundColor = UIColor.lightGray
        return line
    }()

    private let descriptionLabel: UITextView = {
        let fullText = """
    I hereby provide my voluntary consent to register for the One Card App using my Aadhaar demographic information. This information shall be utilized solely for the purpose of identification during the registration process to demonstrate the app’s capabilities.

    I understand that my information will not be shared with any third party without my explicit consent. By providing this consent, I confirm that I have been duly informed about the intended use of my information.

    Furthermore, I acknowledge that the purpose of data collection is in accordance with the Aadhaar Act, 2016 and all applicable regulations.
    """

        let baseAttrText = fullText.attributed(by: .manropeBold15(color: .CustomColors.midnight))
        let attributedText = NSMutableAttributedString(attributedString: baseAttrText)

        let linkText = "www.pehchaanstage.uidai.gov.in"
        let linkRange = (fullText as NSString).range(of: linkText)
        attributedText.addAttributes([
            .link: URL(string: "https://www.pehchaanstage.uidai.gov.in")!,
            .foregroundColor: UIColor.systemBlue,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ], range: linkRange)

        let textView = UITextView()
        textView.attributedText = attributedText
        textView.isEditable = false
        textView.isScrollEnabled = false
        textView.isSelectable = true
        textView.dataDetectorTypes = []
        textView.backgroundColor = .clear
        textView.textAlignment = .left
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.linkTextAttributes = [
            .foregroundColor: UIColor.systemBlue,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        return textView
    }()

    private let scrollView: UIScrollView = {
        let scrollView = UIScrollView()
        scrollView.showsVerticalScrollIndicator = true
        return scrollView
    }()

    private let stackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.alignment = .leading
        return stackView
    }()

    private let approveButton: UIButton = {
        let button = UIButton(type: .system)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Manrope-Bold", size: 14) ?? UIFont.systemFont(ofSize: 14),
            .foregroundColor: UIColor.white
        ]
        button.setAttributedTitle(NSAttributedString(string: "Approve", attributes: attributes), for: .normal)
        button.backgroundColor = UIColor(fromHex: "#004F74")
        button.layer.cornerRadius = 25
        return button
    }()

    private let rejectButton: UIButton = {
        let button = UIButton(type: .system)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Manrope-Bold", size: 14) ?? UIFont.systemFont(ofSize: 14),
            .foregroundColor: UIColor.black
        ]
        button.setAttributedTitle(NSAttributedString(string: "Reject", attributes: attributes), for: .normal)
        button.backgroundColor = UIColor(fromHex: "#CDDCE4")
        button.layer.cornerRadius = 25
        return button
    }()

    private let bgGradient2: GradientView = {
        let view = GradientView()
        let gradientStartEndPoint = UIHelper.getGradientStartAndEndPoints(direction: GradientDirection.topToBottom.rawValue)
        view.gradientLayer.startPoint = gradientStartEndPoint.start
        view.gradientLayer.endPoint = gradientStartEndPoint.end
        view.gradientLayer.colors = UIColor.CustomColors.homeBgGradient2
        return view
    }()

    private lazy var actionStackView: UIStackView = {
        let stackView = UIStackView(arrangedSubviews: [rejectButton, approveButton])
        stackView.axis = .horizontal
        stackView.distribution = .fillEqually
        stackView.spacing = 16
        return stackView
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        view.addSubviews(bgGradient2, titleLabel, separatorLine, actionStackView, descriptionLabel, scrollView)
        scrollView.addSubviews(stackView)

        bgGradient2.makeConstraint { make in
            make.fill(self.view)
        }

        titleLabel.makeConstraint { make in
            make.top(view.safeAreaLayoutGuide, 16)
            make.leading(view, 16)
        }

        separatorLine.makeConstraint { make in
            make.top(titleLabel, 40)
            make.leading(view, 16)
            make.trailing(view, 16)
            make.height(0.2)
        }

        descriptionLabel.makeConstraint { make in
            make.top(separatorLine, 30)
            make.leading(view, 16)
            make.trailing(view, 16)
        }

        scrollView.makeConstraint { make in
            make.top(descriptionLabel, 15)
            make.leading(view, 25)
            make.trailing(view, -25)
            make.bottom(view.safeAreaLayoutGuide, 80)
        }

        stackView.makeConstraint { make in
            make.top(scrollView)
            make.leading(scrollView)
            make.trailing(scrollView)
            make.bottom(scrollView)
            make.width(340)
        }

        actionStackView.makeConstraint { make in
            make.bottom(view.safeAreaLayoutGuide, 20)
            make.centerX(view)
            make.width(353)
            make.height(50)
        }

        approveButton.addTarget(self, action: #selector(approveButtonTapped), for: .touchUpInside)
        rejectButton.addTarget(self, action: #selector(rejectButtonTapped), for: .touchUpInside)
    }

    // MARK: - Actions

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

    /// Hides the consent UI (buttons + description).
    private func hideConsent() {
        approveButton.isHidden = true
        rejectButton.isHidden = true
        descriptionLabel.isHidden = true
    }

    /// Replaces the result list with one row per (title, value).
    private func showRows(_ rows: [(title: String, value: String)], isImage: (String) -> Bool) {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for row in rows {
            if isImage(row.title), let imageView = decodeBase64ToImage(row.value) {
                stackView.addArrangedSubview(createRowViewWithSpacing(title: row.title, value: nil, imageView: imageView))
            } else {
                stackView.addArrangedSubview(createRowViewWithSpacing(title: row.title, value: row.value, imageView: nil))
            }
        }
    }

    private func createRowViewWithSpacing(title: String, value: String?, imageView: UIImageView?) -> UIView {
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.attributedText = title.attributed(by: .robotoMonoCapsBold15(color: .CustomColors.darkNight))
        titleLabel.numberOfLines = 1

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(titleLabel)

        if let imageView = imageView {
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.contentMode = .scaleAspectFill
            imageView.layer.cornerRadius = 60
            imageView.layer.masksToBounds = true
            imageView.widthAnchor.constraint(equalToConstant: 120).isActive = true
            imageView.heightAnchor.constraint(equalToConstant: 120).isActive = true
            stack.addArrangedSubview(imageView)
        }

        if let value = value {
            let valueLabel = UILabel()
            valueLabel.attributedText = value.attributed(by: .robotoMonoCapsBold15(color: .CustomColors.midnight))
            valueLabel.numberOfLines = 0
            stack.addArrangedSubview(valueLabel)
        }

        containerView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -10)
        ])

        return containerView
    }

    private func decodeBase64ToImage(_ base64String: String) -> UIImageView? {
        guard let imageData = Data(base64Encoded: base64String, options: .ignoreUnknownCharacters),
              let image = UIImage(data: imageData) else {
            return nil
        }
        let imageView = UIImageView()
        imageView.image = image
        imageView.contentMode = .scaleAspectFit
        return imageView
    }

    // MARK: - Loader / alerts

    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    private func showActivityIndicator() -> UIActivityIndicatorView {
        let activityIndicator = UIActivityIndicatorView(style: .large)
        DispatchQueue.main.async {
            if let window = self.keyWindow {
                activityIndicator.center = window.center
                activityIndicator.startAnimating()
                window.addSubview(activityIndicator)
            }
        }
        return activityIndicator
    }

    /// Call on the main queue.
    private func hideActivityIndicator(_ activityIndicator: UIActivityIndicatorView) {
        activityIndicator.stopAnimating()
        activityIndicator.removeFromSuperview()
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        keyWindow?.rootViewController?.present(alert, animated: true)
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
        let activityIndicator = showActivityIndicator()

        NetworkManager.shared.getJWT(binaryString: binaryString) { result in
            DispatchQueue.main.async {
                self.hideActivityIndicator(activityIndicator)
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
        hideConsent()
        guard let selectiveJwt = url.queryParameters["response"] else { return }

        // TODO: Verify the JWT signature before decoding disclosures.
        showDisclosures(of: selectiveJwt)
    }

    /// Universal-link return: https://…?response=<sd-jwt>&status=…
    func handleUniversalLink(_ url: URL) {
        hideConsent()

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
        showRows(rows, isImage: { $0 == "ResidentImage" })
    }
}

// MARK: - OpenID4VP app-to-app flow
//
// Approve → create-request → open app_link in Pehchaan → Pehchaan returns to
// verifierApp://openid/return?response_code=… → fetch result → show fields.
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

        print("[OpenIDFlow] create-request fields: \(fields.isEmpty ? "backend default" : fields.joined(separator: ", "))")
        let activityIndicator = showActivityIndicator()
        OpenIDVerifierService.shared.createRequest(fields: fields) { result in
            DispatchQueue.main.async {
                self.hideActivityIndicator(activityIndicator)

                switch result {
                case .success(let appLink):
                    self.openPehchaan(appLink)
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

        let activityIndicator = showActivityIndicator()
        OpenIDVerifierService.shared.fetchResult(responseCode: responseCode) { result in
            DispatchQueue.main.async {
                self.hideActivityIndicator(activityIndicator)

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

    private func openPehchaan(_ url: URL) {
        print("[OpenIDFlow] Opening Pehchaan: \(url.absoluteString)")
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            showError("Unable to open the Pehchaan app.")
        }
    }

    /// Transaction ID, then only the fields the user selected (in selection
    /// order); empty values are skipped. Nothing selected (backend default)
    /// → every non-empty field.
    private func showOpenIDResult(_ result: OpenIDVerificationResult) {
        hideConsent()
        var rows: [(title: String, value: String)] = []

        if let transactionId = result.transactionId, !transactionId.isEmpty {
            rows.append(("Transaction ID", transactionId))
        }

        if let failure = result.failure {
            print("[OpenIDFlow] Verification failed: \(failure.error) \(failure.code ?? "-") \(failure.description ?? "")")
            rows.append(("Status", "Verification failed"))
            rows.append(("Reason", failure.description ?? failure.error))
            if let code = failure.code, !code.isEmpty {
                rows.append(("Error Code", code))
            }
            showRows(rows, isImage: { _ in false })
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
                    print("[OpenIDFlow] Selected field \(field) missing or empty in result")
                    return nil
                }
                return (field, text)
            }
        }

        showRows(rows, isImage: { title in
            let lowered = title.lowercased()
            return lowered.contains("image") || lowered.contains("photo")
        })
    }

    private static func displayText(_ value: Any?) -> String? {
        switch value {
        case let string as String: return string.isEmpty ? nil : string
        case let number as NSNumber: return number.stringValue
        case nil, is NSNull: return nil
        case let other?: return "\(other)"
        }
    }
}
