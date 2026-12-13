import SwiftUI
import UIKit

struct CapturedProofPhoto {
    let image: UIImage
    let jpegData: Data
    let base64: String
}

/// Opens the iPhone camera directly (photo library disabled so old photos cannot be reused).
struct LiveCameraPicker: UIViewControllerRepresentable {
    var onCaptured: (UIImage) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCaptured: onCaptured, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onCaptured: (UIImage) -> Void
        let onCancel: () -> Void

        init(onCaptured: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
            self.onCaptured = onCaptured
            self.onCancel = onCancel
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            picker.dismiss(animated: true) {
                if let img = info[.originalImage] as? UIImage {
                    self.onCaptured(img)
                } else {
                    self.onCancel()
                }
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true) {
                self.onCancel()
            }
        }
    }
}

enum ProofImageCompressor {
    static func compress(_ image: UIImage, maxDimension: CGFloat = 768, maxBytes: Int = 250_000) -> CapturedProofPhoto? {
        let resized = resize(image, maxDimension: maxDimension)
        var quality: CGFloat = 0.78
        var data = resized.jpegData(compressionQuality: quality) ?? Data()
        while data.count > maxBytes && quality > 0.30 {
            quality -= 0.10
            data = resized.jpegData(compressionQuality: quality) ?? data
        }
        guard data.count >= 1000 else { return nil }
        return CapturedProofPhoto(image: resized, jpegData: data, base64: data.base64EncodedString())
    }

    static func compressForFriendVouch(_ image: UIImage) -> String? {
        compress(image, maxDimension: 512, maxBytes: 110_000)?.base64
    }

    static func decodeBase64(_ b64: String) -> UIImage? {
        guard !b64.isEmpty, let data = Data(base64Encoded: b64) else { return nil }
        return UIImage(data: data)
    }

    private static func resize(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxDimension, longest > 0 else { return image }
        let ratio = maxDimension / longest
        let newSize = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
