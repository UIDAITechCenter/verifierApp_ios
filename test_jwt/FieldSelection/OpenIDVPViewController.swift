//
//  OpenIDVPViewController.swift
//  test_jwt
//
//  Created by Diksha Verma on 21/05/25.
//

import UIKit

final class OpenIDVPViewController: UIViewController {
    
    var binaryString: String = ""
    var selectedFieldsForVerification: [String] = []

    private let createJWTButton: UIButton = {
        let button = UIButton(type: .system)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Manrope-Bold", size: 16) ?? UIFont.systemFont(ofSize: 16),
            .foregroundColor: UIColor.white
        ]
        let attributedTitle = NSAttributedString(string: "Create JWT", attributes: attributes)
        button.setAttributedTitle(attributedTitle, for: .normal)
        button.backgroundColor = .CustomColors.darkCyan
        button.layer.cornerRadius = 25
        return button
    }()
    
    let jwtLabel: UITextView = {
        let tv = UITextView()
        tv.font = UIFont.systemFont(ofSize: 14)
        tv.textColor = .darkGray
        tv.textAlignment = .left
        tv.isEditable = false
        tv.isScrollEnabled = true
        tv.backgroundColor = .clear
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8) // Padding inside
        tv.isSelectable = true
        return tv
    }()
    
    private let stackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.alignment = .leading
        return stackView
    }()
    
    
    private let scrollView: UIScrollView = {
        let scrollView = UIScrollView()
        scrollView.showsVerticalScrollIndicator = true
        return scrollView
    }()
    
    private lazy var extractCredentialsButton: UIButton = {
        let button = UIButton(type: .system)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Manrope-Bold", size: 16) ?? UIFont.systemFont(ofSize: 16),
            .foregroundColor: UIColor.white
        ]
        let attributedTitle = NSAttributedString(string: "Extract Credentials", attributes: attributes)
        button.setAttributedTitle(attributedTitle, for: .normal)
        button.backgroundColor = .CustomColors.darkCyan
        button.layer.cornerRadius = 25
        button.isHidden = true
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(extractCredentialsTapped), for: .touchUpInside)
        return button
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        
        view.addSubviews(createJWTButton, jwtLabel, extractCredentialsButton, scrollView)
        scrollView.addSubviews(stackView)
        
        createJWTButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            createJWTButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            createJWTButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            createJWTButton.widthAnchor.constraint(equalToConstant: 200),
            createJWTButton.heightAnchor.constraint(equalToConstant: 50)
        ])
        
        jwtLabel.makeConstraint { make in
            make.top(createJWTButton, 24)
            make.leading(view, 20)
            make.trailing(view, -20)
            make.bottom(extractCredentialsButton, -16)
        }
        
        scrollView.makeConstraint { make in
            make.top(jwtLabel, 15)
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
        
        NSLayoutConstraint.activate([
            extractCredentialsButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            extractCredentialsButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            extractCredentialsButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),
            extractCredentialsButton.heightAnchor.constraint(equalToConstant: 50)
        ])
        
        createJWTButton.addTarget(self, action: #selector(createJWTButtonTapped), for: .touchUpInside)
    }
    
    @objc private func createJWTButtonTapped() {
        let fields = self.selectedFieldsForVerification
        let binaryStr = self.binaryString
        
        print("fields: \(fields)")
        print("binary string: \(binaryStr)")
        
        NetworkManager.shared.getjwt(fields: fields) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let jwt):
                    self.jwtLabel.text = "JWT:\n\(jwt)"
                    self.extractCredentialsButton.isHidden = false
                    print("Received JWT: \(jwt)")
                case .failure(let error):
                    self.jwtLabel.text = "Failed to get JWT:\n\(error.localizedDescription)"
                    self.extractCredentialsButton.isHidden = true
                    print("Failed to get JWT:", error)
                }
            }
        }
    }
    
    @objc private func extractCredentialsTapped() {
        let callback = "verifierApp"
        guard let jwt = jwtLabel.text?.replacingOccurrences(of: "JWT:\n", with: "") else {
            print("JWT not found in label")
            return
        }
        print("jwt: \(jwt)")

        let customUrl = "pehchaan://in.gov.uidai.pehchan?jwt=\(jwt)&callback=\(callback)"
        
        guard let encodedUrl = customUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encodedUrl) else {
            print("Invalid URL")
            return
        }

        DispatchQueue.main.async {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            } else {
                print("URL scheme not found")
                let alert = UIAlertController(title: "Error", message: "Unable to open the Pehchaan app.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                UIApplication.shared.windows.first?.rootViewController?.present(alert, animated: true)
            }
        }
    }
    
    
    func handleURL(_ url: URL) {
        print("called back")
        createJWTButton.isHidden = true
        extractCredentialsButton.isHidden = true
        jwtLabel.isHidden = true
        
        guard let selectiveJwt = url.queryParameters["response"] else { return }
        print("selectedJWT:\n \(selectedFieldsForVerification) \n\(selectiveJwt)")
        let (_, disclosures) = splitSDJWT(sdJWT: selectiveJwt)
        let decodedDisclosures = decodeDisclosures(disclosures: disclosures)
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for disclosure in decodedDisclosures {
            guard disclosure.count >= 3 else { continue }

            let middleValue = disclosure[1] as? String ?? "Unknown"
            let lastValue = disclosure[2] as? String ?? "Unknown"

            if middleValue == "ResidentImage", let imageView = decodeBase64ToImage(lastValue) {
                stackView.addArrangedSubview(createRowViewWithSpacing(title: middleValue, value: nil, imageView: imageView))
            } else {
                stackView.addArrangedSubview(createRowViewWithSpacing(title: middleValue, value: lastValue, imageView: nil))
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

    
    private func splitSDJWT(sdJWT: String) -> (jwt: String, disclosures: [String]) {
        let parts = sdJWT.components(separatedBy: "~")
        guard let jwt = parts.first else { return ("", []) }
        let disclosures = Array(parts.dropFirst())
        return (jwt, disclosures)
    }
    private func decodeDisclosures(disclosures: [String]) -> [[Any]] {
        return disclosures.compactMap { disclosure in
            guard let disclosureData = decodeBase64URL(disclosure),
                  let disclosureJson = try? JSONSerialization.jsonObject(with: disclosureData, options: []) as? [Any] else {
                print("Failed to decode disclosure: \(disclosure)")
                return nil
            }
            return disclosureJson
        }
    }
    private func decodeBase64URL(_ input: String) -> Data? {
        var base64 = input.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let padding = base64.count % 4
        if padding > 0 {
            base64 += String(repeating: "=", count: 4 - padding)
        }
        return Data(base64Encoded: base64)
        
    }

}
