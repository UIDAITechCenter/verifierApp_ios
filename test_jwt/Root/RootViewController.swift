//
//  RootViewController.swift
//  Pehchan
//
//  Created by farees.syed on 06/03/25.
//

import Foundation
import UIKit

protocol RootViewProtocol where Self: UIViewController {
}

final class RootViewController: UIViewController, RootViewProtocol {

    private let viewModel: RootViewModelProtocol
    
    private let appIcon: UIImageView = {
        let imageView = UIImageView(image: UIImage(named: "VerifierLogo"))
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()

    private let titleLabel = Theme.makeLabel("Your Company", font: Theme.Font.bold(26), lines: 1)
    private let subtitleLabel = Theme.makeLabel("Verification with Aadhaar App",
                                                font: Theme.Font.medium(14),
                                                color: Theme.Color.inkSecondary, lines: 1)
    private let loader = UIActivityIndicatorView(style: .medium)
    private let loadingLabel = Theme.makeLabel(StringConstants.Root.loadingYourAadhar,
                                               font: Theme.Font.medium(13),
                                               color: Theme.Color.inkSecondary, lines: 1)

    init(viewModel: RootViewModelProtocol) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        addViews()
        viewModel.viewLoaded()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            self.navigateToFieldSelectionCOntroller()
        }
    }
    
    

    private func navigateToFieldSelectionCOntroller() {
        let fieldSelectionViewController = FieldSelectionViewController()
        navigationController?.pushViewController(fieldSelectionViewController, animated: true)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    private func addViews() {
        view.backgroundColor = Theme.Color.background

        // Logo is already a rounded tile; only add a soft shadow behind it.
        let logoCard = UIView()
        logoCard.layer.shadowColor = Theme.Color.shadow.cgColor
        logoCard.layer.shadowOpacity = 1
        logoCard.layer.shadowOffset = CGSize(width: 0, height: 4)
        logoCard.layer.shadowRadius = 10
        appIcon.translatesAutoresizingMaskIntoConstraints = false
        logoCard.addSubview(appIcon)

        let brand = UIStackView(arrangedSubviews: [logoCard, titleLabel, subtitleLabel])
        brand.axis = .vertical
        brand.alignment = .center
        brand.spacing = 8
        brand.setCustomSpacing(24, after: logoCard)

        loader.color = Theme.Color.primary
        let loading = UIStackView(arrangedSubviews: [loader, loadingLabel])
        loading.spacing = 10
        loading.alignment = .center

        [brand, loading].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }

        NSLayoutConstraint.activate([
            logoCard.widthAnchor.constraint(equalToConstant: 128),
            logoCard.heightAnchor.constraint(equalToConstant: 128),
            appIcon.centerXAnchor.constraint(equalTo: logoCard.centerXAnchor),
            appIcon.centerYAnchor.constraint(equalTo: logoCard.centerYAnchor),
            appIcon.widthAnchor.constraint(equalToConstant: 112),
            appIcon.heightAnchor.constraint(equalToConstant: 112),

            brand.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            brand.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            brand.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: Theme.Metric.screenInset),

            loading.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loading.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -32)
        ])

        loader.startAnimating()
    }
}


// MARK: - String Extension for AttributedString
extension String {
    func attributed(by style: AttributedStringStyle) -> NSAttributedString {
        NSAttributedString(string: self, attributes: style.attributes())
    }
}
