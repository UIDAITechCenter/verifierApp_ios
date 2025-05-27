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
        
        view.addSubviews(createJWTButton, jwtLabel, extractCredentialsButton)
        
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

}
