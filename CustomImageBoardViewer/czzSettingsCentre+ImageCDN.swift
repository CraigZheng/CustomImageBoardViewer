//
//  czzSettingsCentre+ImageCDN.swift
//  CustomImageBoardViewer
//
//  Created by Haozheng Zheng on 20/7/18.
//  Copyright © 2018 Craig. All rights reserved.
//

import Foundation

extension czzSettingsCentre {
    static let fallbackImageHost = "https://image.nmb.best/image/"
    static let fallbackThumbnailHost = "https://image.nmb.best/thumb/"
    private static let cachedCDNConfigurationsKey = "czzCachedImageCDNConfigurations"

    /// Applies a getCdnPath JSON payload, selecting a host by weighted rate.
    /// Returns true when a usable host was selected. Updates the cached list on
    /// success and falls back to the cached list or image.nmb.best when the
    /// payload is empty or invalid, avoiding legacy fastmirror hosts.
    @objc(applyImageCDNConfigurationData:)
    func applyImageCDNConfigurationData(_ data: Data?) -> Bool {
        if let data = data,
           let configurations = try? JSONDecoder().decode([ImageCDNConfiguration].self, from: data),
           !configurations.isEmpty,
           let chosen = Self.chosenCDNConfiguration(from: configurations, random: { drand48() }) {
            UserDefaults.standard.set(data, forKey: Self.cachedCDNConfigurationsKey)
            image_host = chosen.imageURL?.absoluteString ?? Self.fallbackImageHost
            thumbnail_host = chosen.thumbnailURL?.absoluteString ?? Self.fallbackThumbnailHost
            return true
        }
        if let cached = UserDefaults.standard.data(forKey: Self.cachedCDNConfigurationsKey),
           let configurations = try? JSONDecoder().decode([ImageCDNConfiguration].self, from: cached),
           let chosen = Self.chosenCDNConfiguration(from: configurations, random: { drand48() }) {
            image_host = chosen.imageURL?.absoluteString ?? Self.fallbackImageHost
            thumbnail_host = chosen.thumbnailURL?.absoluteString ?? Self.fallbackThumbnailHost
            return true
        }
        image_host = Self.fallbackImageHost
        thumbnail_host = Self.fallbackThumbnailHost
        return false
    }

    /// Weighted selection using cumulative rates, so payloads whose rates sum
    /// to something other than 1 still select proportionally.
    class func chosenCDNConfiguration(from configurations: [ImageCDNConfiguration],
                                      random: () -> Double) -> ImageCDNConfiguration? {
        let usable = configurations.filter { configuration in
            guard configuration.url != nil, configuration.rate > 0 else {
                return false
            }
            return true
        }
        let total = usable.reduce(0) { $0 + $1.rate }
        guard total > 0 else {
            return nil
        }
        var roll = max(0, min(random(), 1)) * total
        for configuration in usable {
            roll -= configuration.rate
            if roll < 0 {
                return configuration
            }
        }
        return usable.last
    }

    @objc func validateImageCDN() {
        guard let imageCDNConfigurationHost = imageCDNConfigurationHost,
            !imageCDNConfigurationHost.isEmpty,
            let cdnConfigurationURL = URL(string: imageCDNConfigurationHost) else {
                _ = applyImageCDNConfigurationData(nil)
                return
        }
        URLSession(configuration: .default).dataTask(with: cdnConfigurationURL) { data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data = data, error == nil, (200..<300).contains(status) else {
                DispatchQueue.main.async {
                    _ = self.applyImageCDNConfigurationData(nil)
                }
                return
            }
            DispatchQueue.main.async {
                _ = self.applyImageCDNConfigurationData(data)
            }
        }.resume()
    }
}

extension ImageCDNConfiguration {
    var imageURL: URL? {
        return url?.appendingPathComponent("image")
    }
    
    var thumbnailURL: URL? {
        return url?.appendingPathComponent("thumb")
    }
}
