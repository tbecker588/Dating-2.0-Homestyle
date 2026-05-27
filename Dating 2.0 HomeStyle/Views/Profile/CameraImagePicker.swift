import AVFoundation
import Combine
import SwiftUI
import UIKit

struct CameraImagePicker: View {
    let title: String
    let preferredCameraPosition: AVCaptureDevice.Position
    let onImagePicked: (UIImage) -> Void
    let onCancel: () -> Void

    @StateObject private var cameraModel: ManualCameraModel

    init(title: String, preferredCameraPosition: AVCaptureDevice.Position = .back, onImagePicked: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
        self.title = title
        self.preferredCameraPosition = preferredCameraPosition
        self.onImagePicked = onImagePicked
        self.onCancel = onCancel
        _cameraModel = StateObject(wrappedValue: ManualCameraModel(cameraPosition: preferredCameraPosition))
    }

    var body: some View {
        ZStack {
            if let image = cameraModel.capturedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            } else {
                CameraPreviewView(session: cameraModel.session)
                    .ignoresSafeArea()
            }

            LinearGradient(
                colors: [Color.black.opacity(0.55), Color.clear, Color.black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                Spacer()
                if let errorMessage = cameraModel.errorMessage {
                    Text(errorMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.75), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 18)
                        .padding(.bottom, 14)
                }
                footer
            }
        }
        .background(Color.black)
        .onAppear {
            cameraModel.start()
        }
        .onDisappear {
            cameraModel.stop()
        }
    }

    private var header: some View {
        HStack {
            Button("Abbrechen") {
                onCancel()
            }
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)

            Spacer(minLength: 12)

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Spacer(minLength: 12)

            Color.clear
                .frame(width: 86, height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 18)
    }

    private var footer: some View {
        VStack(spacing: 18) {
            if cameraModel.capturedImage == nil {
                Text("Positioniere das Bild ruhig und tippe dann auf Aufnehmen.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.95))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Button {
                    cameraModel.capturePhoto()
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 92, height: 92)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 74, height: 74)
                    }
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 14) {
                    Button {
                        cameraModel.retakePhoto()
                    } label: {
                        actionButton(title: "Wiederholen", tint: Color.white.opacity(0.18))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if let image = cameraModel.capturedImage {
                            onImagePicked(image)
                        }
                    } label: {
                        actionButton(title: "Verwenden", tint: Color(red: 0.90, green: 0.22, blue: 0.38))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
            }
        }
        .padding(.bottom, 28)
    }

    private func actionButton(title: String, tint: Color) -> some View {
        Text(title)
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        uiView.previewLayer.session = session
        if let connection = uiView.previewLayer.connection {
            applyPortraitPreviewOrientation(to: connection)
        }
    }

    private func applyPortraitPreviewOrientation(to connection: AVCaptureConnection) {
        if #available(iOS 17.0, *) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            return
        }

        if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }
}

private final class PreviewContainerView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

private final class ManualCameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()

    @Published var capturedImage: UIImage?
    @Published var errorMessage: String?

    private let output = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "manual.camera.session")
    private let cameraPosition: AVCaptureDevice.Position
    private var isConfigured = false

    init(cameraPosition: AVCaptureDevice.Position) {
        self.cameraPosition = cameraPosition
    }

    func start() {
        sessionQueue.async {
            if !self.isConfigured {
                self.configureSession()
            }
            guard !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stop() {
        sessionQueue.async {
            guard self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    func capturePhoto() {
        let settings = AVCapturePhotoSettings()
        settings.photoQualityPrioritization = output.maxPhotoQualityPrioritization
        if #available(iOS 16.0, *) {
            settings.maxPhotoDimensions = output.maxPhotoDimensions
        } else if output.availablePhotoCodecTypes.contains(.jpeg) {
            settings.isHighResolutionPhotoEnabled = false
        }
        output.capturePhoto(with: settings, delegate: self)
    }

    func retakePhoto() {
        DispatchQueue.main.async {
            self.capturedImage = nil
            self.errorMessage = nil
        }
        start()
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            DispatchQueue.main.async {
                self.errorMessage = "Das Foto konnte nicht aufgenommen werden: \(error.localizedDescription)"
            }
            return
        }

        guard let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else {
            DispatchQueue.main.async {
                self.errorMessage = "Das Foto konnte nicht verarbeitet werden. Bitte versuche es erneut."
            }
            return
        }

        stop()
        DispatchQueue.main.async {
            self.capturedImage = image
            self.errorMessage = nil
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        defer {
            session.commitConfiguration()
        }

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: cameraPosition) else {
            DispatchQueue.main.async {
                self.errorMessage = "Die gewuenschte Kamera ist auf diesem Geraet nicht verfuegbar."
            }
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: camera)

            if session.canAddInput(input) {
                session.addInput(input)
            } else {
                DispatchQueue.main.async {
                    self.errorMessage = "Die Kamera konnte nicht vorbereitet werden."
                }
                return
            }

            if session.canAddOutput(output) {
                session.addOutput(output)
            } else {
                DispatchQueue.main.async {
                    self.errorMessage = "Die Fotoausgabe konnte nicht vorbereitet werden."
                }
                return
            }

            if let connection = output.connection(with: .video) {
                applyPortraitCaptureOrientation(to: connection)
            }

            isConfigured = true
        } catch {
            DispatchQueue.main.async {
                self.errorMessage = "Die Kamera konnte nicht gestartet werden: \(error.localizedDescription)"
            }
        }
    }

    private func applyPortraitCaptureOrientation(to connection: AVCaptureConnection) {
        if #available(iOS 17.0, *) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            return
        }

        if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }
}